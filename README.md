# OptimalControl.jl

<img src="docs/src/assets/logo.svg" alt="Logo of OptimalControl.jl" width="120" align="right">

<!-- 
For instructions on how to customize this README.template.md and use the centralized workflow,
please see the user guide: https://github.com/orgs/control-toolbox/discussions/67
-->

The OptimalControl.jl package is part of the [control-toolbox ecosystem](https://github.com/control-toolbox).

| **Category** | **Badge** |
|:----------------------|:----------|
| **Documentation** | [![Stable Docs](https://img.shields.io/badge/docs-stable-blue.svg)](https://control-toolbox.org/OptimalControl.jl/stable/) [![Dev Docs](https://img.shields.io/badge/docs-dev-8A2BE2.svg)](https://control-toolbox.org/OptimalControl.jl/dev/) [![Ask DeepWiki](https://img.shields.io/badge/Ask-DeepWiki-blue.svg)](https://deepwiki.com/control-toolbox/OptimalControl.jl) |
| **CI / Build** | [![Build Status](https://github.com/control-toolbox/OptimalControl.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/control-toolbox/OptimalControl.jl/actions/workflows/CI.yml?query=branch%3Amain) |
| **Test Coverage** | [![Coverage](https://codecov.io/gh/control-toolbox/OptimalControl.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/control-toolbox/OptimalControl.jl) |
| **Package Evaluation** | [![PkgEval](https://img.shields.io/badge/Julia-package-purple)](https://juliahub.com/ui/Packages/General/OptimalControl) [![Dependencies](https://juliahub.com/docs/General/OptimalControl/stable/deps.svg)](https://juliahub.com/ui/Packages/General/OptimalControl?t=2) |
| **Release / Version** | [![Release](https://img.shields.io/github/v/release/control-toolbox/OptimalControl.jl.svg)](https://github.com/control-toolbox/OptimalControl.jl/releases) |
| **Citation** | [![DOI](https://joss.theoj.org/papers/10.21105/joss.10630/status.svg)](https://doi.org/10.21105/joss.10630) |
| **License** | [![License](https://img.shields.io/badge/License-MIT-yellow.svg)](https://github.com/control-toolbox/OptimalControl.jl/blob/main/LICENSE) |
| **Code Style / Quality** | [![Code Style: Blue](https://img.shields.io/badge/code%20style-blue-4495d1.svg)](https://github.com/JuliaDiff/BlueStyle) [![Aqua.jl](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl) |
| **Downloads** | [![Monthly](https://img.shields.io/badge/dynamic/json?url=http%3A%2F%2Fjuliapkgstats.com%2Fapi%2Fv1%2Fmonthly_downloads/OptimalControl&query=total_requests&suffix=%2Fmonth&label=Monthly%20Downloads)](https://juliapkgstats.com/pkg/OptimalControl) [![Total](https://img.shields.io/badge/dynamic/json?url=http%3A%2F%2Fjuliapkgstats.com%2Fapi%2Fv1%2Ftotal_downloads/OptimalControl&query=total_requests&label=Total%20Downloads)](https://juliapkgstats.com/pkg/OptimalControl) |

## About control-toolbox

The **control-toolbox** ecosystem brings together [Julia](https://julialang.org) packages for mathematical control and its applications.

Three packages cover optimal control together: a modeller, a solver and a collection of problems. They complement each other, and each of them can also be used on its own.

<div align="center">
<table>
  <tr>
    <td align="center" valign="top" width="33%">
      <a href="https://github.com/control-toolbox/OptimalControlModels.jl"><img src="https://raw.githubusercontent.com/control-toolbox/control-toolbox.github.io/main/docs/public/assets/img/packages/OptimalControlModels.svg" alt="OptimalControlModels.jl logo" width="120"></a><br>
      <b><a href="https://github.com/control-toolbox/OptimalControlModels.jl">OptimalControlModels.jl</a></b><br>
      <em>Modeller</em><br><br>
      <a href="https://control-toolbox.org/OptimalControlModels.jl/stable/"><img src="https://img.shields.io/badge/docs-stable-blue.svg" alt="Documentation of OptimalControlModels.jl"></a>
    </td>
    <td align="center" valign="top" width="33%">
      <a href="https://github.com/control-toolbox/OptimalControl.jl"><img src="https://raw.githubusercontent.com/control-toolbox/control-toolbox.github.io/main/docs/public/assets/img/packages/OptimalControl.svg" alt="OptimalControl.jl logo" width="120"></a><br>
      <b><a href="https://github.com/control-toolbox/OptimalControl.jl">OptimalControl.jl</a></b><br>
      <em>Solver</em><br><br>
      <a href="https://control-toolbox.org/OptimalControl.jl/stable/"><img src="https://img.shields.io/badge/docs-stable-blue.svg" alt="Documentation of OptimalControl.jl"></a>
    </td>
    <td align="center" valign="top" width="33%">
      <a href="https://github.com/control-toolbox/OptimalControlProblems.jl"><img src="https://raw.githubusercontent.com/control-toolbox/control-toolbox.github.io/main/docs/public/assets/img/packages/OptimalControlProblems.svg" alt="OptimalControlProblems.jl logo" width="120"></a><br>
      <b><a href="https://github.com/control-toolbox/OptimalControlProblems.jl">OptimalControlProblems.jl</a></b><br>
      <em>Collection of problems</em><br><br>
      <a href="https://control-toolbox.org/OptimalControlProblems.jl/stable/"><img src="https://img.shields.io/badge/docs-stable-blue.svg" alt="Documentation of OptimalControlProblems.jl"></a>
    </td>
  </tr>
</table>
</div>

- [OptimalControlModels.jl](https://github.com/control-toolbox/OptimalControlModels.jl) is a **modeller**: it describes optimal control problems, quantum control included, with a functional API or an abstract syntax close to the mathematics, for any solver or tool.
- [OptimalControl.jl](https://github.com/control-toolbox/OptimalControl.jl) is a **solver**: it solves optimal control problems defined by ordinary differential equations, by direct and indirect methods, on CPU and GPU.
- [OptimalControlProblems.jl](https://github.com/control-toolbox/OptimalControlProblems.jl) is a **collection of optimal control problems**, for testing and benchmarking. Each problem is available in one or more modelings (**OptimalControl**, **OptimalControlModels**, **JuMP**, **ModelingToolkit**), ready to be solved with the solver of your choice.

## Installation

To install OptimalControl please 
<a href="https://docs.julialang.org/en/v1/manual/getting-started/">open Julia's interactive session (known as REPL)</a> 
and press <kbd>]</kbd> key in the REPL to use the package mode, then add the package:

```julia
julia> ]
pkg> add OptimalControl
```

> [!TIP]
> If you are new to Julia, please follow these [guidelines](https://github.com/orgs/control-toolbox/discussions/64).

>[!NOTE]
>The package requires Julia version 1.10 or later.

## Motivation

The guiding philosophy of OptimalControl.jl is to offer, to our knowledge, the only Julia package that unifies both direct and indirect methods for optimal control within a single, coherent framework. This fills a gap in a landscape where existing tools are fragmented across programming languages and paradigms, and are usually restricted to a single family of methods. The package provides a domain-specific language that closely matches mathematical notation, together with multiple discretization schemes and shooting methods, and planned support for homotopy continuation methods. Its modeler–solver separation makes it agnostic to the underlying NLP modeling backend and optimization solver, and enables seamless execution on both CPU and GPU with minimal user intervention. Combined with an ecosystem of domain-specific applications, tutorials, and benchmarking tools, this design targets researchers and engineers working in optimal control, control theorists developing new algorithms, and students learning the field through interactive tutorials.

## Basic usage

Let us model and solve a simple optimal control problem, then plot the solution:

```julia
using OptimalControl
using NLPModelsIpopt
using Plots

ocp = @def begin
    t ∈ [0, 1], time
    x ∈ R², state
    u ∈ R, control
    x(0) == [-1, 0]
    x(1) == [0, 0]
    ẋ(t) == [x₂(t), u(t)]
    0.5∫( u(t)^2 ) → min
end

sol = solve(ocp)

plot(sol)
```

For more details about this problem, please check the basic example presented in the [documentation](https://control-toolbox.org/OptimalControl.jl).

## Testing

OptimalControl.jl is built on several packages, each in its own repository, with a layered testing strategy: each of them has its own suite combining unit tests, integration tests, and code-quality checks, while OptimalControl.jl adds strong end-to-end tests solving complete problems by both direct and indirect methods. Continuous integration runs on Linux, macOS, and Windows, on both CPU and GPU, through reusable workflows centralized in [CTActions](https://github.com/control-toolbox/CTActions), with code coverage tracked on Codecov and downstream packages guarded against regressions through breakage tests. Part of the test code is written with AI assistance, always under human review.

## Logo

The logo is [the solution of an optimal control problem](https://control-toolbox.org/OptimalControl.jl/stable/examples/logo). Its colours and the arrangement of its three dots come from the [Julia logo](https://github.com/JuliaLang/julia-logo-graphics), © 2012-2022 Stefan Karpinski, licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/); the dots are drawn smaller, and the transfers, the orbit and the central body are added. The logo is © Jean-Baptiste Caillau, Olivier Cots, Joseph Gergaud and Pierre Martinon, and is distributed [under the same licence](https://github.com/control-toolbox/OptimalControl.jl/blob/main/docs/src/assets/LICENSE-LOGO.txt), which excludes commercial use; the rest of the package is under the MIT licence.

## Citing us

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

## Contributing

[issue-url]: https://github.com/control-toolbox/OptimalControl.jl/issues
[first-good-issue-url]: https://github.com/control-toolbox/OptimalControl.jl/contribute

If you think you found a bug or if you have a feature request / suggestion, feel free to open an [issue][issue-url].  
Before opening a pull request, please start an issue or a discussion on the topic. 

Contributions are welcome, check out [how to contribute to a Github project](https://docs.github.com/en/get-started/exploring-projects-on-github/contributing-to-a-project). If it is your first contribution, you can also check [this first contribution tutorial](https://github.com/firstcontributions/first-contributions). You can find first good issues (if any 🙂) [here][first-good-issue-url]. You may find other packages to contribute to at the [control-toolbox organization](https://github.com/control-toolbox).

If you want to ask a question, feel free to start a discussion [here](https://github.com/orgs/control-toolbox/discussions). This forum is for general discussion about this repository and the [control-toolbox organization](https://github.com/control-toolbox).

>[!NOTE]
> If you want to add an application or a package to the control-toolbox ecosystem, please follow this [set up tutorial](https://github.com/orgs/control-toolbox/discussions/65).

---

## Developer Resources

The [ct-conventions](https://github.com/control-toolbox/ct-conventions) repository (coding rules, method, plan template) is pinned to a SemVer release tag in `AGENTS.md` ("Pinned version"). Read it from a local clone in `.ct-conventions/`, which git ignores; `AGENTS.md` gives the clone command.

It is not a git submodule: `Pkg.add` on Julia 1.10 fails on a package whose tree contains one (`cannot get submodules without a working tree`). To bump it, change the tag in `AGENTS.md` (the "Pinned version" line and the clone command), then re-clone.
