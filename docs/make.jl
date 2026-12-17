using EEGEye
using Documenter

DocMeta.setdocmeta!(EEGEye, :DocTestSetup, :(using EEGEye); recursive=true)

makedocs(;
    modules=[EEGEye],
    authors="Karahan Yilmazer <yilmazerkarahan@gmail.com> and contributors",
    sitename="EEGEye.jl",
    format=Documenter.HTML(;
        canonical="https://karahanyilmazer.github.io/EEGEye.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=[
        "Home" => "index.md",
        "Getting started" => "getting_started.md",
        "API reference" => "api.md",
        "Acknowledgements" => "acknowledgements.md",
    ],
)

deploydocs(;
    repo="github.com/karahanyilmazer/EEGEye.jl",
    devbranch="main",
)
