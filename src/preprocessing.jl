# Default distance from the channel's median, in median absolute deviations, above which a
# sample counts as a glitch. In the EEG Eye State recording it separates four samples, at
# least 338 MADs away, from all others, which are at most 18.1 MADs away.
const DEFAULT_GLITCH_THRESHOLD = 20

"""
    find_glitches(rec; threshold=$DEFAULT_GLITCH_THRESHOLD)

Return the numbers of the samples of `rec` at which at least one channel is more than
`threshold` median absolute deviations (MADs) away from the median of that channel.

The MAD is the unscaled one that [`dataset_summary`](@ref) reports. Median and MAD are used
instead of mean and standard deviation because a glitch hardly changes them, so it cannot
hide itself or another glitch.

An `ArgumentError` is thrown if `threshold` is not a positive, finite number, if the MAD of
a channel is zero (the channel is constant for at least half of the recording, so the
distance cannot be measured in MADs), or if `rec` is empty or its contents are malformed, as
in [`validate_recording`](@ref). The channels may be any set of channels.

See also [`repair_glitches`](@ref).

# Examples
```jldoctest
julia> rec = EEGRecording([1.0; 2.0; 900.0; 4.0; 5.0;;], [:O1], 128.0, [0, 0, 0, 1, 1]);

julia> find_glitches(rec)
1-element Vector{Int64}:
 3
```
"""
function find_glitches(rec::EEGRecording; threshold::Real=DEFAULT_GLITCH_THRESHOLD)
    check_contents(rec)
    if !(isfinite(threshold) && threshold > 0)
        throw(ArgumentError("expected a positive, finite threshold, found $threshold"))
    end
    is_glitch = falses(length(rec.labels))
    for (channel, signal) in zip(rec.channels, eachcol(rec.data))
        deviations = abs.(signal .- median(signal))
        mad = median(deviations)
        if iszero(mad)
            throw(
                ArgumentError(
                    "expected every channel to vary, found a median absolute deviation " *
                    "of 0 in channel $channel",
                ),
            )
        end
        is_glitch .|= deviations .> threshold * mad
    end
    return findall(is_glitch)
end

"""
    repair_glitches(rec; threshold=$DEFAULT_GLITCH_THRESHOLD)

Return a copy of the recording `rec` in which the samples found by [`find_glitches`](@ref)
are replaced by linear interpolation between the nearest samples that are not glitches.

At a glitch all channels are replaced, including those below the threshold: the glitches of
the EEG Eye State recording hit nearly all channels at once, which points to errors in the
transmission of the whole sample. A glitch at the start or end of the recording has a neighbour on one side only and gets the
value of that neighbour. The labels do not change, and neither does `rec`.

Repair the glitches before filtering or computing spectra. A single extreme sample adds
power at all frequencies, and a filter spreads it over its neighbours.

An `ArgumentError` is thrown in the same cases as in [`find_glitches`](@ref), and if every
sample is a glitch.

# Examples
```jldoctest
julia> rec = EEGRecording([1.0; 2.0; 900.0; 4.0; 5.0;;], [:O1], 128.0, [0, 0, 0, 1, 1]);

julia> repair_glitches(rec).data
5×1 Matrix{Float64}:
 1.0
 2.0
 3.0
 4.0
 5.0
```
"""
function repair_glitches(rec::EEGRecording; threshold::Real=DEFAULT_GLITCH_THRESHOLD)
    data = interpolate_samples(rec.data, find_glitches(rec; threshold))
    return EEGRecording(data, copy(rec.channels), rec.fs, copy(rec.labels))
end

# Copy of the samples × channels matrix `data` in which the rows `samples` are interpolated
# linearly between the nearest other rows.
function interpolate_samples(data, samples)
    kept = setdiff(axes(data, 1), samples)
    if isempty(kept)
        throw(ArgumentError("expected at least one sample without a glitch, found none"))
    end
    repaired = float.(data)
    for sample in samples
        # `kept` is sorted, so this is the position of the first kept sample after `sample`.
        next = searchsortedfirst(kept, sample)
        before = kept[max(next - 1, firstindex(kept))]
        after = kept[min(next, lastindex(kept))]
        # At the start and end of the recording both are the same sample.
        weight = before == after ? 0 : (sample - before) / (after - before)
        repaired[sample, :] = (1 - weight) .* data[before, :] .+ weight .* data[after, :]
    end
    return repaired
end
