# Default vertical distance between two neighbouring channels in a plot, in µV. It leaves
# the traces of the EEG Eye State recording readable without much overlap.
const DEFAULT_CHANNEL_SPACING = 150

# Plot recipe for recordings: `plot(rec)` works as soon as the user loads Plots.jl. The
# package itself only depends on RecipesBase.jl. `:=` sets a plot attribute for good,
# `-->` sets a default that the caller of `plot` can override.
@recipe function f(rec::EEGRecording; spacing=DEFAULT_CHANNEL_SPACING)
    check_contents(rec)
    check_spacing(spacing)
    n_samples, n_channels = size(rec.data)
    baselines = channel_baselines(n_channels, spacing)

    size --> (1000, 600)
    left_margin --> (3, :mm)
    legend --> :outertop
    grid --> false
    xguide --> "Time (s)"
    yguide --> "Channel ($spacing µV apart)"
    xlims --> (0, n_samples / rec.fs)
    # Fixed limits, because a few extreme samples would otherwise flatten every trace.
    ylims --> (-spacing, n_channels * spacing)
    yticks --> (baselines, string.(rec.channels))

    periods = closed_periods(rec)
    if !isempty(periods)
        # Rectangles of the height of the default limits rather than `vspan`, whose
        # infinite height the Plotly backend of Plots.jl cannot draw.
        @series begin
            seriestype := :shape
            seriescolor := :steelblue
            seriesalpha := 0.2
            linewidth := 0
            label := "eyes closed"
            rectangles(periods, -spacing, n_channels * spacing)
        end
    end

    seriestype := :path
    seriescolor --> :black
    linewidth --> 0.5
    label := ""
    sample_times(rec), stack_channels(rec.data, baselines)
end

# Plot recipe for two versions of a recording: `plot(rec, repair_glitches(rec))` draws the
# second one as above and, behind it, the first one in red wherever the two differ.
@recipe function f(
    before::EEGRecording, after::EEGRecording; spacing=DEFAULT_CHANNEL_SPACING
)
    check_contents(before)
    check_contents(after)
    check_same_layout(before, after)
    check_spacing(spacing)
    stacked = stack_channels(
        before.data, channel_baselines(length(before.channels), spacing)
    )
    stacked[.!near_changes(before.data, after.data)] .= NaN

    @series begin
        seriestype := :path
        seriescolor := :red
        linewidth --> 1
        # One legend entry for all channels.
        label := ["original, where it differs" fill("", 1, size(stacked, 2) - 1)]
        sample_times(before), stacked
    end
    # Plots.jl draws this series with the recipe for a single recording.
    @series begin
        spacing := spacing
        (after,)
    end
end

# Two recordings can only be drawn on top of each other if they have the same axes and the
# same eye states.
function check_same_layout(before, after)
    for field in (:channels, :fs, :labels)
        if getfield(before, field) != getfield(after, field)
            throw(
                ArgumentError(
                    "expected two versions of the same recording, found different `$field`"
                ),
            )
        end
    end
    return nothing
end

# Which values of the samples × channels matrix `before` differ from those of `after`,
# including the samples just before and after them, so that a single changed sample is drawn
# as a line.
function near_changes(before, after)
    changed = before .!= after
    near = copy(changed)
    near[begin:(end - 1), :] .|= changed[(begin + 1):end, :]
    near[(begin + 1):end, :] .|= changed[begin:(end - 1), :]
    return near
end

# Time of each sample in seconds; the first sample is at 0.
sample_times(rec) = (0:(length(rec.labels) - 1)) ./ rec.fs

function check_spacing(spacing)
    if !(isfinite(spacing) && spacing > 0)
        throw(ArgumentError("expected a positive, finite spacing in µV, found $spacing"))
    end
    return nothing
end

# Height at which each channel is drawn. The first channel is at the top, the last at 0.
channel_baselines(n_channels, spacing) = spacing .* ((n_channels - 1):-1:0)

# Copy of the samples × channels matrix `data` in which the median of each channel lies on
# its baseline. The median is used because extreme samples hardly change it.
function stack_channels(data, baselines)
    return data .- median(data; dims=1) .+ transpose(baselines)
end

# Start and end time in seconds of each eyes-closed segment. A segment ends when its last
# sample does, one sampling interval after that sample starts.
function closed_periods(rec)
    return [
        ((segment.start - 1) / rec.fs, segment.stop / rec.fs) for
        segment in label_segments(rec) if segment.label == EYES_CLOSED
    ]
end

# Corners of one rectangle per period, from `bottom` to `top`, as the x and y coordinates
# that Plots.jl fills. `NaN` separates two rectangles.
function rectangles(periods, bottom, top)
    x, y = Float64[], Float64[]
    for (start, stop) in periods
        isempty(x) || (push!(x, NaN); push!(y, NaN))
        append!(x, (start, stop, stop, start))
        append!(y, (bottom, bottom, top, top))
    end
    return x, y
end

# Default first and last frequency in Hz of a plot of spectra. It covers the usual EEG
# bands; below 1 Hz slow drifts dominate.
const DEFAULT_FREQ_RANGE = (1, 40)

# Plot recipe for spectra: `plot(eye_state_spectra(rec))` draws one panel per channel.
@recipe function f(spectra::EyeStateSpectra; freq_range=DEFAULT_FREQ_RANGE)
    shown = shown_frequencies(spectra.freqs, freq_range)
    n_channels = length(spectra.channels)

    layout --> n_channels
    size --> (1000, 800)
    yscale --> :log10
    # The same axes in all panels, so that the channels can be compared.
    link --> :all
    titlefontsize --> 10
    guidefontsize --> 8

    states = (
        (spectra.open, "eyes open", :darkorange),
        (spectra.closed, "eyes closed", :steelblue),
    )
    for (panel, channel) in pairs(spectra.channels), (density, name, color) in states
        @series begin
            subplot := panel
            title --> string(channel)
            xguide --> "Frequency (Hz)"
            yguide --> "Power (µV²/Hz)"
            seriescolor --> color
            # One legend is enough, because the colours are the same in all panels.
            label := panel == 1 ? name : ""
            spectra.freqs[shown], density[shown, panel]
        end
    end
end

# Which of the frequencies `freqs` lie in `freq_range`. Zero is refused if it is the lower
# end, because the mean of each window was removed, which leaves no meaningful power there.
function shown_frequencies(freqs, freq_range)
    lowest, highest = freq_range
    shown = findall(freq -> lowest <= freq <= highest, freqs)
    if !(lowest > 0) || length(shown) < 2
        throw(
            ArgumentError(
                "expected a frequency range above 0 Hz that contains at least two of the " *
                "spectrum's frequencies, found $freq_range",
            ),
        )
    end
    return shown
end
