```@meta
CurrentModule = EEGEye
```

# Getting started

This page installs EEGEye.jl, loads the EEG Eye State dataset, shows what a recording
contains, computes its basic statistics, plots it, repairs its glitches and compares the
spectra with open and closed eyes.

## Installation

EEGEye.jl needs Julia 1.11 or newer. It is not in Julia's package registry, so install it
from its repository:

```julia
using Pkg
Pkg.add(url="https://github.com/karahanyilmazer/EEGEye.jl")
```

## Loading the dataset

[`load_eye_state`](@ref) returns the recording as an [`EEGRecording`](@ref):

```@example getting_started
using EEGEye

rec = load_eye_state()
```

The recording has 14,980 samples, of which 8,257 were recorded with the eyes open and
6,723 with the eyes closed.

The first call downloads the file (1.7 MB) from the
[UCI Machine Learning Repository](https://archive.ics.uci.edu/dataset/264/eeg+eye+state).
[DataDeps.jl](https://github.com/oxinabox/DataDeps.jl) shows the dataset's licence and
asks before it downloads, checks the file against a stored checksum and keeps it, so
later calls do not need a network connection.

The question has to be answered in a terminal. In a Pluto notebook, or in a script that
runs unattended, the first call therefore fails with an error about invalid input. To
accept the download without being asked, set an environment variable before the first
call:

```julia
ENV["DATADEPS_ALWAYS_ACCEPT"] = "true"
```

If you already have the file, read it with [`read_eye_state`](@ref) instead. It reads the
original `.arff` file from UCI, and a `.csv` file whose first line holds the column
names:

```julia
rec = read_eye_state("path/to/EEG Eye State.arff")
```

## What a recording contains

The signals are a matrix with one row per sample and one column per channel:

```@example getting_started
size(rec.data)
```

The columns follow the order of the channel names:

```@example getting_started
rec.channels
```

To get the signal of one channel, look up its column. These are the first five samples
of the occipital channel O1, in the headset's raw units (µV):

```@example getting_started
o1 = rec.data[:, findfirst(==(:O1), rec.channels)]
o1[1:5]
```

The values lie around 4,000 µV: the raw signals carry a large constant offset, which
later processing steps have to remove.

Each sample has a label, [`EYES_OPEN`](@ref) (`0`) or [`EYES_CLOSED`](@ref) (`1`):

```@example getting_started
rec.labels[186:191]
```

The file has no time stamps. The sampling rate is the headset's nominal 128 Hz
([`EMOTIV_SAMPLE_RATE`](@ref)), which gives the duration of the recording in seconds:

```@example getting_started
length(rec.labels) / rec.fs
```

Both loading functions take the sampling rate as the keyword argument `fs` if you want
to use another value.

## Basic statistics

[`dataset_summary`](@ref) counts the samples with open and closed eyes and describes each
channel:

```@example getting_started
summary = dataset_summary(rec)
```

In several channels the standard deviation (`std`) is far larger than the median absolute
deviation (`mad`), and the maximum is far above the median. The recording contains a few
extreme samples, which have to be [repaired](@ref "Repairing glitches") before any further
analysis.

The numbers are also available as fields, for example the counts and the statistics of
the first channel:

```@example getting_started
summary.n_open, summary.n_closed
```

```@example getting_started
summary.channels[1]
```

[`label_segments`](@ref) lists the stretches of the recording in which the eye state stays
the same:

```@example getting_started
segments = label_segments(rec)
```

## Plotting

EEGEye.jl tells [Plots.jl](https://docs.juliaplots.org/stable/) how to draw a recording,
but does not install it. Add Plots.jl to your environment once:

```julia
using Pkg
Pkg.add("Plots")
```

Then pass the recording to `plot`:

```@setup getting_started
ENV["GKSwstype"] = "100"  # draw without opening a window
```

```@example getting_started
using Plots
plot(rec)
savefig("recording.png"); nothing # hide
```

![The 14 channels below each other, with the periods of closed eyes shaded](recording.png)

Each line is one channel, shifted so that its median lies at the channel's name. The
shaded periods are those with closed eyes. The few extreme samples run out of the frame
as vertical lines, because the limits of the axis do not depend on them. The data itself
is not changed.

`spacing` sets the distance between two channels in µV, and the usual keyword arguments of
Plots.jl work too. This shows 30 seconds, with the channels further apart so that large
deflections do not reach into the next channel:

```@example getting_started
plot(rec; spacing=250, xlims=(20, 50), title="Seconds 20 to 50")
savefig("recording_detail.png"); nothing # hide
```

![The same plot for seconds 20 to 50](recording_detail.png)

`plot` draws a fixed image. For a plot that you can zoom into and move around, switch
Plots.jl to its Plotly backend first. The plot then opens in your web browser, or appears
in a Pluto notebook:

```julia
plotly()
plot(rec)
```

Plots.jl may warn that PlotlyBase is missing; the plot works without it. `gr()` switches
back to the fixed images.

## Repairing glitches

[`find_glitches`](@ref) lists the samples at which at least one channel is more than 20
median absolute deviations (MADs) away from its median:

```@example getting_started
find_glitches(rec)
```

These four samples look like transmission errors: each glitch lasts a single sample and hits
nearly all channels. The threshold is the keyword argument `threshold`. In this
recording the default lies just above the most extreme of the other samples, which is 18
MADs away from the median, so lower values soon mark ordinary samples as well.

[`repair_glitches`](@ref) returns a new recording in which the glitches are replaced by
linear interpolation, in all channels:

```@example getting_started
repaired = repair_glitches(rec)
rec.data[898:900, 1], repaired.data[898:900, 1]
```

To see what the repair changed, pass both versions to `plot`. It draws the second one as
before, and the first one in red wherever the two differ:

```@example getting_started
plot(rec, repaired)
savefig("repair.png"); nothing # hide
```

![The repaired recording, with the four glitches of the original in red](repair.png)

Zoomed in on the first glitch, a large `spacing` keeps the glitches of the channels apart.
The EEG itself is then nearly flat. In P7 and AF4 the glitch is so large that it still
leaves the frame:

```@example getting_started
plot(rec, repaired; spacing=4000, xlims=(6.9, 7.1), linewidth=1.5, title="Sample 899")
savefig("repair_detail.png"); nothing # hide
```

![The first glitch in each channel, and the interpolated signal](repair_detail.png)

## Comparing the spectra

[`eye_state_spectra`](@ref) estimates how the power of each channel is distributed over the
frequencies, separately for open and closed eyes. It averages the spectra of overlapping
windows (Welch's method), and no window contains a change of the eye state:

```@example getting_started
spectra = eye_state_spectra(repaired)
```

Only segments of at least one window (2 seconds by default) are used. The keyword argument
`window_length` changes that. `plot` draws one panel per channel:

```@example getting_started
plot(spectra)
savefig("spectra.png"); nothing # hide
```

![The power spectra of the 14 channels with open and closed eyes](spectra.png)

Closing the eyes usually makes the alpha rhythm (about 8 to 12 Hz) stronger, most of all at
the back of the head. This recording does not show that. Some channels, such as O2, P8 and
T8, have an alpha peak, but it is about as high with open as with closed eyes. This is the power between
8 and 12 Hz at the occipital channels O1 and O2, in µV²:

```@example getting_started
alpha = 8 .<= spectra.freqs .<= 12
occipital = findall(in((:O1, :O2)), spectra.channels)
freq_step = spectra.freqs[2]
alpha_open = sum(spectra.open[alpha, occipital]; dims=1) .* freq_step
alpha_closed = sum(spectra.closed[alpha, occipital]; dims=1) .* freq_step
(open=round.(alpha_open; digits=1), closed=round.(alpha_closed; digits=1))
```

The recording is short and comes from one person, so this says little about other
recordings. It does mean that alpha power alone is unlikely to tell the two eye states
apart here.

Without the repair, the glitches hide the spectra: a single extreme sample has the same
power at every frequency.

## Validation

Both loading functions check the recording with [`validate_recording`](@ref) before they
return it: the 14 channels must be present in the expected order, every label must be
`0` or `1`, and every value must be finite. A recording that fails a check raises an
error that states what was expected and what was found. Here every label is replaced
with `2`:

```@repl getting_started
bad_labels = fill(2, length(rec.labels));
validate_recording(EEGRecording(rec.data, rec.channels, rec.fs, bad_labels))
```
