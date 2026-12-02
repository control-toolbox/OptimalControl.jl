# [AD backend](@id geometry-ad-backend)

`ad`, `Poisson`, `∂ₜ` and `@Lie` compute their derivatives by automatic differentiation (AD);
`Lift` computes none. This page shows which AD backend they use, and how to change it.

```@example main
using OptimalControl
```

## The default

```@repl main
dg_ad_backend()
```

The default backend calls [DifferentiationInterface](https://github.com/JuliaDiff/DifferentiationInterface.jl)
with ForwardDiff, on the CPU. OptimalControl depends on both packages, so nothing else needs
to be installed. `describe` lists the options of the backend, and their defaults on the CPU
and on the GPU:

::: details `describe(:di)`

```@repl main
describe(:di)
```

:::

## Choosing a backend

A backend is built with `OptimalControl.DifferentiationInterface`, whose option
`ad_backend` is a backend type of [ADTypes](https://github.com/SciML/ADTypes.jl). Like the
modelers and solvers (`OptimalControl.ADNLP`, `OptimalControl.Ipopt`), it is written with
the module name, since it is not exported: it has the name of the package it relies on. The
package [DifferentiationInterface](https://github.com/JuliaDiff/DifferentiationInterface.jl)
re-exports the ADTypes backend types; add it to your environment to use them. For example,
ForwardDiff with a chunk size of one:

```@repl main
using DifferentiationInterface: AutoForwardDiff
backend = OptimalControl.DifferentiationInterface(; ad_backend=AutoForwardDiff(chunksize=1))
```

Every operation accepts this backend with `ad_backend=`, for one call. It also accepts the
ADTypes backend itself, `AutoForwardDiff(chunksize=1)`, which stands for the CPU
`OptimalControl.DifferentiationInterface` built from it. The same two forms work for a
`Flow` (see [Flows overview](@ref flows-overview)), so one value can be passed everywhere. A
backend for the GPU is always given in the first form (see [GPU](@ref geometry-ad-backend-gpu) below).

```@repl main
X(x) = [x[2], -x[1]];
f(x) = x[1]^2 + x[2]^2 + x[1];
ad(X, f; ad_backend=backend)([1.0, 2.0])   # 2x₁x₂ - 2x₂x₁ + x₂
ad(X, f; ad_backend=AutoForwardDiff(chunksize=1))([1.0, 2.0])
```

`dg_ad_backend!` changes the default for the rest of the session. Keep the previous one to
restore it:

```@repl main
previous = dg_ad_backend();
dg_ad_backend!(backend);
ad(X, f)([1.0, 2.0])
```

```@repl main
dg_ad_backend!(previous);
dg_ad_backend()
```

```@example main
@assert ad(X, f; ad_backend=backend)([1.0, 2.0]) ≈ 2                         # hide
@assert ad(X, f; ad_backend=AutoForwardDiff(chunksize=1))([1.0, 2.0]) ≈ 2    # hide
@assert ad(X, f)([1.0, 2.0]) ≈ 2                                             # hide
@assert dg_ad_backend() === previous                                         # hide
nothing                                                                      # hide
```

## [GPU](@id geometry-ad-backend-gpu)

The GPU backend is built with the parameter `GPU`. Its default is Mooncake, since ForwardDiff
does not run on GPU arrays:

```@repl main
OptimalControl.DifferentiationInterface{GPU}()
```

It differentiates functions of `CuArray`s, and needs CUDA and Mooncake to be loaded, as
`Flow(…; method=:gpu)` does. An ADTypes backend passed alone always stands for the CPU: on the
GPU, pass this strategy (see [Flows overview](@ref flows-overview)).

## See also

- [Geometry overview](@ref geometry-overview): the operations that use this backend.
- [GPU](@ref solve-gpu): solving on a GPU.
- [Flows overview](@ref flows-overview): the `method=:cpu` and `method=:gpu` options of
  `Flow`.
