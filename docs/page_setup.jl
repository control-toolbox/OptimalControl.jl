# What the pages need to run: the packages, the formats of the figures and a few helpers.
# Included by docs/make.jl, and by the processes that run the pages (docs/saved_results.jl).
# A change here runs every page again.

# Append (not prepend): docs/Manifest.toml must win for shared deps; the repo root is only
# needed to find the local OptimalControl. Prepending it lets the root environment shadow docs/ and
# breaks the precompilation of extensions on weak dependencies installed only in docs/.
push!(LOAD_PATH, joinpath(@__DIR__))
push!(LOAD_PATH, joinpath(@__DIR__, ".."))

# control-toolbox packages
using OptimalControl
using CTBase
using CTDirect
using CTFlows
using CTLie
using CTModels
using CTParser
using CTSolvers

# modelers
using ADNLPModels
using ExaModels

# solvers
using CommonSolve
using MadNLP
using MadNCL
using NLPModelsIpopt
using NLPModelsKnitro
using OrdinaryDiffEq

# GPU: loaded for every page, with or without a GPU. Some outputs, as the options listed by
# `describe`, depend on these packages, and must not depend on which pages ran before.
using CUDA: CUDA
using CUDSS: CUDSS
using MadNLPGPU: MadNLPGPU

# documentation
using DocumenterInterLinks
using Documenter
using DocumenterVitepress
using Markdown
using MarkdownAST: MarkdownAST

# data serialization
using JSON
using JLD2

# plotting
using Plots
using CairoMakie: CairoMakie   # `import`, not `using`: keeps Makie's `plot`/`plot!` out of Main,
# which would collide with Plots' in the `@docs` block on results/plot.md

# DocumenterVitepress picks the highest-priority MIME type a plot object responds to
# (image/png: 4.0 over image/svg+xml: 3.0) — the opposite of Documenter.HTML, which
# prefers SVG. Both Plots.jl and CairoMakie respond to `image/png`, so PNG wins for
# every figure unless it is disabled. Set once here, before any @example block runs,
# so it covers every page present or future — not just the ones plotting today. See
# ct-conventions SITE12.
Base.showable(::MIME"image/png", ::Plots.Plot) = false
CairoMakie.activate!(; type="svg")
Base.showable(::MIME"image/png", ::CairoMakie.Makie.Figure) = false

# Thumbnails of the example gallery (src/components/ExamplesGallery.vue). Each example page
# calls `Main.gallery_thumbnail(fig, id)` in a hidden block, which saves the figure in a
# temporary staging folder (not under `build/`, whose content DocumenterVitepress moves
# into `build/.documenter/` before rendering). The `GalleryThumbnails`
# plugin hands that folder to DocumenterVitepress, which copies it into the VitePress
# `public/` at render time, after it has rebuilt that folder: the figure is served at
# `/gallery/<id>.svg`. A page built in draft mode saves nothing, and its card then shows no
# image.
const GALLERY_STAGING = mktempdir()
function gallery_thumbnail(fig, id::AbstractString)
    dir = mkpath(joinpath(GALLERY_STAGING, "gallery"))
    path = joinpath(dir, id * ".svg")
    fig isa Plots.Plot ? Plots.savefig(fig, path) : CairoMakie.save(path, fig)
    return nothing
end

# The rocket animation of the guided tour: an HTML template with `@@name@@` placeholders,
# filled in with the trajectories of the page. The template is a file of its own, not a
# string in the page: JavaScript does not survive the `# hide` markers of a Literate block.
const GODDARD_TEMPLATE = joinpath(@__DIR__, "src-literate", "goddard-animation.html")
_js(x::AbstractVector) = "[" * join(round.(x; digits=6), ",") * "]"
_js(x::AbstractVector{<:AbstractVector}) = "[" * join((_js(v) for v in x), ",") * "]"
_js(x::Real) = string(round(x; digits=6))
_js(c::Plots.Colorant) = "#" * Plots.Colors.hex(c)
function goddard_animation(; kwargs...)
    return reduce(
        (html, (k, v)) -> replace(html, "@@$k@@" => _js(v)),
        kwargs;
        init=read(GODDARD_TEMPLATE, String),
    )
end

# The slingshot animation of the guided tour, illustrating the shooting method: same
# placeholder mechanism as `goddard_animation`, with the Newton iterates (angle, pull-back).
const SHOOTING_TEMPLATE = joinpath(@__DIR__, "src-literate", "shooting-animation.html")
function shooting_animation(; kwargs...)
    return reduce(
        (html, (k, v)) -> replace(html, "@@$k@@" => _js(v)),
        kwargs;
        init=read(SHOOTING_TEMPLATE, String),
    )
end

# The files that a page reads through these functions: when one changes, the pages that call
# the function are run again (docs/saved_results.jl).
const TEMPLATES = [
    "goddard_animation(" => GODDARD_TEMPLATE, "shooting_animation(" => SHOOTING_TEMPLATE
]
