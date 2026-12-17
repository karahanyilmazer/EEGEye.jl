using EEGEye
using Test

# A valid recording of the 14 Emotiv channels. Each test below breaks one property of it.
function valid_recording(; n_samples=8)
    data = [4000.0 + 100 * channel + sample for sample in 1:n_samples, channel in 1:14]
    labels = [sample <= n_samples ÷ 2 ? 0 : 1 for sample in 1:n_samples]
    return EEGRecording(data, collect(EMOTIV_CHANNELS), 128.0, labels)
end

@testset "validate_recording" begin
    @testset "valid recordings pass" begin
        rec = valid_recording()
        @test validate_recording(rec) === rec
        @test (@inferred validate_recording(rec)) === rec

        # As many samples as channels: rows and columns must not be confused.
        @test size(validate_recording(valid_recording(; n_samples=14)).data) == (14, 14)

        # A sampling rate that is not an integer.
        rec_fs = EEGRecording(rec.data, rec.channels, 14980 / 117, rec.labels)
        @test validate_recording(rec_fs) === rec_fs

        # Other element types of the data.
        rec32 = EEGRecording(Float32.(rec.data), rec.channels, rec.fs, rec.labels)
        @test validate_recording(rec32) === rec32
        rec_int = EEGRecording(round.(Int, rec.data), rec.channels, rec.fs, rec.labels)
        @test validate_recording(rec_int) === rec_int

        # Large finite values are valid.
        data = copy(rec.data)
        data[3, 7] = 715897.0
        rec_large = EEGRecording(data, rec.channels, rec.fs, rec.labels)
        @test validate_recording(rec_large) === rec_large
    end

    @testset "the recording is not modified" begin
        rec = valid_recording()
        data, channels, labels = copy(rec.data), copy(rec.channels), copy(rec.labels)
        validate_recording(rec)
        @test rec.data == data
        @test rec.channels == channels
        @test rec.labels == labels
    end

    @testset "number of labels" begin
        rec = valid_recording()
        bad = EEGRecording(rec.data, rec.channels, rec.fs, rec.labels[1:7])
        message = "expected one label per sample, found 8 samples and 7 labels"
        @test_throws ArgumentError(message) validate_recording(bad)
    end

    @testset "number of channel names" begin
        rec = valid_recording()
        bad = EEGRecording(rec.data, rec.channels[1:13], rec.fs, rec.labels)
        message =
            "expected one channel name per column of `data`, found 14 columns and " *
            "13 channel names"
        @test_throws ArgumentError(message) validate_recording(bad)
    end

    @testset "empty recording" begin
        bad = EEGRecording(zeros(0, 14), collect(EMOTIV_CHANNELS), 128.0, Int[])
        message = "expected at least one sample, found an empty recording"
        @test_throws ArgumentError(message) validate_recording(bad)
    end

    @testset "channel names and order" begin
        rec = valid_recording()
        expected =
            "expected the 14 Emotiv channels AF3, F7, F3, FC5, T7, P7, O1, O2, P8, T8, " *
            "FC6, F4, F8, AF4 in this order, "

        swapped = copy(rec.channels)
        swapped[7], swapped[8] = swapped[8], swapped[7]  # O1 and O2
        bad_order = EEGRecording(rec.data, swapped, rec.fs, rec.labels)
        message =
            expected *
            "found 14 channels: AF3, F7, F3, FC5, T7, P7, O2, O1, P8, T8, FC6, F4, F8, AF4"
        @test_throws ArgumentError(message) validate_recording(bad_order)

        one_missing = EEGRecording(
            rec.data[:, 1:13], rec.channels[1:13], rec.fs, rec.labels
        )
        message =
            expected *
            "found 13 channels: AF3, F7, F3, FC5, T7, P7, O1, O2, P8, T8, FC6, F4, F8"
        @test_throws ArgumentError(message) validate_recording(one_missing)
    end

    @testset "sampling rate $fs" for fs in (0.0, -128.0, NaN, Inf)
        rec = valid_recording()
        bad = EEGRecording(rec.data, rec.channels, fs, rec.labels)
        message = "expected a positive, finite sampling rate in Hz, found $fs"
        @test_throws ArgumentError(message) validate_recording(bad)
    end

    @testset "label values" begin
        rec = valid_recording()
        labels = copy(rec.labels)
        labels[5] = 2
        bad = EEGRecording(rec.data, rec.channels, rec.fs, labels)
        message =
            "expected every label to be 0 (eyes open) or 1 (eyes closed), found 2 at " *
            "sample 5"
        @test_throws ArgumentError(message) validate_recording(bad)
    end

    @testset "non-finite values" begin
        rec = valid_recording()

        data = copy(rec.data)
        data[3, 7] = NaN
        bad_nan = EEGRecording(data, rec.channels, rec.fs, rec.labels)
        message =
            "expected only finite values, found 1 non-finite value(s), the first being " *
            "NaN at sample 3 of channel O1"
        @test_throws ArgumentError(message) validate_recording(bad_nan)

        data = copy(rec.data)
        data[2, 1] = Inf
        data[6, 14] = -Inf
        bad_inf = EEGRecording(data, rec.channels, rec.fs, rec.labels)
        message =
            "expected only finite values, found 2 non-finite value(s), the first being " *
            "Inf at sample 2 of channel AF3"
        @test_throws ArgumentError(message) validate_recording(bad_inf)
    end
end
