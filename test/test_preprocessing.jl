using EEGEye
using Test

# A recording with the given samples × channels matrix and only open eyes.
function open_eyes_recording(data)
    channels = [:O1, :O2, :P7][axes(data, 2)]
    return EEGRecording(data, channels, 128.0, zeros(Int, size(data, 1)))
end

@testset "find_glitches" begin
    @testset "distance in median absolute deviations" begin
        # The median is 3 and the distances from it are 2, 1, 0, 1 and 97, so the median
        # absolute deviation is 1 and the last sample is 97 of them away.
        rec = open_eyes_recording([1.0; 2.0; 3.0; 4.0; 100.0;;])
        @test @inferred(find_glitches(rec)) == [5]
        @test find_glitches(rec; threshold=96.9) == [5]
        @test find_glitches(rec; threshold=97) == Int[]  # the limit itself is allowed
    end

    @testset "values far below the median are found too" begin
        @test find_glitches(open_eyes_recording([1.0; -99.0; 3.0; 4.0; 5.0;;])) == [2]
    end

    @testset "one channel is enough, and each sample is listed once" begin
        data = [1.0 10.0; 900.0 20.0; 3.0 30.0; 900.0 9000.0; 5.0 50.0; 6.0 60.0; 7.0 70.0]
        @test find_glitches(open_eyes_recording(data)) == [2, 4]
    end

    @testset "a huge glitch does not hide a smaller one" begin
        # With mean and standard deviation, only the first of the two would stand out.
        signal = [1.0, 2.0, 3.0, 1e6, 5.0, 6.0, 7.0, 500.0, 9.0]
        @test find_glitches(open_eyes_recording(reshape(signal, :, 1))) == [4, 8]
    end

    @testset "malformed input" begin
        rec = open_eyes_recording([1.0; 2.0; 3.0;;])
        for threshold in (0, -1.0, NaN, Inf)
            message = "expected a positive, finite threshold, found $threshold"
            @test_throws ArgumentError(message) find_glitches(rec; threshold)
        end

        # O2 is constant for more than half of the samples.
        message =
            "expected every channel to vary, found a median absolute deviation of 0 in " *
            "channel O2"
        rec = open_eyes_recording([1.0 5.0; 2.0 5.0; 3.0 5.001])
        @test_throws ArgumentError(message) find_glitches(rec)

        message = "expected at least one sample, found an empty recording"
        @test_throws ArgumentError(message) find_glitches(open_eyes_recording(zeros(0, 1)))
    end
end

@testset "repair_glitches" begin
    @testset "all channels are interpolated at a glitch" begin
        # Only O1 is extreme at sample 3, but 35 in O2 is replaced as well.
        rec = open_eyes_recording([1.0 10.0; 2.0 20.0; 900.0 35.0; 4.0 40.0; 5.0 50.0])
        repaired = @inferred repair_glitches(rec)
        @test repaired.data ≈ [1.0 10.0; 2.0 20.0; 3.0 30.0; 4.0 40.0; 5.0 50.0]
        @test repaired.channels == rec.channels
        @test repaired.fs == rec.fs
        @test repaired.labels == rec.labels
    end

    @testset "neighbouring glitches" begin
        # The gap between 2 and 8 is closed in three equal steps.
        signal = [1.0, 2.0, 900.0, -900.0, 8.0, 7.0, 6.0]
        repaired = repair_glitches(open_eyes_recording(reshape(signal, :, 1)))
        @test vec(repaired.data) ≈ [1.0, 2.0, 4.0, 6.0, 8.0, 7.0, 6.0]
    end

    @testset "glitches at the start and end" begin
        signal = [900.0, 900.0, 3.0, 4.0, 5.0, 6.0, 7.0, -900.0]
        repaired = repair_glitches(open_eyes_recording(reshape(signal, :, 1)))
        @test vec(repaired.data) ≈ [3.0, 3.0, 3.0, 4.0, 5.0, 6.0, 7.0, 7.0]
    end

    @testset "a recording without glitches stays the same" begin
        rec = open_eyes_recording([1.0; 2.0; 3.0;;])
        @test repair_glitches(rec).data == rec.data
    end

    @testset "element type" begin
        single = open_eyes_recording(Float32[1; 2; 900; 4; 5;;])
        @test repair_glitches(single).data == Float32[1; 2; 3; 4; 5;;]
        @test eltype(repair_glitches(single).data) == Float32

        # Interpolated values need not be whole numbers.
        whole = open_eyes_recording([1; 2; 900; 5; 6;;])
        @test repair_glitches(whole).data == [1.0; 2.0; 3.5; 5.0; 6.0;;]
    end

    @testset "the recording is not modified" begin
        rec = open_eyes_recording([1.0; 2.0; 900.0; 4.0; 5.0;;])
        repaired = repair_glitches(rec)
        repaired.data[1] = -1.0
        repaired.labels[1] = 1
        @test vec(rec.data) == [1.0, 2.0, 900.0, 4.0, 5.0]
        @test rec.labels == zeros(5)
    end

    @testset "nothing left to interpolate from" begin
        # Every sample is 1 away from the median 0, and so is the median distance.
        rec = open_eyes_recording([-1.0; 1.0; -1.0; 1.0;;])
        message = "expected at least one sample without a glitch, found none"
        @test_throws ArgumentError(message) repair_glitches(rec; threshold=0.5)
    end
end
