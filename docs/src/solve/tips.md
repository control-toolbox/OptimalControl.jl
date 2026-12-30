# [Tips](@id solve-tips)

Short advice on solving with a direct method. Each tip names a symptom, gives the fix in a few
lines, shows its effect on a small problem, and links to a page that goes further. The code of
each figure is folded under it.

The examples use Ipopt as NLP solver, loaded with `NLPModelsIpopt`, and `Plots` for the figures:

```@example tips
using OptimalControl
using NLPModelsIpopt
using Plots
using Printf
nothing # hide
```

## [An L¹ cost: split the control](@id solve-tips-l1)

!!! tip "Write u = u⁺ − u⁻, with u⁺ ≥ 0 and u⁻ ≥ 0"
    A cost ``\int |u(t)|\,\mathrm{d}t`` is not differentiable at ``u = 0``, and the solver may
    fail to converge. Replace the control by two nonnegative controls, ``u^+`` and ``u^-``,
    and the cost by ``\int (u^+(t) + u^-(t))\,\mathrm{d}t``: the problem is smooth again.

Take ``\dot x = -x + u``, ``|u| \le 1``, from ``x(0) = -1`` to ``x(1) = 0``, and minimise the
L¹ norm of the control. Written with `abs`, Ipopt does not converge:

```@repl tips
l1_abs = @def begin
    t ∈ [0, 1], time
    x ∈ R, state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    x(0) == -1
    x(1) == 0
    ẋ(t) == -x(t) + u(t)
    ∫(abs(u(t))) → min
end;
sol_abs = solve(l1_abs; grid_size=50, display=false);
successful(sol_abs)
iterations(sol_abs)
```

Split the control into ``u^+ - u^-``. The bounds ``|u| \le 1`` become ``0 \le u^\pm \le 1``:

```@repl tips
l1_split = @def begin
    t ∈ [0, 1], time
    x ∈ R, state
    u = (u⁺, u⁻) ∈ R², control
    0 ≤ u⁺(t) ≤ 1
    0 ≤ u⁻(t) ≤ 1
    x(0) == -1
    x(1) == 0
    ẋ(t) == -x(t) + u⁺(t) - u⁻(t)
    ∫(u⁺(t) + u⁻(t)) → min
end;
sol_split = solve(l1_split; grid_size=50, display=false);
successful(sol_split)
iterations(sol_split)
```

The optimal control is off, ``u = 0``, then ``u = 1`` from ``t_1 = \ln(\mathrm{e} - 1)`` on,
for a cost ``1 - t_1``. The split problem reaches it; the cost of the `abs` version is about 0.04
too high:

```@repl tips
t1 = log(ℯ - 1);
J_l1 = 1 - t1
objective(sol_split) - J_l1
objective(sol_abs) - J_l1
```

```@example tips
@assert !successful(sol_abs)                                              # hide
@assert successful(sol_split)                                             # hide
@assert abs(objective(sol_split) - J_l1) < 1e-4                           # hide
@assert objective(sol_abs) - J_l1 > 0.02                                  # hide
@assert iterations(sol_split) < 30 < iterations(sol_abs)                  # hide
nothing # hide
```

::: details Code of the figure

```@example tips
ts_l1 = time_grid(sol_split)
u_abs = control(sol_abs).(ts_l1)
u_split = [u[1] - u[2] for u in control(sol_split).(ts_l1)]
plt_l1 = plot(t -> t < t1 ? 0 : 1, 0, 1; label="exact", color=:black, linestyle=:dash,
              xlabel="t", ylabel="u", size=(600, 300), legend=:topleft)
plot!(plt_l1, ts_l1, u_abs; label="abs(u)", seriestype=:steppost)
plot!(plt_l1, ts_l1, u_split; label="u⁺ - u⁻", seriestype=:steppost)
nothing # hide
```

:::

```@example tips
plt_l1 # hide
```

