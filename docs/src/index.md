```@raw html
---
layout: home

hero:
  name: OptimalControl.jl
  text: Optimal control in Julia
  tagline: Model a problem as you write it on paper, solve it by direct and indirect methods, on CPU and GPU.
  image:
    light: /logo.svg
    dark: /logo-dark.svg
    alt: OptimalControl.jl logo
  actions:
    - theme: brand
      text: Get started
      link: /getting-started/installation
    - theme: alt
      text: Examples
      link: /examples/gallery
    - theme: alt
      text: GitHub
      link: https://github.com/control-toolbox/OptimalControl.jl
    - theme: alt
      text: Citing us
      link: /#home-citing

features:
  - title: Close to the mathematics
    details: The <code>@def</code> macro reads like the problem on paper. A functional API builds the same model from plain functions.
    link: /modelling/abstract-syntax
  - title: Direct methods
    details: Discretise, build the NLP with ADNLPModels or ExaModels, and solve it with Ipopt, MadNLP, Knitro and others.
    link: /solve/overview
  - title: Indirect methods
    details: Hamiltonian flows built from the problem, concatenated arc by arc, and shooting started from the direct solution.
    link: /flows/overview
  - title: GPU
    details: The same problem, solved on an NVIDIA GPU with ExaModels and MadNLP.
    link: /solve/gpu
  - title: Geometry
    details: Lifts, Lie and Poisson brackets and the <code>@Lie</code> macro, to compute singular controls.
    link: /geometry/overview
  - title: Quantum control
    details: The submodule quOC computes the controls of a quantum system, for a gate or a transfer of state, on CPU and GPU.
    link: /quantum/getting-started/tutorial
  - title: An ecosystem
    details: Part of control-toolbox, with a modeller and a collection of problems, next to tutorials, benchmarks and applications.
    link: /#home-beyond
---
```

## Installation

```julia
using Pkg
Pkg.add("OptimalControl")
```

A solver, plotting and the ODE integrators of the indirect method are separate packages,
loaded only when you use them: see [Installation](@ref getting-started-installation).

## Basic usage

Let us model, solve and plot a simple optimal control problem.

```@example main
using OptimalControl
using NLPModelsIpopt  # Ipopt solver extension (needed for solve)
using Plots           # plotting extension (needed for plot)

ocp = @def begin
    t ∈ [0, 1], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    x(0) == [-1, 0]
    x(1) == [0, 0]
    ẋ(t) == [v(t), u(t)]
    0.5∫(u(t)^2) → min
end

sol = solve(ocp)
plot(sol)
```

That is the whole program — model, solve, plot. Each step has its own guide:

- For more details about the example, see the [energy minimisation page](@ref examples-double-integrator-energy).
- The `@def` macro defines the problem. See the [abstract syntax guide](@ref modelling-abstract-syntax).
- The `solve` function has many options. See the [solve overview](@ref solve-overview).
- The `plot` function is flexible. See the [plot guide](@ref results-plot).

## Where to go next

The sections below follow the sidebar.

