# [Flows overview](@id flows-overview)

`Flow` is one constructor that does three distinct jobs: **indirect optimal control** (build
the Hamiltonian flow of the Pontryagin Maximum Principle, write a shooting function, solve it),
**simulation** (integrate a controlled system under an open-loop or feedback control), and
**inspection** (pull the Hamiltonian, the Hamiltonian vector field, or the control law back out
of a flow you built). This page maps the section and recaps just enough PMP to make the rest
make sense.

## Why flows

The direct methods ([Solve](@ref solve-overview)) discretise the whole problem into one large
nonlinear program. Flows integrate instead: you supply a control law — from the PMP, from a
feedback design, from anywhere — and get back an ODE solution. Direct methods win when you
don't yet have a control law and want the solver to find one; flows win once you do, whether
that law came from solving the PMP by hand, from a direct solve's costate, or from a controller
you designed independently of any optimisation.

## The Pontryagin Maximum Principle, briefly

The notation is the one of [Notation and conventions](@ref modelling-formulation-conventions).
For a problem with dynamics $\dot x = f(t,x,u,v)$ and Lagrange cost $f^0$, the
pseudo-Hamiltonian is

```math
H(t, x, p, u, v) = p \cdot f(t,x,u,v) + p^0 f^0(t,x,u,v),
```

with $p^0 = -1$ in the normal case. Along an optimal trajectory, the control **maximises**
$H$. When this maximisation gives the control in feedback form, a **control law**
$u(t,x,p,v)$, substituting it gives the maximised Hamiltonian
$\mathbf{H}(t,x,p,v) = H(t,x,p,u(t,x,p,v),v)$, whose Hamiltonian system

```math
\dot x = \nabla_p \mathbf{H}, \qquad \dot p = -\nabla_x \mathbf{H}
```

gives the extremals. Its flow, $t \mapsto (x(t), p(t))$ from $(x_0, p_0)$, is what `Flow`
computes. The boundary and transversality conditions then turn "integrate the flow" into
"find the missing $p_0$": that is [shooting](@ref flows-shooting).

## From the PMP to a flow

You supply the control law, worked out by hand, and `Flow` builds the Hamiltonian flow. For
the energy-minimal double integrator below, $H = p_1 v + p_2 u - u^2/2$ is maximised by
$u = p_2$, the second costate component: the control law is `(x, p) -> p[2]`.
[From an OCP](@ref flows-from-ocp) explains how `Flow(ocp, law)` reads the dynamics and the
cost from the problem.

## [Three things this section does](@id flows-overview-map)

- **Indirect solving** — [From an OCP](@ref flows-from-ocp), [Shooting](@ref flows-shooting),
  [Multi-phase flows](@ref flows-multi-phase), [Constrained arcs](@ref flows-constrained-arcs).
- **Simulation** — [Simulation](@ref flows-simulation): integrate under a
  given control, no optimisation involved.
- **Inspection** — [Accessors](@ref flows-accessors): the Hamiltonian,
  its vector field, the pseudo-Hamiltonian, the control law you passed in.

[From Hamiltonians](@ref flows-from-hamiltonians) covers the lower-level
constructors these three jobs are all built from, and [GPU](@ref flows-gpu) runs flows and
shooting on a GPU.

## Before you start

Every flow needs an ODE integrator, and none is a hard dependency — load one, most commonly
`OrdinaryDiffEqTsit5`, before building any flow:

```@example main
using OptimalControl
using OrdinaryDiffEqTsit5

t0 = 0
tf = 1
x0 = [-1, 0]

ocp = @def begin
    t ∈ [t0, tf], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    x(t0) == x0
    x(tf) == [0, 0]
    ẋ(t) == [v(t), u(t)]
    0.5∫(u(t)^2) → min
end

f = Flow(ocp, (x, p) -> p[2])
nothing # hide
```

A flow is called in two ways. At a point, it returns the state and the costate at the final
time. From the exact initial costate $p(0) = (12, 6)$, it reaches the target $x(1) = (0, 0)$,
with $p(1) = (12, -6)$:

```@repl main
xf, pf = f(t0, x0, [12, 6], tf)
```

On a time span, it returns the whole trajectory, as a [`Solution`](@ref results-solution)
that can be read and plotted like the solution of a direct solve:

```@repl main
sol = f((t0, tf), x0, [12, 6]);
objective(sol)
```

```@example main
@assert isapprox(xf, [0, 0]; atol=1e-8) && isapprox(pf, [12, -6]; atol=1e-8)   # hide
@assert isapprox(objective(sol), 6; atol=1e-8)                                 # hide
nothing                                                                        # hide
```

Every page in this section opens with `using OrdinaryDiffEqTsit5`. Without it, `Flow` raises
an error at construction, naming the package to load:

```@eval
Main.CTBase.DevTools.repl_without_extensions(
    :OptimalControl,
    "using OptimalControl",
    """
    ocp = @def begin
        t ∈ [0, 1], time
        x ∈ R, state
        u ∈ R, control
        x(0) == 1
        ẋ(t) == u(t)
        ∫(u(t)^2) → min
    end""",
    "Flow(ocp, (x, p) -> p / 2)",
)
```

