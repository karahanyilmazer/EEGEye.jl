using EEGEye
using RecipesBase: RecipesBase
using Test

# Recipes ask this function which keyword arguments are plot attributes. Plots.jl defines
# it, so these tests, which do not load Plots.jl, need a stand-in: `spacing` and
# `freq_range` are the only keyword arguments that belong to our recipes.
RecipesBase.is_key_supported(key::Symbol) = key ∉ (:spacing, :freq_range)

# What Plots.jl receives for `plot(objects...; kwargs...)`: one entry per group of lines or
# shapes, each with its data (`args`) and its settings (`plotattributes`). This tests the
# recipe without loading Plots.jl.
function recipe_output(objects...; kwargs...)
    return RecipesBase.apply_recipe(Dict{Symbol,Any}(kwargs), objects...)
end

@testset "plot recipe for recordings" begin
    # Sampled at 2 Hz. The medians are 2 and 20; the last sample of O2 is extreme.
    data = [1.0 10.0; 2.0 20.0; 3.0 900.0]
    rec = EEGRecording(data, [:O1, :O2], 2.0, [0, 1, 1])

    @testset "traces" begin
        _, traces = recipe_output(rec; spacing=100)
        times, stacked = traces.args
        @test times == [0.0, 0.5, 1.0]
        # O1 is drawn around 100 and O2 below it around 0.
        @test stacked ≈ [99.0 -10.0; 100.0 0.0; 101.0 880.0]
        @test traces.plotattributes[:yticks] == ([100, 0], ["O1", "O2"])
    end

    @testset "limits do not depend on extreme samples" begin
        _, traces = recipe_output(rec; spacing=100)
        @test traces.plotattributes[:xlims] == (0, 1.5)
        @test traces.plotattributes[:ylims] == (-100, 200)
    end

    @testset "shading of closed eyes" begin
        shading, _ = recipe_output(rec; spacing=100)
        @test shading.plotattributes[:seriestype] == :shape
        # Samples 2 and 3 are closed and each sample lasts 0.5 s, so one rectangle covers
        # 0.5 to 1.5 s at the full height of the plot, -100 to 200.
        @test shading.args == ([0.5, 1.5, 1.5, 0.5], [-100, -100, 200, 200])

        # Two closed segments give two rectangles, separated by NaN.
        rec_two = EEGRecording(zeros(5, 1), [:O1], 1.0, [1, 0, 0, 1, 1])
        x, y = first(recipe_output(rec_two; spacing=10)).args
        @test isequal(x, [0.0, 1.0, 1.0, 0.0, NaN, 3.0, 5.0, 5.0, 3.0])
        @test isequal(y, [-10, -10, 10, 10, NaN, -10, -10, 10, 10])
    end

    @testset "no shading if the eyes are always open" begin
        rec_open = EEGRecording(zeros(3, 1), [:O1], 1.0, [0, 0, 0])
        traces = only(recipe_output(rec_open))
        @test traces.plotattributes[:seriestype] == :path
    end

    @testset "the caller can override the defaults" begin
        _, traces = recipe_output(rec; xlims=(0, 1), seriescolor=:red)
        @test traces.plotattributes[:xlims] == (0, 1)
        @test traces.plotattributes[:seriescolor] == :red
    end

    @testset "the recording is not modified" begin
        recipe_output(rec)
        @test rec.data == [1.0 10.0; 2.0 20.0; 3.0 900.0]
    end

    @testset "invalid input" begin
        for spacing in (0, -1.0, NaN, Inf)
            message = "expected a positive, finite spacing in µV, found $spacing"
            @test_throws ArgumentError(message) recipe_output(rec; spacing)
        end
        message = "expected one label per sample, found 3 samples and 2 labels"
        @test_throws ArgumentError(message) recipe_output(
            EEGRecording(zeros(3, 1), [:O1], 1.0, [0, 1])
        )
    end
end

