using EEGEye
using Test

# A one-channel recording, for tests in which only the labels or the signal matter.
function one_channel_recording(signal, labels; fs=128.0)
    return EEGRecording(reshape(signal, :, 1), [:O1], fs, labels)
end

@testset "label_segments" begin
    @testset "fixture file" begin
        # The labels of the fixture are 0, 0, 0, 1, 1, 0, 1, 1.
        rec = read_eye_state(joinpath(@__DIR__, "data", "eye_state_tiny.arff"))
        segments = @inferred label_segments(rec)
        @test segments == [
            (start=1, stop=3, label=0, duration=3 / 128),
            (start=4, stop=5, label=1, duration=2 / 128),
            (start=6, stop=6, label=0, duration=1 / 128),
            (start=7, stop=8, label=1, duration=2 / 128),
        ]
    end

    @testset "recordings with one segment" begin
        rec = one_channel_recording(zeros(5), ones(Int, 5); fs=2.0)
        @test label_segments(rec) == [(start=1, stop=5, label=1, duration=2.5)]

        rec = one_channel_recording([0.0], [0]; fs=2.0)
        @test label_segments(rec) == [(start=1, stop=1, label=0, duration=0.5)]
    end

    @testset "segments cover the recording without gaps or overlaps" begin
        labels = [1, 0, 0, 1, 0, 1, 1, 1, 0, 0]
        rec = one_channel_recording(zeros(10), labels; fs=14980 / 117)
        segments = label_segments(rec)
        @test reduce(vcat, [s.start:s.stop for s in segments]) == 1:10
        @test all(all(==(s.label), labels[(s.start):(s.stop)]) for s in segments)
        @test all(a.label != b.label for (a, b) in zip(segments, segments[2:end]))
        @test sum(s.duration for s in segments) ≈ 10 / rec.fs
    end

    @testset "malformed recordings" begin
        message = "expected at least one sample, found an empty recording"
        @test_throws ArgumentError(message) label_segments(
            one_channel_recording(Float64[], Int[])
        )
        message = "expected one label per sample, found 3 samples and 2 labels"
        @test_throws ArgumentError(message) label_segments(
            one_channel_recording(zeros(3), [0, 1])
        )
    end
end

@testset "dataset_summary" begin
    @testset "fixture file" begin
        rec = read_eye_state(joinpath(@__DIR__, "data", "eye_state_tiny.arff"))
        summary = @inferred dataset_summary(rec)
        @test summary.n_samples == 8
        @test summary.duration == 8 / 128
        @test (summary.n_open, summary.n_closed) == (4, 4)
        @test (summary.fraction_open, summary.fraction_closed) == (0.5, 0.5)
        @test [row.channel for row in summary.channels] == collect(EMOTIV_CHANNELS)

        # Channel AF3 holds 4101.5, 4102.5, …, 4108.5. The squared distances from the mean
        # add up to 42, so the variance is 42 / 7 = 6. The distances from the median are
        # 0.5, 1.5, 2.5 and 3.5, each twice, so their median is 2.
        af3 = first(summary.channels)
        @test af3.mean ≈ 4105.0
        @test af3.std ≈ sqrt(6)
        @test af3.median ≈ 4105.0
        @test af3.mad ≈ 2.0
        @test (af3.min, af3.max) == (4101.5, 4108.5)

        # Channel AF4 holds 5401.25, 5402.25, …, 5408.25.
        af4 = last(summary.channels)
        @test af4.mean ≈ 5404.75
        @test (af4.min, af4.max) == (5401.25, 5408.25)
    end

    @testset "one extreme sample" begin
        # The mean is 22 and the squared distances from it add up to 7610. The distances
        # from the median 3 are 2, 1, 0, 1 and 97, so their median is 1.
        rec = one_channel_recording([1.0, 2.0, 3.0, 4.0, 100.0], [0, 0, 0, 0, 1])
        o1 = only(dataset_summary(rec).channels)
        @test o1.mean ≈ 22.0
        @test o1.std ≈ sqrt(7610 / 4)
        @test o1.median == 3.0
        @test o1.mad == 1.0
    end

    @testset "unequal number of open and closed samples" begin
        summary = dataset_summary(one_channel_recording(zeros(4), [0, 1, 0, 0]))
        @test (summary.n_open, summary.n_closed) == (3, 1)
        @test (summary.fraction_open, summary.fraction_closed) == (0.75, 0.25)
    end

    @testset "element type of the data is kept" begin
        rec = one_channel_recording(Float32[1, 2, 3], [0, 0, 1])
        o1 = only(dataset_summary(rec).channels)
        @test all(o1[name] isa Float32 for name in (:mean, :std, :median, :mad, :min, :max))
    end

    @testset "the recording is not modified" begin
        signal = [3.0, 1.0, 2.0]
        rec = one_channel_recording(signal, [0, 1, 0])
        dataset_summary(rec)
        @test vec(rec.data) == [3.0, 1.0, 2.0]
        @test rec.labels == [0, 1, 0]
    end

    @testset "malformed recordings" begin
        message =
            "expected only finite values, found 1 non-finite value(s), the first being " *
            "NaN at sample 2 of channel O1"
        @test_throws ArgumentError(message) dataset_summary(
            one_channel_recording([1.0, NaN], [0, 1])
        )
        message =
            "expected every label to be 0 (eyes open) or 1 (eyes closed), found 2 at " *
            "sample 1"
        @test_throws ArgumentError(message) dataset_summary(
            one_channel_recording([1.0, 2.0], [2, 1])
        )
    end

    @testset "show" begin
        rec = EEGRecording([1.0 10.0; 2.0 20.0; 3.0 90.0], [:O1, :O2], 2.0, [0, 0, 1])
        @test sprint(show, MIME("text/plain"), dataset_summary(rec)) == """
            DatasetSummary of 3 samples (1.5 s)
              eyes open:   2 (66.7 %)
              eyes closed: 1 (33.3 %)
              channel       mean       std    median       mad       min       max
              O1             2.0       1.0       2.0       1.0       1.0       3.0
              O2            40.0      43.6      20.0      10.0      10.0      90.0"""
    end
end
