using EEGEye
using Random: Xoshiro
using Statistics: var
using Test

# Total power of a spectral density: the area under it.
total_power(density, freqs) = sum(density) * (freqs[2] - freqs[1])

@testset "eye_state_spectra" begin
    @testset "a sine of amplitude A has the power A²/2" begin
        # 10 Hz with amplitude 3 while the eyes are open, 20 Hz with amplitude 4 while they
        # are closed, on top of a large offset. Several window lengths are used because a
        # missing frequency step in the scaling goes unnoticed at a resolution of 1 Hz.
        fs = 128
        times = (0:(16fs - 1)) ./ fs
        labels = [t < 8 ? 0 : 1 for t in times]
        signal = [
            4000 + (l == 0 ? 3sin(2π * 10t) : 4sin(2π * 20t)) for
            (t, l) in zip(times, labels)
        ]
        rec = EEGRecording([signal;;], [:O1], fs, labels)
        for window_length in (0.5, 1.0, 2.0)
            spectra = @inferred eye_state_spectra(rec; window_length)
            @test spectra.freqs ≈ 0:(1 / window_length):64
            @test spectra.freqs[argmax(spectra.open[:, 1])] == 10
            @test spectra.freqs[argmax(spectra.closed[:, 1])] == 20
            @test total_power(spectra.open, spectra.freqs) ≈ 3^2 / 2 rtol = 1e-3
            @test total_power(spectra.closed, spectra.freqs) ≈ 4^2 / 2 rtol = 1e-3
        end
    end

    @testset "white noise has a flat spectrum with the variance as its area" begin
        noise = 5 .* randn(Xoshiro(1), 128 * 400)
        labels = repeat([0, 1]; inner=128 * 200)
        spectra = eye_state_spectra(EEGRecording([noise;;], [:O1], 128, labels))
        @test total_power(spectra.open, spectra.freqs) ≈ var(noise[labels .== 0]) rtol =
            0.02
        # The density is the variance spread over 0 to 64 Hz. The first bins are left out
        # because the mean of each window is removed.
        @test all(isapprox(25 / 64; rtol=0.35), spectra.open[4:(end - 1), 1])
    end

    @testset "windows stay within a segment" begin
        # Segments of 10, 3, 9 and 4 samples. Windows of 4 samples start every 2 samples:
        # 4 of them fit into 10 samples, none into 3, 3 into 9 and 1 into 4.
        labels = [fill(0, 10); fill(1, 3); fill(0, 9); fill(1, 4)]
        signal = sin.(1:26)
        rec = EEGRecording([signal;;], [:O1], 2.0, labels)
        spectra = eye_state_spectra(rec; window_length=2)
        @test (spectra.n_windows_open, spectra.n_windows_closed) == (4 + 3, 1)

        # What happens in the closed segments does not reach the spectrum of open eyes.
        disturbed = copy(signal)
        disturbed[labels .== 1] .*= 1000
        rec = EEGRecording([disturbed;;], [:O1], 2.0, labels)
        spectra_disturbed = eye_state_spectra(rec; window_length=2)
        @test spectra_disturbed.open == spectra.open
        @test spectra_disturbed.closed != spectra.closed
    end

    @testset "each column is one channel" begin
        # As many samples per window as channels, so that swapped axes would go unnoticed
        # by the size alone.
        data = randn(Xoshiro(2), 16, 4)
        labels = repeat([0, 1]; inner=8)
        channels = [:P7, :O1, :O2, :P8]
        spectra = eye_state_spectra(
            EEGRecording(data, channels, 4, labels); window_length=1
        )
        @test spectra.channels == channels
        @test size(spectra.open) == size(spectra.closed) == (3, 4)
        for column in 1:4
            alone = EEGRecording(data[:, [column]], channels[[column]], 4, labels)
            @test eye_state_spectra(alone; window_length=1).open ==
                spectra.open[:, [column]]
        end
    end

    @testset "sampling rate that is not a whole number" begin
        # 2 s at 14980 / 117 Hz are 256.07 samples, so a window has 256.
        fs = 14980 / 117
        rec = EEGRecording(randn(Xoshiro(3), 1024, 1), [:O1], fs, repeat([0, 1]; inner=512))
        spectra = eye_state_spectra(rec)
        @test length(spectra.freqs) == 129
        @test last(spectra.freqs) ≈ fs / 2
    end

    @testset "window length that a fast Fourier transform would pad" begin
        # 127 is a prime number. Without padding there are 64 frequencies up to 63 / 127 fs.
        rec = EEGRecording(randn(Xoshiro(4), 508, 1), [:O1], 127, repeat([0, 1]; inner=254))
        spectra = eye_state_spectra(rec; window_length=1)
        @test spectra.freqs ≈ 0:63
        @test size(spectra.open) == (64, 1)
    end

    @testset "the recording is not modified" begin
        data = randn(Xoshiro(5), 16, 1)
        rec = EEGRecording(copy(data), [:O1], 4, repeat([0, 1]; inner=8))
        eye_state_spectra(rec; window_length=1)
        @test rec.data == data
    end

    @testset "malformed input" begin
        rec = EEGRecording(zeros(16, 1), [:O1], 4, [fill(0, 13); fill(1, 3)])
        for window_length in (0, -1.0, 0.5, NaN, Inf)
            message =
                "expected a finite window length of at least 4 samples (1.0 s), found " *
                "$window_length s"
            @test_throws ArgumentError(message) eye_state_spectra(rec; window_length)
        end

        message = "expected at least one segment of 1.0 s or more with the eyes closed, found none"
        @test_throws ArgumentError(message) eye_state_spectra(rec; window_length=1)

        message = "expected one label per sample, found 3 samples and 2 labels"
        @test_throws ArgumentError(message) eye_state_spectra(
            EEGRecording(zeros(3, 1), [:O1], 4, [0, 1])
        )
    end
end
