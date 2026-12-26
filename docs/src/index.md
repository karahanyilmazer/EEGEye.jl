```@meta
CurrentModule = EEGEye
```

# EEGEye.jl

[EEGEye.jl](https://github.com/karahanyilmazer/EEGEye.jl) is a Julia package for
classifying the eye state, open or closed, from EEG recordings. It is a group project of
the course *Julia Programming for Machine Learning* at TU Berlin (winter semester
2026/27).

The package works with the
[EEG Eye State](https://archive.ics.uci.edu/dataset/264/eeg+eye+state) dataset: one
continuous recording of about 117 seconds from a 14-channel Emotiv headset, in which
every sample is labelled `0` (eyes open) or `1` (eyes closed).

## Status

The package currently downloads, reads and validates the dataset, computes basic
statistics, repairs glitches, compares the spectra with open and closed eyes, and plots the
recording and the spectra. Filters, feature extraction, classification and evaluation are
planned for the next versions.

## Where to go next

- [Getting started](@ref) installs the package, then loads, describes, plots and
  repairs the dataset and compares its spectra.
- The [API reference](@ref) lists every exported name with its documentation.
- [Acknowledgements](@ref) credits the dataset, the packages and the tools used.

## Dataset

Roesler, O. (2013). *EEG Eye State* [Dataset]. UCI Machine Learning Repository.
<https://doi.org/10.24432/C57G7J>. Licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
