# Name of the eye-state column in both file formats; it is always the last column.
const LABEL_COLUMN = "eyeDetection"

const EYE_STATE_URL = "https://archive.ics.uci.edu/static/public/264/eeg+eye+state.zip"
const EYE_STATE_SHA256 = "49e7cbd14d303d63e772c7fcffa6b063bc52b97a7fa01b1135a9907b7715f415"

"""
    read_eye_state(path; fs=EMOTIV_SAMPLE_RATE)

Read the EEG Eye State recording from the file at `path` and return it as a validated
[`EEGRecording`](@ref).

The file extension selects the format:

- `.arff`: the original file from the UCI Machine Learning Repository. Only the part of
  the ARFF format that this file uses is supported: an `@ATTRIBUTE` line per column,
  then `@DATA`, then one comma-separated row per sample.
- `.csv`: a single header line with the comma-separated column names, followed by the
  same rows.

In both formats the last column must be `eyeDetection` with the values `0` (eyes open)
or `1` (eyes closed), and all other columns are EEG channels. The files contain no time
stamps, so the sampling rate `fs` (in Hz) is a keyword argument.

An `ArgumentError` is thrown if the file is missing, has another extension, cannot be
parsed (the message names the line), or fails [`validate_recording`](@ref).

See also [`load_eye_state`](@ref), which downloads the file first.
"""
function read_eye_state(path::AbstractString; fs::Real=EMOTIV_SAMPLE_RATE)
    extension = lowercase(last(splitext(path)))
    if extension != ".arff" && extension != ".csv"
        throw(
            ArgumentError(
                "expected a file with the extension .arff or .csv, found \"$path\""
            ),
        )
    end
    if !isfile(path)
        throw(ArgumentError("expected a file at \"$path\", found none"))
    end
    lines = readlines(path)
    column_names, first_row = if extension == ".arff"
        parse_arff_header(lines)
    else
        parse_csv_header(lines)
    end
    channels = channel_names(column_names)
    data, labels = parse_rows(lines, first_row, length(column_names))
    return validate_recording(EEGRecording(data, channels, fs, labels))
end

"""
    load_eye_state(; fs=EMOTIV_SAMPLE_RATE)

Load the EEG Eye State recording and return it as a validated [`EEGRecording`](@ref)
with 14,980 samples of 14 channels.

On first use the file is downloaded from the UCI Machine Learning Repository with
[DataDeps.jl](https://github.com/oxinabox/DataDeps.jl), which asks for confirmation,
checks the SHA-256 checksum of the download and keeps the file for later calls. Set the
environment variable `DATADEPS_ALWAYS_ACCEPT` to `true` to skip the question, for
example on a CI server.

The file contains no time stamps, so the sampling rate `fs` (in Hz) is a keyword
argument.

The dataset is licensed under CC BY 4.0. Please cite it when you use it: Roesler, O.
(2013). EEG Eye State [Dataset]. UCI Machine Learning Repository.
<https://doi.org/10.24432/C57G7J>

See also [`read_eye_state`](@ref) for reading a file that is already on disk.
"""
function load_eye_state(; fs::Real=EMOTIV_SAMPLE_RATE)
    return read_eye_state(datadep"EEGEyeState/EEG Eye State.arff"; fs)
end

# Tell DataDeps where the dataset is and what to show before downloading it. The name
# "EEGEyeState" is the one `load_eye_state` asks for.
function register_eye_state_dataset()
    register(
        DataDep(
            "EEGEyeState",
            """
            Dataset: EEG Eye State
            Author: Oliver Roesler
            Website: https://archive.ics.uci.edu/dataset/264/eeg+eye+state
            License: Creative Commons Attribution 4.0 International (CC BY 4.0)

            One continuous EEG recording of about 117 seconds from a 14-channel Emotiv
            headset. The eye state (0 = open, 1 = closed) was added by hand from a
            video of the participant.

            Please cite the dataset when you use it:
            Roesler, O. (2013). EEG Eye State [Dataset]. UCI Machine Learning Repository.
            https://doi.org/10.24432/C57G7J
            """,
            EYE_STATE_URL,
            EYE_STATE_SHA256;
            post_fetch_method=unpack,
        ),
    )
    return nothing
end

# Return the column names of an ARFF file and the number of the first line after `@DATA`.
function parse_arff_header(lines)
    column_names = String[]
    for (line_number, raw_line) in pairs(lines)
        line = strip(raw_line)
        if isempty(line) || startswith(line, '%')  # `%` starts an ARFF comment
            continue
        end
        words = split(line)
        keyword = lowercase(first(words))
        if keyword == "@data"
            return column_names, line_number + 1
        elseif keyword == "@attribute" && length(words) >= 3
            push!(column_names, words[2])
        elseif keyword != "@relation"
            throw(
                ArgumentError(
                    "line $line_number: expected `@RELATION <name>`, `@ATTRIBUTE " *
                    "<name> <type>` or `@DATA` in the ARFF header, found \"$line\"",
                ),
            )
        end
    end
    throw(ArgumentError("expected an `@DATA` line in the ARFF file, found none"))
end

# Return the column names of a CSV file and the number of the first line after the header.
function parse_csv_header(lines)
    header_line = findfirst(line -> !isempty(strip(line)), lines)
    if isnothing(header_line)
        throw(
            ArgumentError(
                "expected a header line with the column names, found an empty file"
            ),
        )
    end
    column_names = String.(strip.(split(lines[header_line], ',')))
    return column_names, header_line + 1
end

# Every column but the last is an EEG channel; the last one must be the eye state.
function channel_names(column_names)
    if isempty(column_names) || last(column_names) != LABEL_COLUMN
        found = isempty(column_names) ? "no columns" : "\"$(last(column_names))\""
        throw(
            ArgumentError("expected the last column to be \"$LABEL_COLUMN\", found $found")
        )
    end
    return Symbol.(column_names[begin:(end - 1)])
end

# Parse the comma-separated rows from line `first_row` on into a samples × channels
# matrix and a label vector. Blank lines are skipped.
function parse_rows(lines, first_row, n_columns)
    row_lines = [
        line_number for
        line_number in first_row:lastindex(lines) if !isempty(strip(lines[line_number]))
    ]
    data = Matrix{Float64}(undef, length(row_lines), n_columns - 1)
    labels = Vector{Int8}(undef, length(row_lines))
    for (row, line_number) in pairs(row_lines)
        fields = split(lines[line_number], ',')
        if length(fields) != n_columns
            throw(
                ArgumentError(
                    "line $line_number: expected $n_columns comma-separated values, " *
                    "found $(length(fields))",
                ),
            )
        end
        samples = fields[begin:(end - 1)]
        data[row, :] = [parse_sample(field, line_number) for field in samples]
        labels[row] = parse_label(last(fields), line_number)
    end
    return data, labels
end

function parse_sample(field, line_number)
    value = tryparse(Float64, field)
    if isnothing(value)
        throw(ArgumentError("line $line_number: expected a number, found \"$field\""))
    end
    return value
end

function parse_label(field, line_number)
    label = strip(field)
    if label == "0"
        return EYES_OPEN
    elseif label == "1"
        return EYES_CLOSED
    end
    throw(
        ArgumentError(
            "line $line_number: expected the eye state 0 or 1 in the last column, " *
            "found \"$field\"",
        ),
    )
end
