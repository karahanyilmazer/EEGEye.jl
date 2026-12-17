using EEGEye
using Test
using Aqua: Aqua

@testset "Aqua" begin
    Aqua.test_all(EEGEye)
end
