# [Tips](@id solve-tips)

Short advice on solving with a direct method. Each tip names a symptom, gives the fix in a few
lines, shows its effect on a small problem, and links to a page that goes further. The code of
each figure is folded under it.

The examples use Ipopt as NLP solver, loaded with `NLPModelsIpopt`, and `Plots` for the figures:

```@example tips
using OptimalControl
using NLPModelsIpopt
using Plots
nothing # hide
```

## [An L¹ cost: split the control](@id solve-tips-l1)

!!! tip "Write ``u = u^+ - u^-`` with ``u^\pm \ge 0``"
    A cost ``\int |u(t)|\,\mathrm{d}t`` is not differentiable at ``u = 0``, and the solver may
    fail to converge. Replace the control by two nonnegative controls, ``u^+`` and ``u^-``,
    and the cost by ``\int (u^+(t) + u^-(t))\,\mathrm{d}t``: the problem is smooth again.

Take ``\dot x = -x + u``, ``|u| \le 1``, from ``x(0) = -1`` to ``x(1) = 0``, and minimise the
L¹ norm of the control. Written with `abs`, Ipopt does not converge:

```@example tips
l1_abs = @def begin
    t ∈ [0, 1], time
    x ∈ R, state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    x(0) == -1
    x(1) == 0
    ẋ(t) == -x(t) + u(t)
    ∫(abs(u(t))) → min
end

sol_abs = solve(l1_abs; grid_size=50, display=false)
successful(sol_abs), objective(sol_abs)
```

Split the control into ``u^+ - u^-``. The bounds ``|u| \le 1`` become ``0 \le u^\pm \le 1``:

```@example tips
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
end

sol_split = solve(l1_split; grid_size=50, display=false)
successful(sol_split), objective(sol_split)
```

The optimal control is off, ``u = 0``, then ``u = 1`` from ``t_1 = \ln(\mathrm{e} - 1)`` on,
for a cost ``1 - t_1 \approx 0.4587``. The split problem converges to it in a few iterations; the
cost of the `abs` version is about 0.04 too high.

```@example tips
t1 = log(ℯ - 1)
J_l1 = 1 - t1
@assert !successful(sol_abs)                                              # hide
@assert successful(sol_split)                                             # hide
@assert abs(objective(sol_split) - J_l1) < 1e-4                           # hide
@assert objective(sol_abs) - J_l1 > 0.02                                  # hide
@assert iterations(sol_split) < 30 < iterations(sol_abs)                  # hide
(iterations(sol_abs), iterations(sol_split))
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

!!! tip "Add a small ``\varepsilon \int u(t)^2\,\mathrm{d}t`` to the cost"
    When the control enters the problem linearly, a singular arc is often solved with a control
    that oscillates from one grid point to the next. A small quadratic term in the control
    removes the oscillations, at the price of a small change of the problem.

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

```@example tips
variation(sol) = sum(abs, diff(control(sol).(time_grid(sol))))
J_turnpike = 3 / 16
@assert successful(sol_osc) && successful(sol_reg)                       # hide
@assert variation(sol_osc) > 4                                            # hide
@assert abs(variation(sol_reg) - 2) < 0.1                                 # hide
@assert abs(objective(sol_reg) - J_turnpike) < 5e-4                       # hide
(variation(sol_osc), variation(sol_reg))
```

```@example tips
(objective(sol_osc), objective(sol_reg), J_turnpike)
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
small, and check that the cost hardly moves when you divide it by 10. For the indirect resolution of the singular arc, see the
[turnpike example](@ref examples-turnpike) and [Singular control](@ref examples-singular-control).

## [Free final time: bound it below](@id solve-tips-free-final-time)

!!! tip "Add ``t_f \ge t_{\min} > 0``"
    With a free final time, the solver may try ``t_f \le 0``: the grid collapses or reverses,
    an integral cost can become negative, and the solve fails. A lower bound on ``t_f``,
    **away from 0**, prevents it. ``t_f \ge 0`` is not enough.

Take the double integrator from ``x(0) = (-1, 0)`` to ``x(t_f) = (0, 0)``, minimising
``t_f + \frac{1}{2} \int_0^{t_f} u(t)^2\,\mathrm{d}t``. For a fixed ``t_f``, the least energy
is ``6/t_f^3``, so the optimal final time minimises ``t_f + 6/t_f^3``: ``t_f^* = 18^{1/4}``.
Without a bound, the solve fails:

```@example tips
tf_free = @def begin
    tf ∈ R, variable
    t ∈ [0, tf], time
    x ∈ R², state
    u ∈ R, control
    x(0) == [-1, 0]
    x(tf) == [0, 0]
    ẋ(t) == [x₂(t), u(t)]
    tf + 0.5∫(u(t)^2) → min
end

sol_free = solve(tf_free; display=false)
successful(sol_free), variable(sol_free)
```

``t_f \ge 0`` does not help: ``t_f`` goes to 0, where reaching the target costs an infinite
energy. Bound it by a positive number instead, here ``t_f \ge 0.1``:

```@example tips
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
end

sol_bounded = solve(tf_bounded; display=false)
successful(sol_bounded), variable(sol_bounded), 18^(1 / 4)
```

```@example tips
tf_nonneg = @def begin                                                    # hide
    tf ∈ R, variable                                                      # hide
    t ∈ [0, tf], time                                                     # hide
    x ∈ R², state                                                         # hide
    u ∈ R, control                                                        # hide
    tf ≥ 0                                                                # hide
    x(0) == [-1, 0]                                                       # hide
    x(tf) == [0, 0]                                                       # hide
    ẋ(t) == [x₂(t), u(t)]                                                 # hide
    tf + 0.5∫(u(t)^2) → min                                               # hide
end                                                                       # hide
sol_nonneg = solve(tf_nonneg; display=false)                              # hide
@assert !successful(sol_free)                                             # hide
@assert !successful(sol_nonneg)                                           # hide
@assert !successful(solve(tf_free; init=(variable=1.0,), display=false))  # hide
@assert successful(sol_bounded)                                           # hide
@assert abs(variable(sol_bounded) - 18^(1 / 4)) < 1e-3                    # hide
nothing # hide
```

The bound is not active at the solution: it only keeps the iterates away from ``t_f \le 0``.
Choose it below any final time you expect. A guess on ``t_f``, with `init=(variable=1.0,)`,
helps too (see [Initial guess](@ref solve-initial-guess)), but on its own it does not save the
problem without a bound. Not every problem fails without the bound: the minimum-time problem of
the [gallery](@ref examples-double-integrator-time) has none and converges. The bound costs
nothing, so add it anyway. With a free initial time, bound ``t_f - t_0`` below the same way.
The [free-times tutorials](https://control-toolbox.org/Tutorials.jl/stable/tutorial-free-times-final.html)
write their problems with such bounds, for a free final time, a free initial time, or both.
