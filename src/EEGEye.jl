module EEGEye

using DataDeps: DataDep, register, unpack, @datadep_str

include("types.jl")
include("validation.jl")
include("io.jl")

export EEGRecording, EMOTIV_CHANNELS, EMOTIV_SAMPLE_RATE, EYES_OPEN, EYES_CLOSED
export validate_recording
export read_eye_state, load_eye_state

# DataDeps keeps its registry in memory, so the dataset is registered each time the
# package is loaded rather than once at precompilation.
function __init__()
    register_eye_state_dataset()
    return nothing
end

end # end module