At the optimum, ``u^+`` and ``u^-`` are never both positive: lowering both by the same amount
keeps the dynamics and lowers the cost. The same split works for each component of a vector
control. The indirect resolution of this problem, an off arc then a bang arc, is in
[Multi-phase flows](@ref flows-multi-phase).

## [Oscillations along a singular arc: regularise](@id solve-tips-regularisation)

!!! tip "Add a small ε ∫ u² to the cost"
    When the control enters the problem linearly, a singular arc is often solved with a control
    that oscillates from one grid point to the next. A small quadratic term in the control,
    ``\varepsilon \int u(t)^2\,\mathrm{d}t``, removes the oscillations, at the price of a small
    change of the problem.

Take the turnpike problem of the [gallery](@ref examples-turnpike): ``\dot x = u``,
``|u| \le 1``, from ``x(0) = 1`` to ``x(2) = 1/2``, minimising
``\frac{1}{2} \int_0^2 x(t)^2\,\mathrm{d}t``. The optimal control is bang–singular–bang:
``u = -1`` on ``[0, 1]``, ``u = 0`` on ``[1, 1.5]``, ``u = 1`` on ``[1.5, 2]``, for a cost of
``3/16``. On the default grid, the control oscillates at the end of the singular arc, before
the switch to ``u = 1``:

```@example tips
turnpike = @def begin
    t ∈ [0, 2], time
    x ∈ R, state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    x(0) == 1
    x(2) == 0.5
    ẋ(t) == u(t)
    ∫(0.5x(t)^2) → min
end

sol_osc = solve(turnpike; display=false)
nothing # hide
```

Add ``\varepsilon \int u^2`` with ``\varepsilon = 10^{-4}``:

```@example tips
ε = 1e-4
turnpike_reg = @def begin
    t ∈ [0, 2], time
    x ∈ R, state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    x(0) == 1
    x(2) == 0.5
    ẋ(t) == u(t)
    ∫(0.5x(t)^2 + ε * u(t)^2) → min
end

sol_reg = solve(turnpike_reg; display=false)
nothing # hide
```

The total variation of the control on the grid, ``\sum_i |u_{i+1} - u_i|``, is 2 for the exact
control: one jump of 1 at each switching time. It measures the oscillations, and the
regularisation brings it back to 2. The cost changes by about ``10^{-4}``:

```@repl tips
variation(sol) = sum(abs, diff(control(sol).(time_grid(sol))));
variation(sol_osc)
variation(sol_reg)
J_turnpike = 3 / 16;
objective(sol_osc) - J_turnpike
objective(sol_reg) - J_turnpike
```

```@example tips
@assert successful(sol_osc) && successful(sol_reg)                       # hide
@assert variation(sol_osc) > 4                                            # hide
@assert abs(variation(sol_reg) - 2) < 0.1                                 # hide
@assert abs(objective(sol_reg) - J_turnpike) < 5e-4                       # hide
nothing # hide
```

::: details Code of the figure

```@example tips
u_turnpike(t) = t < 1 ? -1 : t < 1.5 ? 0 : 1
plt_reg = plot(u_turnpike, 0, 2; label="exact", color=:black, linestyle=:dash,
               xlabel="t", ylabel="u", size=(600, 300), legend=:topleft)
plot!(plt_reg, time_grid(sol_osc), control(sol_osc).(time_grid(sol_osc));
      label="without regularisation", seriestype=:steppost)
plot!(plt_reg, time_grid(sol_reg), control(sol_reg).(time_grid(sol_reg));
      label="ε = 1e-4", seriestype=:steppost)
nothing # hide
```

:::

```@example tips
plt_reg # hide
```

