"""
    validate_recording(rec)

Check that `rec` is a well-formed EEG Eye State recording and return it unchanged.

An `ArgumentError` that states what was expected and what was found is thrown if

- `rec.data` does not have one row per label and one column per channel name,
- the recording has no samples,
- the channels are not the 14 Emotiv channels in the order of [`EMOTIV_CHANNELS`](@ref),
- the sampling rate is not a positive, finite number,
- a label is neither `0` (eyes open) nor `1` (eyes closed),
- a data value is `NaN` or infinite.

Large but finite values are valid here. The original recording contains a few isolated
samples far outside the usual range; handling them is a preprocessing step.

# Examples
```jldoctest
julia> rec = EEGRecording(zeros(3, 2), [:AF3, :F7], 128.0, [0, 1]);

julia> validate_recording(rec)
ERROR: ArgumentError: expected one label per sample, found 3 samples and 2 labels
[...]
```
"""
function validate_recording(rec::EEGRecording)
    check_contents(rec)
    check_channels(rec.channels)
    return rec
end

# All checks except the one for the 14 Emotiv channels, for functions that also accept a
# recording with other channels.
function check_contents(rec)
    # The error messages report 1-based sample numbers.
    Base.require_one_based_indexing(rec.data)
    check_dimensions(rec.data, rec.channels, rec.labels)
    check_sampling_rate(rec.fs)
    check_labels(rec.labels)
    check_finite(rec.data, rec.channels)
    return nothing
end

function check_dimensions(data, channels, labels)
    n_samples, n_channels = size(data)
    if n_samples != length(labels)
        throw(
            ArgumentError(
                "expected one label per sample, found $n_samples samples and " *
                "$(length(labels)) labels",
            ),
        )
    end
    if n_channels != length(channels)
        throw(
            ArgumentError(
                "expected one channel name per column of `data`, found $n_channels " *
                "columns and $(length(channels)) channel names",
            ),
        )
    end
    if n_samples == 0
        throw(ArgumentError("expected at least one sample, found an empty recording"))
    end
    return nothing
end

function check_channels(channels)
    if channels != collect(EMOTIV_CHANNELS)
        throw(
            ArgumentError(
                "expected the $(length(EMOTIV_CHANNELS)) Emotiv channels " *
                join(EMOTIV_CHANNELS, ", ") *
                " in this order, found $(length(channels)) channels: " *
                join(channels, ", "),
            ),
        )
    end
    return nothing
end

function check_sampling_rate(fs)
    if !(isfinite(fs) && fs > 0)
        throw(
            ArgumentError("expected a positive, finite sampling rate in Hz, found $fs")
        )
    end
    return nothing
end

function check_labels(labels)
    sample = findfirst(label -> label != EYES_OPEN && label != EYES_CLOSED, labels)
    if !isnothing(sample)
        throw(
            ArgumentError(
                "expected every label to be 0 (eyes open) or 1 (eyes closed), found " *
                "$(labels[sample]) at sample $sample",
            ),
        )
    end
    return nothing
end

function check_finite(data, channels)
    n_bad = count(!isfinite, data)
    if n_bad > 0
        sample, column = Tuple(findfirst(!isfinite, data))
        throw(
            ArgumentError(
                "expected only finite values, found $n_bad non-finite value(s), the " *
                "first being $(data[sample, column]) at sample $sample of channel " *
                "$(channels[column])",
            ),
        )
    end
    return nothing
end
