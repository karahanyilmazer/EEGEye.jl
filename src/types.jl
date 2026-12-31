"""
    EMOTIV_CHANNELS

Names of the 14 EEG channels of the Emotiv headset, in the column order of the EEG Eye
State dataset: AF3, F7, F3, FC5, T7, P7, O1, O2, P8, T8, FC6, F4, F8, AF4.
"""
const EMOTIV_CHANNELS = (
    :AF3, :F7, :F3, :FC5, :T7, :P7, :O1, :O2, :P8, :T8, :FC6, :F4, :F8, :AF4
)

"""
    EMOTIV_SAMPLE_RATE

Nominal sampling rate of the Emotiv headset in Hz.

The EEG Eye State file has no time column. Its 14,980 samples span about 117 s, which
agrees with the nominal rate, so the nominal rate is the default wherever a sampling
rate is needed.
"""
const EMOTIV_SAMPLE_RATE = 128.0

"""
    EYES_OPEN

Label of a sample recorded with the eyes open (`0`). See also [`EYES_CLOSED`](@ref).
"""
const EYES_OPEN = Int8(0)

"""
    EYES_CLOSED

Label of a sample recorded with the eyes closed (`1`). See also [`EYES_OPEN`](@ref).
"""
const EYES_CLOSED = Int8(1)

"""
    EEGRecording(data, channels, fs, labels)

A continuous multi-channel EEG recording with one eye-state label per sample.

# Fields
- `data`: matrix of size samples × channels, in the amplifier's raw units (µV). Each
  column holds one channel.
- `channels`: channel names, one per column of `data`.
- `fs`: sampling rate in Hz. It is a `Float64` because a sampling rate need not be an
  integer.
- `labels`: eye state of each sample, [`EYES_OPEN`](@ref) (`0`) or
  [`EYES_CLOSED`](@ref) (`1`).

The constructor converts `fs` to `Float64` and `labels` to `Vector{Int8}`, and stores
`data` without copying it. It does not check the contents; use
[`validate_recording`](@ref) for that. [`read_eye_state`](@ref) and
[`load_eye_state`](@ref) return recordings that are already validated.

With [Plots.jl](https://docs.juliaplots.org/stable/) loaded, `plot(rec)` draws all
channels below each other and shades the periods with closed eyes. The keyword argument
`spacing` sets the distance between two channels in µV (default: 150).

# Examples
```jldoctest
julia> data = [4300.0 4010.0; 4310.0 4020.0; 4320.0 4030.0];

julia> rec = EEGRecording(data, [:AF3, :F7], 128, [0, 0, 1])
EEGRecording{Float64} with 3 samples × 2 channels
  sampling rate: 128.0 Hz
  duration: 0.02 s
  channels: AF3, F7
  eye state: 2 open (0), 1 closed (1)

julia> rec.data[1, 2]
4010.0
```
"""
struct EEGRecording{T<:Real,M<:AbstractMatrix{T}}
    data::M
    channels::Vector{Symbol}
    fs::Float64
    labels::Vector{Int8}
end

function EEGRecording(data::AbstractMatrix{T}, channels, fs, labels) where {T<:Real}
    return EEGRecording{T,typeof(data)}(data, channels, fs, labels)
end

# One line, used when a recording is printed inside other output.
function Base.show(io::IO, rec::EEGRecording)
    n_samples, n_channels = size(rec.data)
    print(io, "EEGRecording($n_samples samples × $n_channels channels, $(rec.fs) Hz)")
    return nothing
end

# Several lines, used when a recording is displayed in the REPL or in the documentation.
function Base.show(io::IO, ::MIME"text/plain", rec::EEGRecording{T}) where {T}
    n_samples, n_channels = size(rec.data)
    duration = round(n_samples / rec.fs; digits=2)
    n_open = count(==(EYES_OPEN), rec.labels)
    n_closed = count(==(EYES_CLOSED), rec.labels)
    println(io, "EEGRecording{$T} with $n_samples samples × $n_channels channels")
    println(io, "  sampling rate: $(rec.fs) Hz")
    println(io, "  duration: $duration s")
    println(io, "  channels: ", join(rec.channels, ", "))
    print(io, "  eye state: $n_open open ($EYES_OPEN), $n_closed closed ($EYES_CLOSED)")
    return nothing
end