The price shows at the switching times: the regularised control does not jump, it joins the
singular arc over a few grid steps. The oscillations depend on the grid: with
`grid_size=100`, as in the gallery, they are almost gone, and they come back with
`grid_size=150`. Changing the grid is not a fix, the regularisation is. Take ``\varepsilon``
small, and check that the cost hardly moves when you divide it by 10. For the indirect
resolution of the singular arc, see the [turnpike example](@ref examples-turnpike) and
[Singular control](@ref examples-singular-control).

## [Free final time: bound it below](@id solve-tips-free-final-time)

!!! tip "Add tf ≥ tmin, with tmin > 0"
    With a free final time, the solver may try ``t_f \le 0``: the grid collapses or reverses,
    an integral cost can become negative, and the solve fails. A lower bound on ``t_f``,
    **away from 0**, prevents it. ``t_f \ge 0`` is not enough.

Take the double integrator from ``x(0) = (-1, 0)`` to ``x(t_f) = (0, 0)``, minimising
``t_f + \frac{1}{2} \int_0^{t_f} u(t)^2\,\mathrm{d}t``. For a fixed ``t_f``, the least energy
is ``6/t_f^3``, so the optimal final time minimises ``t_f + 6/t_f^3``: ``t_f^* = 18^{1/4}``.
Without a bound, the solve fails, with ``t_f`` at 0:

```@example tips
Base.CoreLogging.disable_logging(Base.CoreLogging.Warn) # hide
nothing # hide
```

```@repl tips
tf_free = @def begin
    tf ∈ R, variable
    t ∈ [0, tf], time
    x ∈ R², state
    u ∈ R, control
    x(0) == [-1, 0]
    x(tf) == [0, 0]
    ẋ(t) == [x₂(t), u(t)]
    tf + 0.5∫(u(t)^2) → min
end;
sol_free = solve(tf_free; display=false);
successful(sol_free)
variable(sol_free)
```

``t_f \ge 0`` does not help: ``t_f`` goes to 0, where reaching the target costs an infinite
energy, and even slightly below:

```@repl tips
tf_nonneg = @def begin
    tf ∈ R, variable
    t ∈ [0, tf], time
    x ∈ R², state
    u ∈ R, control
    tf ≥ 0
    x(0) == [-1, 0]
    x(tf) == [0, 0]
    ẋ(t) == [x₂(t), u(t)]
    tf + 0.5∫(u(t)^2) → min
end;
sol_nonneg = solve(tf_nonneg; grid_size=50, display=false);
successful(sol_nonneg)
variable(sol_nonneg)
```

When ``t_f`` ends below ``t_0 = 0``, the solution is built on a decreasing time grid, and
`solve` warns: *The time grid for state is not increasing. It is reordered.* (the warnings are
hidden on this page). That warning is the sign of this problem. Bound ``t_f`` by a positive
number instead, here ``t_f \ge 0.1``:

```@repl tips
tf_bounded = @def begin
    tf ∈ R, variable
    t ∈ [0, tf], time
    x ∈ R², state
    u ∈ R, control
    tf ≥ 0.1
    x(0) == [-1, 0]
    x(tf) == [0, 0]
    ẋ(t) == [x₂(t), u(t)]
    tf + 0.5∫(u(t)^2) → min
end;
sol_bounded = solve(tf_bounded; display=false);
successful(sol_bounded)
variable(sol_bounded)
18^(1 / 4)
```

```@example tips
sol_guess = solve(tf_free; init=(variable=1.0,), display=false)           # hide
@assert !successful(sol_free)                                             # hide
@assert !successful(sol_nonneg)                                           # hide
@assert variable(sol_nonneg) < 1e-6                                       # hide
@assert !successful(sol_guess) && variable(sol_guess) < 0                 # hide
@assert successful(sol_bounded)                                           # hide
@assert abs(variable(sol_bounded) - 18^(1 / 4)) < 1e-3                    # hide
Base.CoreLogging.disable_logging(Base.CoreLogging.BelowMinLevel)          # hide
nothing # hide
```

