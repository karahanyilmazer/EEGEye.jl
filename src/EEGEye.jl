module EEGEye

using DataDeps: DataDep, register, unpack, @datadep_str
using DSP: hanning, periodogram, power
using RecipesBase: @recipe, @series
using Statistics: mean, median, std

include("types.jl")
include("validation.jl")
include("io.jl")
include("stats.jl")
include("preprocessing.jl")
include("spectrum.jl")
include("plotting.jl")

export EEGRecording, EMOTIV_CHANNELS, EMOTIV_SAMPLE_RATE, EYES_OPEN, EYES_CLOSED
export validate_recording
export read_eye_state, load_eye_state
export DatasetSummary, dataset_summary, label_segments
export find_glitches, repair_glitches
export EyeStateSpectra, eye_state_spectra

# DataDeps keeps its registry in memory, so the dataset is registered each time the
# package is loaded rather than once at precompilation.
function __init__()
    register_eye_state_dataset()
    return nothing
end

end # end module