@testset "plot recipe for two versions of a recording" begin
    # Sample 3 of O1 is replaced, O2 stays the same. The medians are 4 and 30.
    data = [1.0 10.0; 2.0 20.0; 900.0 30.0; 4.0 40.0; 5.0 50.0]
    before = EEGRecording(data, [:O1, :O2], 2.0, [0, 0, 1, 1, 1])
    after = EEGRecording(
        [1.0 10.0; 2.0 20.0; 3.0 30.0; 4.0 40.0; 5.0 50.0], [:O1, :O2], 2.0, [0, 0, 1, 1, 1]
    )

    @testset "only the changed samples and their neighbours are drawn twice" begin
        original, _ = recipe_output(before, after; spacing=100)
        times, stacked = original.args
        @test times == [0.0, 0.5, 1.0, 1.5, 2.0]
        # O1 is drawn around 100 and O2 would be around 0. `NaN` is not drawn.
        @test isequal(stacked, [NaN NaN; 98.0 NaN; 996.0 NaN; 100.0 NaN; NaN NaN])
        @test original.plotattributes[:label] == ["original, where it differs" ""]
    end

    @testset "a changed first and last sample" begin
        flat = EEGRecording([1.0; 2.0; 3.0; 4.0; 5.0;;], [:O1], 1.0, zeros(Int, 5))
        ends = EEGRecording([0.0; 2.0; 3.0; 4.0; 9.0;;], [:O1], 1.0, zeros(Int, 5))
        original, _ = recipe_output(flat, ends; spacing=10)
        @test isequal(vec(original.args[2]), [-2.0, -1.0, NaN, 1.0, 2.0])
    end

    @testset "the second version is drawn like a single recording" begin
        _, repaired = recipe_output(before, after; spacing=100)
        @test repaired.args === (after,)
        @test repaired.plotattributes[:spacing] == 100
    end

    @testset "the recordings are not modified" begin
        recipe_output(before, after)
        @test before.data == data
        @test after.data[:, 1] == 1:5
    end

    @testset "invalid input" begin
        others = (
            channels=EEGRecording(data, [:O1, :P7], 2.0, before.labels),
            fs=EEGRecording(data, [:O1, :O2], 4.0, before.labels),
            labels=EEGRecording(data, [:O1, :O2], 2.0, [0, 0, 0, 1, 1]),
        )
        for (field, other) in pairs(others)
            message = "expected two versions of the same recording, found different `$field`"
            @test_throws ArgumentError(message) recipe_output(before, other)
        end
        message = "expected a positive, finite spacing in µV, found 0"
        @test_throws ArgumentError(message) recipe_output(before, after; spacing=0)
    end
end

@testset "plot recipe for spectra" begin
    freqs = [0.0, 10.0, 20.0, 30.0, 40.0, 50.0]
    open = [1.0 7.0; 2.0 8.0; 3.0 9.0; 4.0 10.0; 5.0 11.0; 6.0 12.0]
    spectra = EyeStateSpectra(freqs, [:O1, :O2], open, 100 .* open, 5, 4)

    @testset "one panel per channel with a line per eye state" begin
        series = recipe_output(spectra)
        @test [s.plotattributes[:subplot] for s in series] == [1, 1, 2, 2]
        @test [s.plotattributes[:title] for s in series] == ["O1", "O1", "O2", "O2"]
        @test [s.plotattributes[:label] for s in series] == ["eyes open", "eyes closed", "", ""]
        # All panels share their axes, so that the channels can be compared.
        @test all(s.plotattributes[:link] == :all for s in series)
        # Only 10 to 40 Hz are shown by default.
        @test all(s.args[1] == [10.0, 20.0, 30.0, 40.0] for s in series)
        @test series[1].args[2] == [2.0, 3.0, 4.0, 5.0]
        @test series[4].args[2] == [800.0, 900.0, 1000.0, 1100.0]
    end

    @testset "the caller can override the defaults" begin
        series = recipe_output(spectra; freq_range=(20, 30), yscale=:identity)
        @test all(s.args[1] == [20.0, 30.0] for s in series)
        @test all(s.plotattributes[:yscale] == :identity for s in series)
    end

    @testset "invalid frequency range $freq_range" for freq_range in (
        (0, 40), (11, 19), (30, 20), (NaN, 40)
    )
        message =
            "expected a frequency range above 0 Hz that contains at least two of the " *
            "spectrum's frequencies, found $freq_range"
        @test_throws ArgumentError(message) recipe_output(spectra; freq_range)
    end
end
