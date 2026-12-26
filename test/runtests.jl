using EEGEye
using Test

@testset "EEGEye.jl" begin
    include("test_aqua.jl")
    include("test_types.jl")
    include("test_validation.jl")
    include("test_io.jl")
    include("test_stats.jl")
    include("test_preprocessing.jl")
    include("test_spectrum.jl")
    include("test_plotting.jl")
end