The bound is not active at the solution: it only keeps the iterates away from ``t_f \le 0``.
Choose it below any final time you expect. A guess on ``t_f``, with `init=(variable=1.0,)`,
helps too (see [Initial guess](@ref solve-initial-guess)), but on its own it does not save the
problem without a bound: ``t_f`` then goes far below 0. Not every problem fails without the
bound: the minimum-time problem of the [gallery](@ref examples-double-integrator-time) has none
and converges. The
[free-times tutorials](https://control-toolbox.org/Tutorials.jl/stable/tutorial-free-times-final.html)
bound ``t_f``, ``-t_0`` or ``t_f - t_0`` below by a positive number, for a free final time, a
free initial time, or both.

## [Bounds: a box is not a path constraint](@id solve-tips-box-bounds)

!!! tip "The initial guess is moved inside box bounds, not inside path constraints"
    A bound on a single component of the state, the control or the variable, with constant
    bounds, is a **box** constraint. Any other expression, such as ``u(t)^2 \le 1`` for
    ``|u(t)| \le 1``, is a **path** constraint. The solver moves the guess inside the box
    bounds, and keeps it as given on the path constraints: the point it starts from may not be
    the guess you wrote. Solve with `max_iter=0` to see it.

Take ``\dot x = u``, ``|u| \le 1``, from ``x(0) = 0`` to ``x(1) = 1/2``, minimising
``\int_0^1 u(t)^2\,\mathrm{d}t``. Write the bound as a box, or as ``u(t)^2 \le 1``:

```@example tips
bound_box = @def begin
    t ∈ [0, 1], time
    x ∈ R, state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    x(0) == 0
    x(1) == 0.5
    ẋ(t) == u(t)
    ∫(u(t)^2) → min
end

bound_path = @def begin
    t ∈ [0, 1], time
    x ∈ R, state
    u ∈ R, control
    u(t)^2 ≤ 1
    x(0) == 0
    x(1) == 0.5
    ẋ(t) == u(t)
    ∫(u(t)^2) → min
end
nothing # hide
```

The first has one box constraint on the control, the second one path constraint (see
[Inspect a problem](@ref modelling-inspect)):

```@repl tips
dim_control_constraints_box(bound_box), dim_path_constraints_nl(bound_box)
dim_control_constraints_box(bound_path), dim_path_constraints_nl(bound_path)
```

To see the point the solver really starts from, solve with `max_iter=0`: the solution returned is
the initial point. Start from ``u = 3``, outside the bounds:

```@repl tips
start_box = solve(bound_box; init=(control=3.0,), max_iter=0, display=false);
start_path = solve(bound_path; init=(control=3.0,), max_iter=0, display=false);
control(start_box)(0.5)
control(start_path)(0.5)
```

With a box, the solver, an interior-point method, moves the guess inside the bounds, and a
little away from them: ``u = 3`` becomes ``0.99``. A guess on a bound moves too, so the solver
never starts from an exact bang control:

```@repl tips
start_on_bound = solve(bound_box; init=(control=1.0,), max_iter=0, display=false);
control(start_on_bound)(0.5)
```

With a path constraint, the guess is kept as it is, outside the bounds if you put it there.
Here both forms converge to the same solution, ``u = 1/2``, in a similar number of
iterations:

```@repl tips
sol_box = solve(bound_box; init=(control=3.0,), display=false);
sol_path = solve(bound_path; init=(control=3.0,), display=false);
objective(sol_box), iterations(sol_box)
objective(sol_path), iterations(sol_path)
```

```@example tips
@assert dim_control_constraints_box(bound_box) == 1                       # hide
@assert dim_path_constraints_nl(bound_box) == 0                           # hide
@assert dim_control_constraints_box(bound_path) == 0                      # hide
@assert dim_path_constraints_nl(bound_path) == 1                          # hide
@assert 0.98 < control(start_box)(0.5) < 1                                # hide
@assert control(start_path)(0.5) == 3                                     # hide
@assert 0.98 < control(start_on_bound)(0.5) < 1                           # hide
@assert successful(sol_box) && successful(sol_path)                       # hide
@assert abs(objective(sol_box) - 0.25) < 1e-6                             # hide
@assert abs(objective(sol_path) - 0.25) < 1e-6                            # hide
nothing # hide
```

On this problem the starting point differs and the result does not. When you build a guess,
for instance a bang control on its bounds, check with `max_iter=0` the point the solver really
starts from; see [Initial guess](@ref solve-initial-guess) to build one.

## [A fine grid: start from a coarse one](@id solve-tips-coarse-grid)

!!! tip "Solve on a coarse grid first, then pass the solution as `init`"
    On a fine grid, each iteration of the solver is expensive, and a problem far from its
    starting point needs many of them. Solve first on a coarse grid, where iterations are cheap,
    then on the fine grid from that solution: few iterations are left to do.

Take the Goddard problem of the [guided tour](@ref getting-started-guided-tour): a rocket
maximises its final altitude, with a free final time, a singular arc and a state constraint.

::: details Data and dynamics of the Goddard problem

```@example tips
const r0, v0, m0, mf = 1, 0, 1, 0.6
const Cd, Tmax, β, b = 310, 3.5, 500, 2

function F0(x)
    r, v, m = x
    D = Cd * v^2 * exp(-β * (r - 1))
    return [v, -D / m - 1 / r^2, 0]
end
function F1(x)
    r, v, m = x
    return [0, Tmax / m, -b * Tmax]
end
nothing # hide
```

:::

```@example tips
goddard = @def begin
    tf ∈ R, variable
    t ∈ [0, tf], time
    x = (r, v, m) ∈ R³, state
    u ∈ R, control
    x(0) == [r0, v0, m0]
    m(tf) == mf
    0 ≤ u(t) ≤ 1
    r(t) ≥ r0
    ẋ(t) == F0(x(t)) + u(t) * F1(x(t))
    r(tf) → max
end
nothing # hide
```

Solve directly on a grid of 500 steps, then on a grid of 20 steps followed by the grid of 500
steps, started from the coarse solution:

```@example tips
solve(goddard; grid_size=20, display=false)                               # hide
solve(goddard; grid_size=500, init=solve(goddard; grid_size=20, display=false), display=false) # hide
time_direct = @elapsed sol_direct = solve(goddard; grid_size=500, display=false)
time_coarse = @elapsed sol_coarse = solve(goddard; grid_size=20, display=false)
time_fine = @elapsed sol_fine = solve(goddard; grid_size=500, init=sol_coarse, display=false)

@show iterations(sol_direct) iterations(sol_coarse) iterations(sol_fine)
@show time_direct time_coarse + time_fine
nothing # hide
```

```@example tips
@assert successful(sol_direct) && successful(sol_coarse) && successful(sol_fine)  # hide
@assert abs(objective(sol_fine) - objective(sol_direct)) < 1e-6                   # hide
@assert 4 * iterations(sol_fine) < iterations(sol_direct)                         # hide
@assert time_coarse + time_fine < time_direct                                     # hide
nothing # hide
```

Both reach the same solution. Started from the coarse solution, the fine grid needs about ten
times fewer iterations; the coarse ones cost little, and the total time drops accordingly. The
times above are in seconds, measured when this page was built.

A coarse grid is one way to build a guess from a nearby problem. Another is a problem with a
different parameter: see [Initial guess](@ref solve-initial-guess) for every form `init`
takes, and the [continuation tutorial](https://control-toolbox.org/Tutorials.jl/stable/tutorial-continuation.html)
to follow a family of problems.

## [Check a solution: refine the grid](@id solve-tips-refine-grid)

!!! tip "Solve again on a finer grid, and compare"
    `successful(sol)` says that the solver solved the discretised problem, not that the
    discretisation is accurate. Solve again with a grid twice finer: the change in the cost,
    or in any value you need, tells you the size of the discretisation error.

Take a harmonic oscillator, ``\ddot q = -\omega^2 q + u`` with ``\omega = 4\pi``, from
``(q, \dot q) = (1, 0)`` to ``(0, 0)`` in time 1, minimising
``\frac{1}{2} \int_0^1 u(t)^2\,\mathrm{d}t``. In time 1 the oscillator makes two full turns, and
the minimal cost is ``\omega^2 = 16\pi^2``. Every solve reports success, from 20 steps on:

```@example tips
ω = 4π
oscillator = @def begin
    t ∈ [0, 1], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    x(0) == [1, 0]
    x(1) == [0, 0]
    ẋ(t) == [v(t), -ω^2 * q(t) + u(t)]
    0.5∫(u(t)^2) → min
end

grids = [20, 40, 80, 160, 320]
sols = [solve(oscillator; grid_size=N, display=false) for N in grids]
nothing # hide
```

```@repl tips
all(successful, sols)
```

The costs, and their change from one grid to the next:

```@example tips
J_osc = ω^2
costs = objective.(sols)
println("  grid     cost       change     error")
for i in eachindex(grids)
    change = i == 1 ? "" : @sprintf("%.3f", costs[i] - costs[i-1])
    @printf("%6d  %9.3f  %9s  %8.3f\n", grids[i], costs[i], change, costs[i] - J_osc)
end
```

```@example tips
@assert all(successful, sols)                                             # hide
@assert costs[1] - J_osc > 0.05 * J_osc                                   # hide
@assert abs(costs[end] - J_osc) < 1e-3 * J_osc                            # hide
@assert all(diff(abs.(costs .- J_osc)) .< 0)                              # hide
@assert all(3.5 .< (costs[1:end-1] .- J_osc) ./ (costs[2:end] .- J_osc) .< 4.5) # hide
nothing # hide
```

With 20 steps the cost is about 7 % too high, and the next grid removes three quarters of that:
the change between two grids gives the order of magnitude of the error, without knowing the
exact value. Here the error is divided by 4 each time the grid is doubled: the discretisation is
of order 2.

::: details Code of the figure

```@example tips
plt_refine = plot(grids, abs.(costs .- J_osc); xscale=:log10, yscale=:log10, marker=:circle,
                  xticks=(grids, string.(grids)), label="error of the cost",
                  xlabel="grid size", ylabel="error",
                  size=(600, 300), legend=:topright)
plot!(plt_refine, grids, abs(costs[1] - J_osc) .* (grids[1] ./ grids) .^ 2;
      label="slope -2", color=:black, linestyle=:dash)
nothing # hide
```

:::

```@example tips
plt_refine # hide
```

The default grid has 250 steps. Refine until the values you need stop changing. The available
discretisation schemes are described in [Discretisation](@ref modelling-discretisation).

## [Variables of very different sizes: normalise](@id solve-tips-normalise)

!!! tip "Write the problem in variables of order 1"
    When the variables, or their shares of the cost, differ by orders of magnitude, the solver
    can stop on a point that is not optimal for some of them, and may even report success.
    Change the variables so that each is of order 1.

Take two independent pendulums, ``\ddot\theta_i = -\sin\theta_i + w_i``, each from
``(\theta_i, \dot\theta_i) = (\pi/2, 0)`` to ``(\pi, 0)`` in time 3, minimising their energy
``\frac{1}{2} \int_0^3 (w_1(t)^2 + w_2(t)^2)\,\mathrm{d}t``. Write the first one in a unit
``10^6`` times smaller, ``q_1 = 10^6\, \theta_1``, and the second in a unit ``10^6`` times
larger, ``q_2 = 10^{-6}\, \theta_2``, with the controls ``u_1 = 10^6\, w_1`` and
``u_2 = 10^{-6}\, w_2``, and minimise the energy in these units:

```@example tips
a, c = 1e6, 1e-6
pendulums = @def begin
    t ∈ [0, 3], time
    x = (q₁, v₁, q₂, v₂) ∈ R⁴, state
    u = (u₁, u₂) ∈ R², control
    x(0) == [a * π / 2, 0, c * π / 2, 0]
    x(3) == [a * π, 0, c * π, 0]
    ẋ(t) == [v₁(t), -a * sin(q₁(t) / a) + u₁(t), v₂(t), -c * sin(q₂(t) / c) + u₂(t)]
    0.5∫(u₁(t)^2 + u₂(t)^2) → min
end
nothing # hide
```

The pendulums are independent, so this problem has the same solution as the problem in
``(\theta, w)``: each pendulum minimises its own energy. The same problem, normalised:

```@example tips
pendulums_normalised = @def begin
    t ∈ [0, 3], time
    z = (θ₁, ω₁, θ₂, ω₂) ∈ R⁴, state
    w = (w₁, w₂) ∈ R², control
    z(0) == [π / 2, 0, π / 2, 0]
    z(3) == [π, 0, π, 0]
    ż(t) == [ω₁(t), -sin(θ₁(t)) + w₁(t), ω₂(t), -sin(θ₂(t)) + w₂(t)]
    0.5∫(w₁(t)^2 + w₂(t)^2) → min
end
nothing # hide
```

Solve both:

```@repl tips
sol_units = solve(pendulums; display=false);
sol_normalised = solve(pendulums_normalised; display=false);
successful(sol_units), status(sol_units), iterations(sol_units)
successful(sol_normalised), status(sol_normalised), iterations(sol_normalised)
```

Compare the energy of each pendulum, ``\frac{1}{2} \int w_i^2``, computed on the grid:

```@repl tips
energy(sol, i, scale) = (ts = time_grid(sol); w = [u[i] / scale for u in control(sol).(ts)];
                         0.5 * sum(diff(ts) .* w[1:end-1] .^ 2));
energy(sol_normalised, 1, 1), energy(sol_normalised, 2, 1)
energy(sol_units, 1, a), energy(sol_units, 2, c)
```

```@example tips
diag = "units: $(status(sol_units)), $(iterations(sol_units)) it., E = $(energy(sol_units, 1, a)), $(energy(sol_units, 2, c)); normalised: $(status(sol_normalised)), $(iterations(sol_normalised)) it." # hide
@assert successful(sol_normalised) && iterations(sol_normalised) < 20 diag # hide
@assert abs(energy(sol_normalised, 1, 1) - energy(sol_normalised, 2, 1)) < 1e-6 diag # hide
@assert energy(sol_units, 2, c) > 100 * energy(sol_normalised, 2, 1) diag  # hide
nothing # hide
```

In the normalised problem, both pendulums have the same energy. In the problem in units, the
second one spends far more: it turns several times before reaching ``\pi``. Its share of the
cost in these units is ``10^{-12}`` times its energy. Whether the solver reports success on the
problem in units depends on the machine: it does on some, and stops on another status on
others; the status above is the one of the machine that built this page. The normalised
problem converges in a few iterations.

::: details Code of the figure

```@example tips
ts_units = time_grid(sol_units)
ts_normalised = time_grid(sol_normalised)
plt_norm = plot(ts_normalised, [z[3] for z in state(sol_normalised).(ts_normalised)];
                label="normalised", xlabel="t", ylabel="θ₂", size=(600, 300),
                legend=:topright)
plot!(plt_norm, ts_units, [x[3] / c for x in state(sol_units).(ts_units)];
      label="in units, q₂ / c")
nothing # hide
```

:::

```@example tips
plt_norm # hide
```

The solution of the normalised problem gives the one in units back: ``q_i = s_i\, \theta_i``
and ``u_i = s_i\, w_i``, with ``s_1 = 10^6`` and ``s_2 = 10^{-6}``.

## [A square root in the dynamics: a smooth version](@id solve-tips-smooth-sqrt)

!!! tip "Replace √x by a smooth version, defined for every x"
    ``\sqrt{x}`` is not defined for ``x < 0``, and its derivative is infinite at ``x = 0``. The
    solver evaluates the dynamics at the initial guess and at its iterates, which may leave the
    domain even when the solution stays inside. Replace ``\sqrt{x}`` by
    ``\sqrt[4]{x^2 + \varepsilon^2}``, close to ``\sqrt{|x|}``, smooth, and defined everywhere.

Take a tank that empties through a hole, ``\dot x = -\sqrt{x} + u``, filled at a rate
``0 \le u \le 1``, with a level ``x \ge 0`` that goes from ``1`` to ``1/2`` in time 3, with the
least ``\int_0^3 u(t)^2\,\mathrm{d}t``:

```@example tips
tank_sqrt = @def begin
    t ∈ [0, 3], time
    x ∈ R, state
    u ∈ R, control
    0 ≤ u(t) ≤ 1
    x(t) ≥ 0
    x(0) == 1
    x(3) == 0.5
    ẋ(t) == -sqrt(x(t)) + u(t)
    ∫(u(t)^2) → min
end
nothing # hide
```

From the default guess, it converges. From a guess with a negative level, the evaluation of
the dynamics fails before the first iteration:

```@repl tips
sol_sqrt = solve(tank_sqrt; display=false);
successful(sol_sqrt), objective(sol_sqrt)
try solve(tank_sqrt; init=(state=-0.1,), display=false) catch err; err end
```

The smooth version, as written in the [Kepler example](https://control-toolbox.org/Kepler.jl/stable/):

```@example tips
asqrt(x; ε=1e-9) = sqrt(sqrt(x^2 + ε^2))

tank_asqrt = @def begin
    t ∈ [0, 3], time
    x ∈ R, state
    u ∈ R, control
    0 ≤ u(t) ≤ 1
    x(t) ≥ 0
    x(0) == 1
    x(3) == 0.5
    ẋ(t) == -asqrt(x(t)) + u(t)
    ∫(u(t)^2) → min
end
nothing # hide
```

From the same guess, it converges, to the cost of the problem with ``\sqrt{x}``:

```@repl tips
sol_asqrt = solve(tank_asqrt; init=(state=-0.1,), display=false);
successful(sol_asqrt), objective(sol_asqrt)
```

```@example tips
@assert successful(sol_sqrt) && successful(sol_asqrt)                     # hide
@assert abs(objective(sol_asqrt) - objective(sol_sqrt)) < 1e-6            # hide
@assert minimum(state(sol_sqrt).(time_grid(sol_sqrt))) > 0.1              # hide
err_sqrt = try solve(tank_sqrt; init=(state=-0.1,), display=false); nothing catch e; e end # hide
@assert err_sqrt isa DomainError                                          # hide
nothing # hide
```

The infinite derivative at ``0`` is a problem of its own. Without the bound ``x \ge 0`` and
from the guess ``x = 0``, the Jacobian of the problem with ``\sqrt{x}`` contains an infinite
value: MadNLP stops with the status `INVALID_NUMBER_JACOBIAN`, and Ipopt crashed the Julia
process in our tests (segmentation fault in MUMPS, with Ipopt 3.14.19, MUMPS 5.9.1 and
NLPModelsIpopt 0.11.4). These cases are not run on this page. With `asqrt`, both solvers
converge from this guess.

The two functions differ by ``\sqrt{\varepsilon} \approx 3 \cdot 10^{-5}`` at ``x = 0``, and
by less than ``\varepsilon^2 / (4 x^{3/2})`` for ``x > 0``. On this problem the level stays
above ``0.1``, and the two costs agree to ``10^{-6}``.
