# [Solve overview](@id solve-overview)

`solve` is the entry point for the direct methods: transcribe the problem, hand it to an NLP
solver, get a [`Solution`](@ref results-solution) back. This page shows the quickest way to
call it, how to read what it prints, and the two ways to steer it away from its defaults.

## The direct method

A direct method replaces the optimal control problem by a finite-dimensional one: a grid cuts
the time interval, the unknowns are the values of the state and of the control on the grid,
and the dynamics becomes the equations of an integration scheme between consecutive points.
This gives a nonlinear program (NLP), solved by an NLP solver, Ipopt by default; its
multipliers give the costate of the solution. The equations are on
[The direct method](@ref modelling-discretisation-direct-method).

`solve` carries out these steps with three strategies: a **discretizer** (the grid and the
scheme), a **modeler** that builds the NLP, and a **solver**, plus a **parameter**, `:cpu` or
`:gpu`, for where they run. Together they form the *method* of the solve (see
[Choosing a method](@ref solve-choosing-a-method)). The rest of this section shows
how to choose and configure them. [Discretisation](@ref modelling-discretisation) runs the
steps one by one, and keeps the discretised problem and the NLP to inspect them or to hand them
to another solver.

## Quick start

```@example main
using OptimalControl
using NLPModelsIpopt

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

sol = solve(ocp)
nothing # hide
```

A solver package must be loaded before calling `solve`: here `using NLPModelsIpopt` provides
the default `:ipopt`. Without it, `solve` raises an `ExtensionError` naming the missing
package and the `using` statement that fixes it (see [Installation](@ref getting-started-installation)).

## Reading the display

Before running, `solve` prints the method it is about to use, then a **Configuration** box
with one line per strategy: the discretizer, the modeler and the solver. Each line lists the
options that differ from the strategy's defaults. Above, no option was passed, so the box only
names the strategies. Pass some options, and they appear on the line of the strategy that
receives them:

```@example main
sol = solve(ocp; grid_size=50, scheme=:trapeze, max_iter=100, print_level=0)
nothing # hide
```

The box now shows:

- **Discretizer**: `collocation`, with `grid_size = 50` and `scheme = trapeze`;
- **Modeler**: `adnlp`, with no option of its own;
- **Solver**: `ipopt`, with `max_iter = 100` and `print_level = 0`.

Each option was sent to the strategy that declares it: this is the automatic routing described
in [Options](@ref solve-options). Some defaults depend on the `:cpu`/`:gpu` parameter; they are
shown too, tagged `[cpu-dependent]` (or `[gpu-dependent]`). For instance, MadNLP's linear solver:

```@example main
using MadNLP
sol = solve(ocp, :madnlp; print_level=MadNLP.ERROR)
nothing # hide
```

Default values are not shown. To list every option of a strategy with its default, use
`describe`, for instance `describe(:ipopt)` (see [Options](@ref solve-options)).

## Turning the display off

```@example main
sol = solve(ocp; display=false)
nothing # hide
```

It silences both the configuration box and the solver's own log. Useful once you trust a
configuration and are solving in a loop, a test, or a script.

## The defaults

Calling `solve(ocp)` with no strategy tokens is equivalent to:

```julia
solve(ocp, :collocation, :adnlp, :ipopt, :cpu)
```

This quadruplet is the first entry of [`methods`](@ref)`()`, and completion always takes the
first match, top to bottom (see [Choosing a method](@ref solve-choosing-a-method) for the full
list and how partial descriptions are completed).

## Two ways to steer it

`solve` can be pointed at a different strategy in two styles:

- **descriptive**: symbolic tokens, e.g. `solve(ocp, :madnlp)` (see
  [Choosing a method](@ref solve-choosing-a-method)),
- **explicit**: typed components, e.g. `solve(ocp; solver=OptimalControl.MadNLP())`
  (see [Explicit mode](@ref solve-explicit-mode)).

Use one style or the other in a call, not both: a typed component together with symbolic
tokens is rejected.

```@repl main
solve(ocp, :collocation; solver=OptimalControl.MadNLP())
```

## When it fails

A solve that does not converge still returns a [`Solution`](@ref results-solution). Check it
rather than assuming success. Here we stop Ipopt before its first iteration:

```@example main
sol = solve(ocp; max_iter=0, display=false, print_level=0)
@show successful(sol)              # did the solver report success?
@show status(sol)                  # a Symbol, e.g. :first_order, :max_iter
@show constraints_violation(sol)
nothing # hide
```

```@example main
@assert !successful(sol)            # hide
@assert status(sol) == :max_iter    # hide
nothing                             # hide
```

The solution holds the initial guess, which violates the boundary conditions. A converged
solve reports `successful(sol) == true`, the status `:first_order` and a negligible violation:

```@example main
sol = solve(ocp; display=false, print_level=0)
@show successful(sol)
@show status(sol)
@show constraints_violation(sol)
nothing # hide
```

```@example main
@assert successful(sol)                       # hide
@assert isapprox(objective(sol), 6; rtol=1e-3)  # hide
nothing                                       # hide
```

## See also

- [Choosing a method](@ref solve-choosing-a-method) — the full list of strategies and how
  partial descriptions are completed.
- [Options](@ref solve-options) — routing, inspection with `describe`, disambiguation.
- [Explicit mode](@ref solve-explicit-mode) — build and pass typed components directly.
- [Initial guess](@ref solve-initial-guess) — every way to hand `solve` a starting point.
- [Discretisation](@ref modelling-discretisation) — the discretised problem and the NLP, step
  by step.
