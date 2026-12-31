# Acknowledgements

## Dataset

Roesler, O. (2013). *EEG Eye State* [Dataset]. UCI Machine Learning Repository.
<https://doi.org/10.24432/C57G7J>. Licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

The recording is described in: Roesler, O., & Suendermann, D. (2013). A first step
towards eye state prediction using EEG. *Proceedings of the AIHLS 2013*, Istanbul,
Turkey.

## Packages

- [DataDeps.jl](https://github.com/oxinabox/DataDeps.jl) downloads the dataset and
  checks its checksum.
- [DSP.jl](https://github.com/JuliaDSP/DSP.jl) computes the spectrum of each window.
- [RecipesBase.jl](https://github.com/JuliaPlots/Plots.jl/tree/v2/RecipesBase) describes
  how [Plots.jl](https://github.com/JuliaPlots/Plots.jl) draws recordings and spectra.
  Plots.jl itself is only used in this documentation.
- [Documenter.jl](https://github.com/JuliaDocs/Documenter.jl) builds this documentation.
- [Aqua.jl](https://github.com/JuliaTesting/Aqua.jl) checks the package for common
  quality problems in the tests.

The package was generated with
[PkgTemplates.jl](https://github.com/JuliaCI/PkgTemplates.jl) from the template of the
course [Julia Programming for Machine Learning](https://juml-tub.github.io/julia-ml-course/).

## AI-assisted contributions

[Claude Code](https://code.claude.com/docs/en/overview) (Anthropic) was used for the
following parts:

- setting up the package from the course template;
- the first version of the data loading, validation and statistics code
  (`src/types.jl`, `src/io.jl`, `src/validation.jl`, `src/stats.jl`), its tests and this
  documentation (December 2026);
- the plot recipe for recordings (`src/plotting.jl`) and its tests (December 2026);
- the repair of glitches (`src/preprocessing.jl`), the spectra (`src/spectrum.jl`) with
  their plot recipe, and their tests (December 2026).
