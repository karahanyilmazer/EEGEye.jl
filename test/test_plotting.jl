using EEGEye
using RecipesBase: RecipesBase
using Test

# Recipes ask this function which keyword arguments are plot attributes. Plots.jl defines
# it, so these tests, which do not load Plots.jl, need a stand-in: `spacing` is the only
# keyword argument that belongs to our recipe.
RecipesBase.is_key_supported(key::Symbol) = key != :spacing

# What Plots.jl receives for `plot(rec; kwargs...)`: one entry per group of lines or
# shapes, each with its data (`args`) and its settings (`plotattributes`). This tests the
# recipe without loading Plots.jl.
function recipe_output(rec; kwargs...)
    return RecipesBase.apply_recipe(Dict{Symbol,Any}(kwargs), rec)
end

@testset "plot recipe" begin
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