## Choosing an integrator and its options

`describe` covers the indirect side too, not just the direct-solve strategies from
[Choosing a method](@ref solve-choosing-a-method): `:sciml` for the integrator family,
`:di` for the automatic-differentiation backend that builds a Hamiltonian's vector field.

::: details `describe(:sciml)`

```@repl main
describe(:sciml)
```

:::

The options used most are `alg` (the ODE algorithm, `Tsit5()` by default), `reltol` and
`abstol` (`1e-8` each by default), `saveat` (the times at which to save the trajectory) and
`dense` (dense output, `:auto` by default: `false` for a point call, `true` for a trajectory
call). Pass them as keywords when you build a flow, for example
`Flow(ocp, law; reltol=1e-10, alg=Tsit5())`. See [Plot with Plots](@ref results-plot-flow) for the
grid of a trajectory and `saveat`.

Another integrator only needs its package. Here the 9th-order Verner method, with tighter
tolerances:

```@repl main
using OrdinaryDiffEqVerner
f9 = Flow(ocp, (x, p) -> p[2]; alg=Vern9(), reltol=1e-12, abstol=1e-12);
f9(t0, x0, [12, 6], tf)
```

```@example main
xf9, pf9 = f9(t0, x0, [12, 6], tf)                                                # hide
@assert isapprox(xf9, [0, 0]; atol=1e-10) && isapprox(pf9, [12, -6]; atol=1e-10)  # hide
nothing                                                                           # hide
```

The vector field of the Hamiltonian is computed by automatic differentiation, with the
backend of the family `:di`: ForwardDiff on the CPU by default. Its option `ad_backend`, a
backend type of [ADTypes](https://github.com/SciML/ADTypes.jl), is passed when you build a
flow, as the integrator options are:

::: details `describe(:di)`

```@repl main
describe(:di)
```

:::

Here ForwardDiff with a chunk size of one; the package DifferentiationInterface re-exports
the ADTypes backend types. A flow takes the ADTypes backend itself, or the
`OptimalControl.DifferentiationInterface` built from it, the form the operations of
[Geometry](@ref geometry-overview) also accept (see [AD backend](@ref geometry-ad-backend)):

```@repl main
using DifferentiationInterface: AutoForwardDiff
f_ad = Flow(ocp, (x, p) -> p[2]; ad_backend=AutoForwardDiff(chunksize=1));
f_ad(t0, x0, [12, 6], tf)
backend = OptimalControl.DifferentiationInterface(; ad_backend=AutoForwardDiff(chunksize=1));
f_di = Flow(ocp, (x, p) -> p[2]; ad_backend=backend);
f_di(t0, x0, [12, 6], tf)
```

```@example main
xf_ad, pf_ad = f_ad(t0, x0, [12, 6], tf)                                                  # hide
@assert isapprox(xf_ad, [0, 0]; atol=1e-8) && isapprox(pf_ad, [12, -6]; atol=1e-8)        # hide
xf_di, pf_di = f_di(t0, x0, [12, 6], tf)                                                  # hide
@assert xf_di ≈ xf_ad && pf_di ≈ pf_ad                                                    # hide
nothing                                                                                   # hide
```

## CPU and GPU

The parameters `:cpu` and `:gpu`, the same as for [`solve`](@ref solve-gpu), are passed with
the `method` keyword **when you build** a flow, `Flow(ocp, law; method=:gpu)`. The keyword
takes the parameter alone: a *method* of `solve`, the quadruplet of
[Choosing a method](@ref solve-choosing-a-method), has no meaning for a flow. The call
has no such keyword: `f(t0, x0, p0, tf; method=:gpu)` is rejected.

`method=:gpu` selects the GPU variants of the integrator and of the automatic
differentiation backend (Mooncake); the initial state and costate must then be device
arrays (`CuArray`). Called with host arrays, or without Mooncake loaded, the flow raises at
the first call an error that names the cause. The page [GPU](@ref flows-gpu) of this section
integrates a flow and solves a shooting problem on the GPU.

A backend passed with `ad_backend=` follows `method`, never the other way round. An ADTypes
backend is read as a CPU backend, so on the GPU pass the strategy
`OptimalControl.DifferentiationInterface{GPU}(…)` (see [AD backend](@ref geometry-ad-backend-gpu)).
A strategy whose parameter differs from `method`, such as a GPU backend without
`method=:gpu`, raises an `IncorrectArgument` when the flow is built.

## See also

The pages of this section are mapped in [Three things this section does](@ref flows-overview-map). Outside it:

- [Solve overview](@ref solve-overview) — the direct-method counterpart to everything here.
- [Geometry](@ref geometry-overview) — the Lie-theoretic tools some of these constructors build on.
- [Notation and conventions](@ref modelling-formulation-conventions) — the signs and symbols
  used throughout this section.
