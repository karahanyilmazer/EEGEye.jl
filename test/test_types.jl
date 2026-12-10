using EEGEye
using Test

@testset "types" begin
    @testset "constants" begin
        @test length(EMOTIV_CHANNELS) == 14
        @test allunique(EMOTIV_CHANNELS)
        @test first(EMOTIV_CHANNELS) == :AF3
        @test last(EMOTIV_CHANNELS) == :AF4
        @test EMOTIV_SAMPLE_RATE === 128.0
        @test EYES_OPEN == 0
        @test EYES_CLOSED == 1
    end

    @testset "EEGRecording constructor" begin
        data = [4300.0 4010.0; 4310.0 4020.0; 4320.0 4030.0]
        rec = @inferred EEGRecording(data, [:AF3, :F7], 128, [0, 0, 1])
        @test rec isa EEGRecording{Float64,Matrix{Float64}}
        @test rec.data === data  # stored without a copy
        @test rec.channels == [:AF3, :F7]
        @test rec.fs === 128.0  # converted from an integer
        @test rec.labels == [0, 0, 1]
        @test rec.labels isa Vector{Int8}

        # The element type and the array type of the data are kept as they are.
        rec32 = EEGRecording(Float32.(data), [:AF3, :F7], 128.0, [0, 0, 1])
        @test rec32 isa EEGRecording{Float32,Matrix{Float32}}
        rec_view = EEGRecording(view(data, 1:2, :), [:AF3, :F7], 128.0, [0, 1])
        @test rec_view.data isa SubArray
        @test rec_view.data == [4300.0 4010.0; 4310.0 4020.0]

        # A sampling rate does not have to be an integer.
        rec_fs = EEGRecording(data, [:AF3, :F7], 14980 / 117, [0, 0, 1])
        @test rec_fs.fs == 14980 / 117
    end

    @testset "show" begin
        data = [4300.0 4010.0; 4310.0 4020.0; 4320.0 4030.0]
        rec = EEGRecording(data, [:AF3, :F7], 128.0, [0, 0, 1])
        @test sprint(show, rec) == "EEGRecording(3 samples × 2 channels, 128.0 Hz)"
        @test sprint(show, MIME("text/plain"), rec) == """
            EEGRecording{Float64} with 3 samples × 2 channels
              sampling rate: 128.0 Hz
              duration: 0.02 s
              channels: AF3, F7
              eye state: 2 open (0), 1 closed (1)"""
    end
end
