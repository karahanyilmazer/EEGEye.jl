# EEGEye.jl

[![Stable](https://img.shields.io/badge/docs-stable-blue.svg)](https://karahanyilmazer.github.io/EEGEye.jl/stable/)
[![Dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://karahanyilmazer.github.io/EEGEye.jl/dev/)
[![Build Status](https://github.com/karahanyilmazer/EEGEye.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/karahanyilmazer/EEGEye.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/karahanyilmazer/EEGEye.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/karahanyilmazer/EEGEye.jl)

EEGEye.jl is a Julia package for classifying the eye state, open or closed, from EEG
recordings.

It works with the [EEG Eye State](https://archive.ics.uci.edu/dataset/264/eeg+eye+state)
dataset: one continuous recording of about 117 seconds from a 14-channel Emotiv headset,
in which every sample is labelled `0` (eyes open) or `1` (eyes closed). The package is a
group project of the course
[Julia Programming for Machine Learning](https://juml-tub.github.io/julia-ml-course/) at
TU Berlin (winter semester 2026/27).

**Status:** the package currently downloads, reads and validates the dataset, computes
basic statistics, repairs glitches, compares the spectra with open and closed eyes, and
plots the recording and the spectra. Filters, feature extraction, classification and
evaluation are planned for the next versions.

## Installation

EEGEye.jl needs Julia 1.11 or newer. It is not in Julia's package registry, so install it
from this repository:

```julia
using Pkg
Pkg.add(url="https://github.com/karahanyilmazer/EEGEye.jl")
```

## Example

```julia
using EEGEye
rec = load_eye_state()  # downloads the dataset from UCI on first use
dataset_summary(rec)    # 8257 samples with open and 6723 with closed eyes
```

The [Getting started](https://karahanyilmazer.github.io/EEGEye.jl/dev/getting_started/)
page of the documentation explains each step.

## Dataset

Roesler, O. (2013). *EEG Eye State* [Dataset]. UCI Machine Learning Repository.
<https://doi.org/10.24432/C57G7J>. Licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

The dataset is not part of this repository. `load_eye_state` downloads it from UCI and
checks it against a stored checksum.

## Why EegFun.jl is not a dependency

The project brief suggests [EegFun.jl](https://github.com/igmmgi/EegFun.jl) for EEG
analysis. Every registered version of EegFun.jl needs Julia 1.12 or newer (1.13 from
version 0.8), while this package follows the course template and supports Julia 1.11, so
the two cannot be installed together. EEGEye.jl therefore does not depend on EegFun.jl
and builds its processing steps on packages that support Julia 1.11.

## Acknowledgements

The [Acknowledgements](https://karahanyilmazer.github.io/EEGEye.jl/dev/acknowledgements/)
page of the documentation lists the dataset, the packages and the AI-assisted
contributions (source: [docs/src/acknowledgements.md](docs/src/acknowledgements.md)).

## License

EEGEye.jl is released under the [MIT License](LICENSE).
