# OptimalControl.jl

<img src="docs/src/assets/logo.svg" alt="Logo of OptimalControl.jl" width="120" align="right">

<!-- 
For instructions on how to customize this README.template.md and use the centralized workflow,
please see the user guide: https://github.com/orgs/control-toolbox/discussions/67
-->

The OptimalControl.jl package is part of the [control-toolbox ecosystem](https://github.com/control-toolbox).

<!-- INCLUDE_BADGES: Documentation, CI, Coverage, PackageEvaluation, Release, Citation, License, CodeStyle, Downloads -->

<!-- INCLUDE_ABOUT -->

<!-- INCLUDE_INSTALL -->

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

<!-- INCLUDE_CONTRIBUTING -->
