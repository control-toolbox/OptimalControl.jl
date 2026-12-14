# [Migrating from v2.0](@id migration)

This page is for a script written for `OptimalControl.jl` v2.0: it says what to change for v3.0.
Version 3.0 reorganised the ecosystem so that every name has exactly one owner. A problem
written with `@def` and solved with `solve` mostly runs as before; the changes are in the flows,
in the differential geometry, and in the multipliers of a solution.

- Most changes are mechanical: a `Lie` becomes an `ad`, a `success` becomes a `successful`. The
  old spelling fails, most often with a message that names its replacement.
- A few change a result or a meaning **without an error**, such as the sign of some
  multipliers. Read [What changed meaning silently](@ref migration-silent) even if your script
  still runs.

The full record of the breaking changes, with the reasons, is
[`BREAKING.md`](https://github.com/control-toolbox/OptimalControl.jl/blob/main/BREAKING.md) in
the repository.

!!! note "The versions between 2.0 and 3.0"

    Versions 2.1 and 2.2 were published only as betas, so the messages that say "removed in
    v2.1.0-beta" speak of a change between v2.0 and v3.0. If you used one of the betas, see
    also [If you used a beta](@ref migration-betas).

## Start here: `Flow` needs an integrator

This is the most common first failure. The ODE integrators are no longer a dependency of the
package: load one before building a flow.

```julia
using OptimalControl
using OrdinaryDiffEqTsit5   # required before any Flow(...)

f = Flow(ocp, (x, p) -> p[2])
```

Without it, `Flow` fails with an `ExtensionError` that names the package to load. The direct
method, `solve`, does not need it. See [Installation](@ref getting-started-installation) and
[Flows overview](@ref flows-overview).

`using OrdinaryDiffEq` still works, but v3.0 goes with its version 7, which exports fewer
algorithms: `BS5`, for instance, is no longer among them. If your project bounds the versions
of other packages, v3.0 also asks for MadNLP 0.10, MadNLPGPU 0.10 and CUDA 6.

## What was renamed

| v2.0 | Now | Notes |
| :--- | :--- | :--- |
| `OptimalControl.VectorField`, `OptimalControl.Hamiltonian`, … | `VectorField`, `Hamiltonian`, … | exported; the qualified form still works |
| `Lie(X, f)` | `ad(X, f)` | `Lie` throws, naming `ad` |
| `X ⋅ f` | `ad(X, f)` | no operator; `X ⋅ f` throws, naming `ad`, when `X` is a `VectorField` |
| `HamiltonianLift` | `Lift(f)` to build; `OptimalControl.LiftedHamiltonianFunction` to name the type | renamed **and** re-parented, see [What changed meaning silently](@ref migration-silent) |
| `autonomous=`, `variable=`, `inplace=` (constructor keywords) | `is_autonomous=`, `is_variable=`, `is_inplace=` | on `VectorField`, `Hamiltonian`, the other constructors, `Lift`, `ad`, `Poisson` and `@Lie` |
| `Flow(f)` with `f::Function` | `Flow(VectorField(f))`, `Flow(Hamiltonian(f))`, `Flow(HamiltonianVectorField(f))` | a function alone does not say which flow to build |
| `Flow(ocp, u, g, μ)` | `Flow(ocp, u; multipliers=g => μ)` | a constraint and its multiplier, as a pair |
| `f(t0, x0, p0, tf, λ)`, `f(t0, x0, tf, λ)` | `f(t0, x0, p0, tf; variable=λ)`, `f(t0, x0, tf; variable=λ)` | `variable=` is a keyword, required on a problem with a variable |
| `augment=true` | `variable_costate=true` | returns `(xf, pf, pvf)` |
| `CTSolvers.Modelers.ADNLP()`, `CTDirect.Collocation()` | `OptimalControl.ADNLP()`, `OptimalControl.Collocation()` | the modules `CTSolvers` and `CTDirect` are not exported |
| `f((t0, tf), x0, p0; saveat=…)` | `f((t0, tf), x0, p0; grid=n)`, or `f(times, x0, p0)` | see [What changed shape](@ref migration-shape) |
| `CTBase.IncorrectArgument`, `CTModels.…`, `CTFlows.…` | `OptimalControl.IncorrectArgument`, … | no module name is exported any more; load the package yourself if you need it |
| `time(ocp)`, `time(sol)` | `times(ocp)`, `time_grid(sol)` | `time` is `Base.time` |
| `success(sol)` | `successful(sol)` | `success` is `Base.success` |

## [What changed shape](@id migration-shape)

**The flow call.** The variable is passed by keyword, never by position:

```julia
f(t0, x0, p0, tf, λ)                                  # [!code --]
f(t0, x0, p0, tf; augment=true)                       # [!code --]
f(t0, x0, p0, tf; variable=λ)                         # [!code ++]
f(t0, x0, p0, tf; variable=λ, variable_costate=true)  # [!code ++]
```

On a problem with a variable, `variable=` is required: without it, the call throws, saying what
to pass. The call also accepts `unsafe=true`, which does not check the return code of the
integrator: inside a shooting function, a failed integration then shows in the residual
instead of stopping the solver (see [Shooting](@ref flows-shooting)). The integrator options
(`saveat=`, `abstol=`, `reltol=`, `alg=`, …) are no longer accepted by the call. Pass them when
the flow is built:

```julia
f = Flow(ocp, (x, p) -> p[2]; abstol=1e-8)
f(t0, x0, p0, tf)
```

**The times of a trajectory.** `saveat=` on the call was the way to get a smooth plot. It is
no longer needed: a trajectory has 250 times by default. `grid=n` gives `n` evenly spaced times,
and times given in place of the span are used as they are:

```julia
sol = f((t0, tf), x0, p0; saveat=range(t0, tf, 100))   # [!code --]
sol = f((t0, tf), x0, p0)                              # [!code ++]
sol = f((t0, tf), x0, p0; grid=100)                    # [!code ++]
sol = f(range(t0, tf, 100), x0, p0)                    # [!code ++]
```

**The trajectory of a Hamiltonian flow.** `Flow(Hamiltonian(h))` and
`Flow(HamiltonianVectorField(hv))`, called on a time span, returned the solution of
OrdinaryDiffEq, whose value stacks the state and the costate in one vector. The value of the
trajectory is now a pair:

```julia
sol = z((t0, tf), x0, p0)
x, p = sol(tf)[1:2], sol(tf)[3:4]   # [!code --]
x, p = sol(tf)                      # [!code ++]
```

**Constrained flows.** The constraint and its multiplier are a keyword, as a pair:

```julia
fb = Flow(ocp, u, g, μ)                  # [!code --]
fb = Flow(ocp, u; multipliers=g => μ)    # [!code ++]
```

`multipliers=` takes a constraint and its multiplier as a pair, or several pairs. The
constraint is a function, a typed constraint, or the label of a constraint of the problem,
`multipliers=:vmax => μ`: a path constraint or a box on the state or the control. The label
takes the constraint with its bound and its side, and the solution of the flow then carries
its multiplier: see [Constrained arcs](@ref flows-constrained-arcs).

**Keywords take an `is_` prefix**, on `VectorField`, `Hamiltonian` and the other constructors, on
`Lift`, `ad` and `Poisson`, and on `@Lie`:

```julia
VectorField(f; autonomous=false, variable=true)        # [!code --]
@Lie [X, Y] autonomous=false                            # [!code --]
VectorField(f; is_autonomous=false, is_variable=true)   # [!code ++]
@Lie [X, Y] is_autonomous=false                         # [!code ++]
```

The old keyword on `@Lie` raises an `IncorrectArgument` that lists the accepted keywords. On
`VectorField` and `Hamiltonian`, it raises a `MethodError`, "got unsupported keyword argument".

## [What changed meaning silently](@id migration-silent)

These changes do not raise an error.

!!! warning "The sign of the multipliers and of the costate"

    What `dual(sol, ocp, :label)` and `costate(sol)` return now follows
    [one sign convention](@ref modelling-hamiltonians-sign), the same for `→ min` and `→ max`, for
    a box and for a path constraint. In v2.0, the sign depended on both. Compared with v2.0,
    with Ipopt:

    | Value | `→ min` problem | `→ max` problem |
    | :--- | :--- | :--- |
    | costate, multipliers of the boundary constraints | unchanged | opposite |
    | path constraint, two bounds or an upper bound only | unchanged | opposite |
    | path constraint, a lower bound only | opposite | unchanged |
    | box, two bounds or an upper bound only | opposite | unchanged |
    | box, a lower bound only | unchanged | opposite |

    A path constraint is here a constraint that is not a box, such as `v(t) + u(t) ≤ 1`. If your
    script changed a sign to compensate, for instance to start a shooting method from the
    costate of a `→ max` problem, remove it. The scale of the multipliers has not changed: see
    [Dual variables](@ref results-solution-duals).

!!! warning "The objective of a flow integrated backward"

    In v2.0, the solution of `f((tf, t0), xf, pf)` had an objective with the wrong sign. It is
    now the one of the same arc integrated forward. Remove the correction, if you had one.

!!! warning "Functional API: a 1-D state, control or variable is a number"

    In v2.0, the functions given to `dynamics!`, `objective!` and `constraint!` always received
    vectors, of length 1 in dimension 1. They now receive a number in dimension 1, as with
    `@def`. Code that reads `x[1]` or `u[1]` still works, since a number can be indexed in
    Julia, but a function that only accepts a vector, such as `f(x::AbstractVector)`, does not.
    See [Shapes in callbacks](@ref modelling-functional-api-shapes).

!!! warning "`Lift(f::Function)` is no longer an `AbstractHamiltonian`"

    In v2.0, lifting a plain function and lifting a `VectorField` gave the same kind of object.
    Now, the lift of a function is a function, `OptimalControl.LiftedHamiltonianFunction`:

    ```julia
    H = Lift(f)                  # f::Function
    H isa AbstractHamiltonian    # false now, true in v2.0
    ```

    A test `isa AbstractHamiltonian` on it is now false. The lift of a `VectorField` is still a
    `Hamiltonian`. See [Lift](@ref geometry-lift).

!!! warning "An open-loop law is a function of time"

    An open-loop control is a function of time, `u(t)`, or `u(t, v)` with a variable. A
    function without argument, as an autonomous open loop was written before, is accepted
    when the law is built, and fails only when the flow runs, with a `MethodError`:

    ```julia
    bad_law = OpenLoop(() -> 1.0)                          # accepted
    Flow(ControlledVectorField(fc), bad_law)(t0, x0, tf)   # MethodError here  [!code error]
    ```

    See [Simulation](@ref flows-simulation).

!!! warning "The old state-flow call runs on a flow with a costate"

    In v2.0, a flow of the state was called `f(t0, x0, tf, λ)`, with the variable $\lambda$ in
    the 4th position. The flow of a problem without a variable is called
    `f(t0, x0, p0, tf)`, also with four arguments. Called the old way, it **runs**, with the
    arguments shifted: `tf` is taken as `p0`, and `λ` as `tf`.

    ```julia
    f(t0, x0, tf, λ)   # runs as f(t0, x0, p0=tf, tf=λ)  [!code warning]
    ```

    It fails only when the shapes do not match. Check these calls by hand.

## [What you get instead of an error](@id migration-instead-of-error)

The removed spellings throw a `PreconditionError` naming their replacement. With a problem
`ocp` with a variable, its solution `sol`, a vector field `X` and a function `f`:

```@setup migration
using OptimalControl
using OrdinaryDiffEqTsit5
using NLPModelsIpopt

ocp = @def begin
    tf ∈ R, variable
    t ∈ [0, tf], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    tf ≥ 0
    x(0) == [-1, 0]
    x(tf) == [0, 0]
    ẋ(t) == [v(t), u(t)]
    tf → min
end
sol = solve(ocp; display=false)

X = VectorField(x -> [x[2], -x[1]])
f(x) = x[1]^2

t0, x0, p0, tf, λ = 0, [-1.0, 0.0], [1.0, 1.0], 1.0, 2.0
fh = Flow(ocp, (x, p, v) -> 1)                                 # a flow of the problem
fs = Flow(VectorField((x, v) -> -v * x; is_variable=true))     # a flow of the state, with a variable
g(x, u, v) = x[1]
μ(x, p, v) = 0
```

```@repl migration
Lie(X, f)
```

```@repl migration
X ⋅ f
```

```@repl migration
HamiltonianLift(f)
```

```@repl migration
time(ocp)
```

```@repl migration
time(sol)
```

```@repl migration
success(sol)
```

```@repl migration
Flow(f)
```

```@repl migration
Flow(ocp, (x, p, v) -> 0, g, μ)
```

On the flow `fh` of the problem, and on the flow `fs` of a state with a variable:

```@repl migration
fh(t0, x0, p0, tf, λ)
```

```@repl migration
fs(t0, 1.0, tf, λ)
```

```@repl migration
fh(t0, x0, p0, tf; variable=λ, augment=true)
```

`X ⋅ f` is caught when `X` is a `VectorField`. With a plain function `X`, as in v2.0, it raises
a `MethodError` about `iterate`.

## What raises another error

| Spelling | What happens | Write instead |
| :--- | :--- | :--- |
| `f(t0, x0, p0, tf; saveat=…)`, and the other integrator options on a call | `MethodError`, "unsupported keyword argument" | `Flow(…; saveat=…)`, when the flow is built |
| `CTSolvers.Modelers.ADNLP()`, `CTDirect.Collocation()` | `UndefVarError` on `CTSolvers` or `CTDirect` | `OptimalControl.ADNLP()`, `OptimalControl.Collocation()` |
| `f((t0, tf), x0, p0; saveat=…)` | `MethodError`, "unsupported keyword argument" | `f((t0, tf), x0, p0; grid=n)` |
| `dual(sol, ocp, :label)` of a path or boundary constraint, solved with `:exa` | `PreconditionError`; v2.0 returned `0`, a value that was never computed | solve with `:adnlp` |
| `solve(ocp; modeler=OptimalControl.ADNLP(), toll=1e-8)`, an unknown option in explicit mode | `IncorrectArgument`; v2.0 ignored it | correct the name, or give the option to the strategy: `OptimalControl.Ipopt(tol=1e-8)` |
| `CTModels.…`, `CTBase.…`, `CTFlows.…`, `ExaModels.…` after `using OptimalControl` alone | `UndefVarError` on the module | `OptimalControl.…`, or load the package |
| `using ExaModels` next to `using OptimalControl`, then `objective(sol)` | `UndefVarError`: both packages export `objective` and `constraint` | drop it: `:exa` does not need it; or `using ExaModels: ExaModels` |
| `@Lie [X, Y] autonomous=false` | `IncorrectArgument`, with the accepted keywords | `@Lie [X, Y] is_autonomous=false` |
| `VectorField(f; autonomous=false)`, `Hamiltonian(h; variable=true)`, `Lift(f; autonomous=false)` | `MethodError`, "unsupported keyword argument" | `is_autonomous=`, `is_variable=` |

## Initial guesses as named tuples

[`@init`](@ref solve-initial-guess) is the recommended way to write an initial guess. The
named tuple of v2.0 still works, with the fields `state`, `control` and `variable` (see
[Initial guess](@ref solve-initial-guess)), and also with the labels of the components:

```julia
sol = solve(ocp; init=(state=[-0.2, 0.1], control=-0.2))
sol = solve(ocp; init=(q=-1.0, v=0.0, u=0.1, tf=2.0))
```

`@init` checks the labels against the problem. In both forms, the costate and the multipliers
cannot be given a guess.

## [If you used a beta](@id migration-betas)

The old spellings stopped working in v2.1.0-beta, and the messages that name their
replacements ([What you get instead of an error](@ref migration-instead-of-error)) came in
2.2.0-beta: with exactly v2.1.0-beta, the same mistakes give a bare `UndefVarError` or
`MethodError`.

Version 3.0 also renames what v2.1.0-beta introduced for the flows. The old spellings throw an
error that gives the new one.

**A constraint and its multiplier are one pair**, as for
[`hamiltonian(ocp, u; multipliers=…)`](@ref modelling-hamiltonians-feedback):

```julia
Flow(ocp, u; constraint=:c, multiplier=μ)                 # [!code --]
Flow(ocp, u; constraint=(:a, :b), multiplier=(μa, μb))    # [!code --]
Flow(ocp, u; multipliers=:c => μ)                         # [!code ++]
Flow(ocp, u; multipliers=(:a => μa, :b => μb))            # [!code ++]
```

**The accessors of a flow have no `get_` prefix**, and a flow, its trajectory and its solution
share `switching_times` and `phase_labels`:

| Before | Now |
| :--- | :--- |
| `get_hamiltonian_gradient(f)`, `get_variable_gradient(f)` | `hamiltonian_gradient(f)`, `variable_gradient(f)` |
| `get_pseudo_hamiltonian_gradient(f)`, `get_pseudo_variable_gradient(f)` | `pseudo_hamiltonian_gradient(f)`, `pseudo_variable_gradient(f)` |
| `get_switching_times(f)`, `get_flows(f)`, `get_jumps(f)` | `switching_times(f)`, `phase_flows(f)`, `jumps(f)` |
| `get_switching_time(f, i)`, `get_flow(f, i)`, `get_jump(f, i)` | `switching_times(f)[i]`, `phase_flows(f)[i]`, `jumps(f)[i]` |

## From v1.x to v2.0

For the older migration from v1.x to v2.0 (the direct-mode API, option routing, the methods),
see the second section of
[`BREAKING.md`](https://github.com/control-toolbox/OptimalControl.jl/blob/main/BREAKING.md#breaking-changes-v1x--v20).
