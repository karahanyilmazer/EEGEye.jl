# Default length in seconds of the windows whose spectra are averaged. It gives a frequency
# resolution of 0.5 Hz.
const DEFAULT_WINDOW_LENGTH = 2.0

# A Hann window is zero at both ends, so shorter windows keep next to nothing of the signal.
const MIN_WINDOW_SAMPLES = 4

"""
    EyeStateSpectra

Power spectra of an [`EEGRecording`](@ref) with the eyes open and closed, as returned by
[`eye_state_spectra`](@ref).

With Plots.jl loaded, `plot(spectra)` draws one panel per channel. The keyword argument
`freq_range` sets the first and last frequency shown, in Hz (default `(1, 40)`).

# Fields
- `freqs`: frequencies in Hz.
- `channels`: channel names.
- `open`, `closed`: power spectral density with the eyes open and closed, in µV²/Hz. Both
  are matrices with one row per frequency and one column per channel.
- `n_windows_open`, `n_windows_closed`: number of windows averaged for each eye state.
"""
struct EyeStateSpectra
    freqs::Vector{Float64}
    channels::Vector{Symbol}
    open::Matrix{Float64}
    closed::Matrix{Float64}
    n_windows_open::Int
    n_windows_closed::Int
end

"""
    eye_state_spectra(rec; window_length=$DEFAULT_WINDOW_LENGTH)

Estimate the power spectral density of each channel of the recording `rec`, separately for
the samples with open and closed eyes, and return them as [`EyeStateSpectra`](@ref).

This is Welch's method, applied within the segments of [`label_segments`](@ref): every
segment is cut into windows of `window_length` seconds that overlap by half, the mean of
each window is subtracted, and the spectra of all Hann-tapered windows of one eye state are
averaged. No window contains a change of the eye state. Segments shorter than one window are
left out, and so are samples at the end of a segment that do not fill a window.

A longer window separates frequencies better (the resolution is `1 / window_length` Hz) but
leaves fewer windows to average, which makes the spectra noisier.

Call [`repair_glitches`](@ref) first: one extreme sample can hide the whole spectrum.

An `ArgumentError` is thrown if a window has fewer than $MIN_WINDOW_SAMPLES samples, if
either eye state has no segment of at least one window, or if `rec` is empty or its contents
are malformed, as in [`validate_recording`](@ref). The channels may be any set of channels.

# Examples
```jldoctest
julia> times = (0:1023) ./ 128;

julia> labels = [t < 4 ? 0 : 1 for t in times];

julia> signal = [(1 + label) * sin(2π * 10 * t) for (t, label) in zip(times, labels)];

julia> spectra = eye_state_spectra(EEGRecording([signal;;], [:O1], 128, labels))
EyeStateSpectra of 1 channel
  frequencies: 0.0 to 64.0 Hz in steps of 0.5 Hz
  windows: 3 open, 3 closed
  channels: O1

julia> spectra.freqs[argmax(spectra.closed[:, 1])]
10.0
```
"""
function eye_state_spectra(rec::EEGRecording; window_length::Real=DEFAULT_WINDOW_LENGTH)
    check_contents(rec)
    n_window = window_samples(window_length, rec.fs)
    open, n_windows_open = average_spectrum(rec, EYES_OPEN, n_window)
    closed, n_windows_closed = average_spectrum(rec, EYES_CLOSED, n_window)
    freqs = (0:(n_window ÷ 2)) .* (rec.fs / n_window)
    return EyeStateSpectra(
        freqs, copy(rec.channels), open, closed, n_windows_open, n_windows_closed
    )
end

function window_samples(window_length, fs)
    n_window = isfinite(window_length) ? round(Int, window_length * fs) : 0
    if n_window < MIN_WINDOW_SAMPLES
        throw(
            ArgumentError(
                "expected a finite window length of at least $MIN_WINDOW_SAMPLES samples " *
                "($(MIN_WINDOW_SAMPLES / fs) s), found $window_length s",
            ),
        )
    end
    return n_window
end

# First sample of each window of `n_window` samples that lies within a segment with the eye
# state `label`. Neighbouring windows overlap by half.
function window_starts(rec, label, n_window)
    return [
        start for segment in label_segments(rec) if segment.label == label for
        start in (segment.start):(n_window ÷ 2):(segment.stop - n_window + 1)
    ]
end

# Mean spectrum of all windows with the eye state `label` as a frequencies × channels
# matrix, and the number of windows.
function average_spectrum(rec, label, n_window)
    starts = window_starts(rec, label, n_window)
    if isempty(starts)
        state = label == EYES_OPEN ? "open" : "closed"
        throw(
            ArgumentError(
                "expected at least one segment of $(n_window / rec.fs) s or more with the " *
                "eyes $state, found none",
            ),
        )
    end
    total = zeros(n_window ÷ 2 + 1, length(rec.channels))
    for start in starts
        window = view(rec.data, start:(start + n_window - 1), :)
        for (column, signal) in pairs(eachcol(window))
            total[:, column] .+= window_spectrum(signal, rec.fs)
        end
    end
    return total ./ length(starts), length(starts)
end

# One-sided power spectral density of one window. `nfft` is set because DSP.jl would
# otherwise pad some window lengths with zeros, which changes the frequencies.
function window_spectrum(signal, fs)
    centered = signal .- mean(signal)
    return power(periodogram(centered; nfft=length(signal), fs, window=hanning))
end

# Several lines, used when the spectra are displayed in the REPL or in the documentation.
function Base.show(io::IO, ::MIME"text/plain", spectra::EyeStateSpectra)
    n_channels = length(spectra.channels)
    step = round(spectra.freqs[2] - spectra.freqs[1]; digits=3)
    last_freq = round(last(spectra.freqs); digits=3)
    println(io, "EyeStateSpectra of $n_channels ", n_channels == 1 ? "channel" : "channels")
    println(io, "  frequencies: 0.0 to $last_freq Hz in steps of $step Hz")
    println(
        io, "  windows: $(spectra.n_windows_open) open, $(spectra.n_windows_closed) closed"
    )
    print(io, "  channels: ", join(spectra.channels, ", "))
    return nothing
end
