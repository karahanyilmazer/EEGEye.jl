using EEGEye
using Test

# Write `text` to a new file called `name` in a temporary folder and return its path.
function write_temp_file(name, text)
    path = joinpath(mktempdir(), name)
    write(path, text)
    return path
end

@testset "read_eye_state" begin
    arff_path = joinpath(@__DIR__, "data", "eye_state_tiny.arff")
    csv_path = joinpath(@__DIR__, "data", "eye_state_tiny.csv")
    arff_text = read(arff_path, String)
    csv_text = read(csv_path, String)

    # The fixtures hold 4000 + 100 * channel + sample in 8 rows, plus 0.5 in the first
    # channel and 0.25 in the last one. In the ARFF file `@DATA` is line 19, so the rows
    # are lines 20 to 27. In the CSV file the rows are lines 2 to 9.
    expected_data = [4000.0 + 100 * channel + sample for sample in 1:8, channel in 1:14]
    expected_data[:, 1] .+= 0.5
    expected_data[:, 14] .+= 0.25
    expected_labels = [0, 0, 0, 1, 1, 0, 1, 1]

    @testset "ARFF file" begin
        rec = @inferred read_eye_state(arff_path)
        @test rec isa EEGRecording{Float64,Matrix{Float64}}
        @test size(rec.data) == (8, 14)
        @test rec.data[1, 1] == 4101.5
        @test rec.data[3, 2] == 4203.0
        @test rec.data[8, 14] == 5408.25
        @test rec.data == expected_data
        @test rec.channels == collect(EMOTIV_CHANNELS)
        @test rec.labels == expected_labels
        @test rec.fs === EMOTIV_SAMPLE_RATE
    end

    @testset "CSV file" begin
        rec = @inferred read_eye_state(csv_path)
        @test rec.data == expected_data
        @test rec.channels == collect(EMOTIV_CHANNELS)
        @test rec.labels == expected_labels
        @test rec.fs === EMOTIV_SAMPLE_RATE
    end

    @testset "sampling rate keyword" begin
        @test read_eye_state(arff_path; fs=14980 / 117).fs == 14980 / 117
        @test read_eye_state(csv_path; fs=256).fs === 256.0
        message = "expected a positive, finite sampling rate in Hz, found 0.0"
        @test_throws ArgumentError(message) read_eye_state(arff_path; fs=0)
    end

    @testset "variations of the file that are read the same way" begin
        # The original file from UCI has Windows line endings.
        crlf_path = write_temp_file("crlf.arff", replace(arff_text, "\n" => "\r\n"))
        @test read_eye_state(crlf_path).data == expected_data
        @test read_eye_state(crlf_path).labels == expected_labels

        comment_path = write_temp_file("comment.arff", "% EEG Eye State\n" * arff_text)
        @test read_eye_state(comment_path).data == expected_data

        lowercase_keywords = replace(
            arff_text,
            "@RELATION" => "@relation",
            "@ATTRIBUTE" => "@attribute",
            "@DATA" => "@data",
        )
        lowercase_path = write_temp_file("lower.arff", lowercase_keywords)
        @test read_eye_state(lowercase_path).data == expected_data

        uppercase_extension = write_temp_file("UPPER.ARFF", arff_text)
        @test read_eye_state(uppercase_extension).data == expected_data

        blank_lines = write_temp_file("blank.csv", "\n" * csv_text * "\n\n")
        @test read_eye_state(blank_lines).data == expected_data
    end

    @testset "missing file and unknown extension" begin
        missing_path = joinpath(mktempdir(), "missing.arff")
        message = "expected a file at \"$missing_path\", found none"
        @test_throws ArgumentError(message) read_eye_state(missing_path)

        text_path = write_temp_file("eye_state.txt", arff_text)
        message = "expected a file with the extension .arff or .csv, found \"$text_path\""
        @test_throws ArgumentError(message) read_eye_state(text_path)
    end

    @testset "malformed ARFF header" begin
        header_only = write_temp_file("header.arff", first(split(arff_text, "@DATA")))
        message = "expected an `@DATA` line in the ARFF file, found none"
        @test_throws ArgumentError(message) read_eye_state(header_only)

        unknown_keyword = write_temp_file("keyword.arff", "@FOO bar\n" * arff_text)
        message =
            "line 1: expected `@RELATION <name>`, `@ATTRIBUTE <name> <type>` or " *
            "`@DATA` in the ARFF header, found \"@FOO bar\""
        @test_throws ArgumentError(message) read_eye_state(unknown_keyword)

        # `@ATTRIBUTE O1 NUMERIC` is line 9 of the fixture.
        no_type = replace(arff_text, "@ATTRIBUTE O1 NUMERIC" => "@ATTRIBUTE O1")
        no_type_path = write_temp_file("type.arff", no_type)
        message =
            "line 9: expected `@RELATION <name>`, `@ATTRIBUTE <name> <type>` or " *
            "`@DATA` in the ARFF header, found \"@ATTRIBUTE O1\""
        @test_throws ArgumentError(message) read_eye_state(no_type_path)
    end

    @testset "malformed CSV header" begin
        empty_path = write_temp_file("empty.csv", "")
        message = "expected a header line with the column names, found an empty file"
        @test_throws ArgumentError(message) read_eye_state(empty_path)

        # Without the header line, the first row is taken for the column names.
        no_header = last(split(csv_text, "eyeDetection\n"))
        no_header_path = write_temp_file("rows.csv", no_header)
        message = "expected the last column to be \"eyeDetection\", found \"0\""
        @test_throws ArgumentError(message) read_eye_state(no_header_path)
    end

    @testset "label column" begin
        renamed = replace(arff_text, "@ATTRIBUTE eyeDetection" => "@ATTRIBUTE label")
        renamed_path = write_temp_file("label.arff", renamed)
        message = "expected the last column to be \"eyeDetection\", found \"label\""
        @test_throws ArgumentError(message) read_eye_state(renamed_path)

        no_columns_path = write_temp_file("columns.arff", "@RELATION EEG_DATA\n@DATA\n")
        message = "expected the last column to be \"eyeDetection\", found no columns"
        @test_throws ArgumentError(message) read_eye_state(no_columns_path)

        bad_label = replace(arff_text, "5408.25,1" => "5408.25,2")
        bad_label_path = write_temp_file("value.arff", bad_label)
        message = "line 27: expected the eye state 0 or 1 in the last column, found \"2\""
        @test_throws ArgumentError(message) read_eye_state(bad_label_path)
    end

    @testset "malformed rows" begin
        too_short = replace(arff_text, "4102.5,4202," => "4102.5,")
        too_short_path = write_temp_file("short.arff", too_short)
        message = "line 21: expected 15 comma-separated values, found 14"
        @test_throws ArgumentError(message) read_eye_state(too_short_path)

        not_a_number = replace(csv_text, "4203" => "abc")
        not_a_number_path = write_temp_file("text.csv", not_a_number)
        message = "line 4: expected a number, found \"abc\""
        @test_throws ArgumentError(message) read_eye_state(not_a_number_path)

        # `?` marks a missing value in ARFF files.
        missing_value = replace(arff_text, "4304" => "?")
        missing_value_path = write_temp_file("missing.arff", missing_value)
        message = "line 23: expected a number, found \"?\""
        @test_throws ArgumentError(message) read_eye_state(missing_value_path)
    end

    @testset "files that parse but fail validation" begin
        no_rows = first(split(arff_text, "@DATA")) * "@DATA\n"
        no_rows_path = write_temp_file("norows.arff", no_rows)
        message = "expected at least one sample, found an empty recording"
        @test_throws ArgumentError(message) read_eye_state(no_rows_path)

        wrong_channel = replace(arff_text, "@ATTRIBUTE O1" => "@ATTRIBUTE Oz")
        wrong_channel_path = write_temp_file("channel.arff", wrong_channel)
        @test_throws ArgumentError read_eye_state(wrong_channel_path)
        @test_throws "found 14 channels: AF3, F7, F3, FC5, T7, P7, Oz, O2" read_eye_state(
            wrong_channel_path
        )

        not_finite = replace(csv_text, "4203" => "NaN")
        not_finite_path = write_temp_file("nan.csv", not_finite)
        message =
            "expected only finite values, found 1 non-finite value(s), the first being " *
            "NaN at sample 3 of channel F7"
        @test_throws ArgumentError(message) read_eye_state(not_finite_path)
    end
end
