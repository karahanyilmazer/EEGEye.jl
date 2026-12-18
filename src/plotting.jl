# Default vertical distance between two neighbouring channels in a plot, in µV. It leaves
# the traces of the EEG Eye State recording readable without much overlap.
const DEFAULT_CHANNEL_SPACING = 150

# Plot recipe for recordings: `plot(rec)` works as soon as the user loads Plots.jl. The
# package itself only depends on RecipesBase.jl. `:=` sets a plot attribute for good,
# `-->` sets a default that the caller of `plot` can override.
@recipe function f(rec::EEGRecording; spacing=DEFAULT_CHANNEL_SPACING)
    check_contents(rec)
    if !(isfinite(spacing) && spacing > 0)
        throw(ArgumentError("expected a positive, finite spacing in µV, found $spacing"))
    end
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

# Time of each sample in seconds; the first sample is at 0.
sample_times(rec) = (0:(length(rec.labels) - 1)) ./ rec.fs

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
