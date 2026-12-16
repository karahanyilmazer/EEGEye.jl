"""
    label_segments(rec)

Split the recording `rec` into eye-state segments and return them in temporal order.

A segment is a run of consecutive samples with the same label. Each one is a named tuple
with the fields

- `start` and `stop`: numbers of its first and last sample,
- `label`: its eye state, [`EYES_OPEN`](@ref) or [`EYES_CLOSED`](@ref),
- `duration`: its length in seconds.

An `ArgumentError` is thrown if `rec` is empty or its contents are malformed, as in
[`validate_recording`](@ref). The channels may be any set of channels.

# Examples
```jldoctest
julia> rec = EEGRecording(zeros(4, 1), [:O1], 2.0, [0, 0, 0, 1]);

julia> label_segments(rec)
2-element Vector{@NamedTuple{start::Int64, stop::Int64, label::Int8, duration::Float64}}:
 (start = 1, stop = 3, label = 0, duration = 1.5)
 (start = 4, stop = 4, label = 1, duration = 0.5)
```
"""
function label_segments(rec::EEGRecording)
    check_contents(rec)
    # A new segment starts at the first sample and wherever the label changes.
    changes = findall(!=(0), diff(rec.labels))
    starts = [1; changes .+ 1]
    stops = [changes; length(rec.labels)]
    return [
        (; start, stop, label=rec.labels[start], duration=(stop - start + 1) / rec.fs)
        for (start, stop) in zip(starts, stops)
    ]
end

"""
    DatasetSummary

Basic statistics of an [`EEGRecording`](@ref), as returned by [`dataset_summary`](@ref).

# Fields
- `n_samples`: number of samples.
- `duration`: length of the recording in seconds.
- `n_open`, `n_closed`: number of samples with the eyes open and closed.
- `fraction_open`, `fraction_closed`: the same numbers divided by `n_samples`.
- `channels`: one named tuple per channel with the fields `channel` (its name), `mean`,
  `std`, `median`, `mad`, `min` and `max`, in the unit of the recording's data (µV).
"""
struct DatasetSummary{C<:NamedTuple}
    n_samples::Int
    duration::Float64
    n_open::Int
    n_closed::Int
    fraction_open::Float64
    fraction_closed::Float64
    channels::Vector{C}
end

"""
    dataset_summary(rec)

Compute basic statistics of the recording `rec` and return them as a
[`DatasetSummary`](@ref): the number of samples, the duration, the number of samples with
the eyes open and closed, and the mean, standard deviation, median, median absolute
deviation, minimum and maximum of each channel.

The median absolute deviation (`mad`) is the median distance of the samples from the
channel's median, without a scaling factor. Unlike the standard deviation, it hardly
changes when a few samples are extreme, so a standard deviation far above it points to
outliers.

An `ArgumentError` is thrown if `rec` is empty or its contents are malformed, as in
[`validate_recording`](@ref). The channels may be any set of channels.

# Examples
```jldoctest
julia> rec = EEGRecording([1.0 10.0; 2.0 20.0; 3.0 90.0], [:O1, :O2], 2.0, [0, 0, 1]);

julia> summary = dataset_summary(rec)
DatasetSummary of 3 samples (1.5 s)
  eyes open:   2 (66.7 %)
  eyes closed: 1 (33.3 %)
  channel       mean       std    median       mad       min       max
  O1             2.0       1.0       2.0       1.0       1.0       3.0
  O2            40.0      43.6      20.0      10.0      10.0      90.0

julia> summary.channels[2].median
20.0
```
"""
function dataset_summary(rec::EEGRecording)
    check_contents(rec)
    n_samples = length(rec.labels)
    n_open = count(==(EYES_OPEN), rec.labels)
    n_closed = count(==(EYES_CLOSED), rec.labels)
    channels = [
        summarize_channel(channel, signal) for
        (channel, signal) in zip(rec.channels, eachcol(rec.data))
    ]
    return DatasetSummary(
        n_samples,
        n_samples / rec.fs,
        n_open,
        n_closed,
        n_open / n_samples,
        n_closed / n_samples,
        channels,
    )
end

function summarize_channel(channel, signal)
    center = median(signal)
    return (;
        channel,
        mean=mean(signal),
        std=std(signal),
        median=center,
        mad=median(abs.(signal .- center)),
        min=minimum(signal),
        max=maximum(signal),
    )
end

# Several lines, used when a summary is displayed in the REPL or in the documentation.
function Base.show(io::IO, ::MIME"text/plain", summary::DatasetSummary)
    percent_open = round(100 * summary.fraction_open; digits=1)
    percent_closed = round(100 * summary.fraction_closed; digits=1)
    statistics = (:mean, :std, :median, :mad, :min, :max)
    name_width, value_width = 8, 10

    println(
        io,
        "DatasetSummary of $(summary.n_samples) samples ",
        "($(round(summary.duration; digits=2)) s)",
    )
    println(io, "  eyes open:   $(summary.n_open) ($percent_open %)")
    println(io, "  eyes closed: $(summary.n_closed) ($percent_closed %)")
    print(io, "  ", rpad("channel", name_width), lpad.(statistics, value_width)...)
    for row in summary.channels
        values = [round(row[name]; digits=1) for name in statistics]
        print(io, "\n  ", rpad(row.channel, name_width), lpad.(values, value_width)...)
    end
    return nothing
end