| Section | What's there |
| :--- | :--- |
| [Getting started](@ref getting-started-installation) | Install, solve [your first problem](@ref getting-started-first-problem), take the [guided tour](@ref getting-started-guided-tour) through the direct and indirect methods, then browse the [example gallery](@ref examples-gallery): complete problems worked end to end. |
| [Modelling](@ref modelling-formulation) | The [formulation](@ref modelling-formulation) of a problem and its notation, written with [`@def`](@ref modelling-abstract-syntax) or the [functional API](@ref modelling-functional-api); [control-free problems](@ref modelling-without-control) (parameter estimation); [reading a problem back](@ref modelling-inspect) and [its Hamiltonians](@ref modelling-hamiltonians); the [discretised problem and its NLP](@ref modelling-discretisation); prompts to [model with an AI assistant](@ref modelling-with-ai). |
| [Solve (direct)](@ref solve-overview) | Discretise and solve: [choosing a method](@ref solve-choosing-a-method) (discretizer, modeler, solver, CPU or GPU), [options](@ref solve-options), [explicit mode](@ref solve-explicit-mode), [initial guess](@ref solve-initial-guess), [GPU](@ref solve-gpu). |
| [Results](@ref results-solution) | Read a [`Solution`](@ref results-solution) — trajectories, costate, duals, status — plot it with [Plots](@ref results-plot) or [Makie](@ref results-plot-makie), [save and reload it](@ref results-save-load). |
| [Flows (indirect)](@ref flows-overview) | Hamiltonian flows [from a problem](@ref flows-from-ocp) or [from Hamiltonians](@ref flows-from-hamiltonians), [shooting](@ref flows-shooting), [multi-phase flows](@ref flows-multi-phase) and [constrained arcs](@ref flows-constrained-arcs), plain [simulation](@ref flows-simulation) of a controlled system, and the [accessors](@ref flows-accessors) of a flow. |
| [Geometry](@ref geometry-overview) | The [lift](@ref geometry-lift), [Lie derivatives and brackets](@ref geometry-ad), [Poisson brackets](@ref geometry-poisson) and the [`@Lie` macro](@ref geometry-lie-macro), used to compute singular controls; their [AD backend](@ref geometry-ad-backend). |
| [Quantum control](@ref quoc-tutorial) | The submodule quOC, loaded with `using OptimalControl.quOC`: a [first gate](@ref quoc-tutorial), an [example gallery](@ref quoc-examples-gallery), how to [define a problem](@ref quoc-problem) (sites, operators, Hamiltonian, constraints), [solve](@ref quoc-solve-overview) it on CPU or [GPU](@ref quoc-solve-gpu), and [what to do when a solve fails](@ref quoc-solve-failures). |
| [Reference](@ref api-levels) | The [API reference](@ref api-levels), from its three levels of access to each re-exported symbol by theme; the [errors](@ref errors) OptimalControl raises; [migrating from v2.0](@ref migration); [about](@ref about) the package — motivation, contributing, testing, and the environment of this site. |

## [Beyond this site](@id home-beyond)

| Site | What's there |
| :--- | :--- |
| [Tutorials](https://control-toolbox.org/Tutorials.jl/stable/) | Longer worked problems and techniques: continuation, initial guesses, MPC, NLP manipulation, … |
| [OptimalControlModels.jl](https://control-toolbox.org/OptimalControlModels.jl/stable/) | A modeller for optimal control problems, quantum control included, for any solver or tool. |
| [OptimalControlProblems.jl](https://control-toolbox.org/OptimalControlProblems.jl/stable/) | A collection of optimal control problems, written with OptimalControl, JuMP or ModelingToolkit. |
| [CTBenchmarks.jl](https://control-toolbox.org/CTBenchmarks.jl/stable/) | Benchmarks of solvers and modelling approaches on those problems: timings, memory, solver statistics. |
| [Applications](https://control-toolbox.org/applications/) | Applications built on the ecosystem, from bacterial growth and MRI to orbit transfer. |
| [control-toolbox](https://control-toolbox.org) | The ecosystem: every package, and the discussions. |

## [Citing us](@id home-citing)

If you use OptimalControl.jl in your work, please cite us:

> Caillau, J.-B., Cots, O., Gergaud, J., Martinon, P., & Sed, S. *OptimalControl.jl: a Julia package to model and solve optimal control problems with ODEs*. Journal of Open Source Software, 11(126), 10630, [doi.org/10.21105/joss.10630](https://doi.org/10.21105/joss.10630)

or in bibtex format:

```bibtex
@article{Caillau2026, 
  doi = {10.21105/joss.10630}, 
  url = {https://doi.org/10.21105/joss.10630}, 
  year = {2026}, 
  publisher = {The Open Journal}, 
  volume = {11}, 
  number = {126}, 
  pages = {10630}, 
  author = {Caillau, Jean-Baptiste and Cots, Olivier and Gergaud, Joseph and Martinon, Pierre and Sed, Sophia}, 
  title = {OptimalControl.jl: a Julia package to model and solve optimal control problems with ODEs}, 
  journal = {Journal of Open Source Software} 
}
```
