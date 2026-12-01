# [Multi-phase flows](@id flows-multi-phase)

An optimal control is often made of several arcs: bang arcs, off arcs, singular or boundary
arcs, with possibly a jump of the costate at a junction. Each arc has its own flow, and the
flows are concatenated, at the switching times, into one flow.

```@example main
using OptimalControl
using OrdinaryDiffEqTsit5
using Plots
nothing # hide
```

## Concatenating two flows

`f1 * (t1, f2)` follows `f1` until `t1`, then `f2`. The result is itself a flow:

```@repl main
f1 = Flow(VectorField(x -> 0));   # ẋ = 0
f2 = Flow(VectorField(x -> 1));   # ẋ = 1
f = f1 * (1, f2);
f(0, 0.0, 2)   # constant until t = 1, then one unit of slope 1
```

More arcs are added the same way: `f1 * (t1, f2) * (t2, f3)`.

## [Jumps](@id flows-multi-phase-jumps)

A jump at the switching time is given between the time and the second flow. On a flow of the
state, `f1 * (t1, j, f2)` applies `x ← j(x)`, or `x ← x + j` when `j` is a vector:

```@repl main
fj = f1 * (1, x -> x + 10, f2);
fj(0, 0.0, 2)   # +10 at t = 1, then one unit of slope 1
```

```@example main
@assert f(0, 0.0, 2) ≈ 1 && fj(0, 0.0, 2) ≈ 11   # hide
nothing                                          # hide
```

On a Hamiltonian flow, the state and the costate are integrated together, and a jump can act
on either:

- `h1 * (t1, j_x, j_p, h2)` applies `j_x` to the state and `j_p` to the costate, each a
  function, a vector to add, or `nothing` for no jump;
- `h1 * (t1, j, h2)` with a **vector** `j` is a jump of the **costate**, `p ← p + j`: the
  state is continuous, as at the junctions of a boundary arc (see
  [Constrained arcs](@ref flows-constrained-arcs));
- `h1 * (t1, j, h2)` with a **function** `j` maps the pair, `(x, p) ← j(x, p)`.

On the extremal of the energy problem, a costate jump of $(10, 0)$ at $t = 1/2$ leaves the
state continuous and shifts $p_1$ from $12$ to $22$:

```@repl main
h = Flow(
    PseudoHamiltonian((x, p, u) -> p[1] * x[2] + p[2] * u - u^2 / 2),
    DynClosedLoop((x, p) -> p[2]),
);
h_jump = h * (0.5, [10, 0], h);
traj = h_jump((0, 1), [-1, 0], [12, 6]);
state(traj)(0.5 - 1e-9) ≈ state(traj)(0.5 + 1e-9)
costate(traj)(0.25)
costate(traj)(0.75)
```

```@example main
@assert costate(traj)(0.25) ≈ [12, 3] && costate(traj)(0.75)[1] ≈ 22   # hide
nothing                                                                 # hide
```

## Inspecting a concatenation

A concatenation is read with the same functions as the solution it returns (see
[The switching structure of the solution](@ref flows-multi-phase-switching)):
`switching_times(f)`, and `phase_labels(f)` for flows built with `label=`. `n_phases(f)`,
`phase_flows(f)` and `jumps(f)` give the rest:

```@example main
@show n_phases(f) switching_times(f) (phase_flows(f)[1] === f1) jumps(fj)
@assert n_phases(f) == 2 && switching_times(f) == [1] && phase_flows(f)[1] === f1   # hide
nothing # hide
```

## The point call returns the pair `(x, p)`

A concatenation is called like any flow: `f((t0, tf), x0, p0)` for the trajectory, and
`f(t0, x0, p0, tf)` for the final point, with `variable=` on a problem with a variable. On
Hamiltonian flows, the point call returns the pair `(x, p)`, as a single flow does: write
`xf, pf = f(t0, x0, p0, tf)`.

## Example: minimum time, bang–bang

Minimise $t_f$ for $\ddot q = u$, $u \in [-1, 1]$, from $(q, v) = (-1, 0)$ to $(0, 0)$.
With $p^0 = -1$, $H = p_1 v + p_2 u$ is maximised by $u = \operatorname{sign}(p_2)$. Here
$p_1$ is constant and $p_2 = p_2(0) - p_1 t$, so there is one switch, where $p_2$ vanishes.
By symmetry it happens at $t_f/2$, and the target gives $t_1 = 1$, $t_f = 2$. The
transversality condition $\mathbf{H}(t_f) = 1$ for the Mayer cost $t_f$ (see
[Notation and conventions](@ref modelling-formulation-conventions)), at $u = -1$ and
$v(t_f) = 0$, gives $p_2(t_f) = -1$, so $p(0) = (1, 1)$.

```@example main
ocp = @def begin
    tf ∈ R, variable
    t ∈ [0, tf], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    x(0) == [-1, 0]
    x(tf) == [0, 0]
    ẋ(t) == [v(t), u(t)]
    tf → min
end
nothing # hide
```

```@repl main
f_plus = Flow(ocp, (x, p, v) -> 1; label="u = +1");
f_minus = Flow(ocp, (x, p, v) -> -1; label="u = -1");
t1, tf = 1, 2;
f_bb = f_plus * (t1, f_minus);
xf, pf = f_bb(0, [-1, 0], [1, 1], tf; variable=tf)
```

The concatenation reaches the target, with $p(t_f) = (1, -1)$.

```@example main
@assert isapprox(xf, [0, 0]; atol=1e-8) && isapprox(pf, [1, -1]; atol=1e-8)   # hide
nothing                                                                       # hide
```

### [The switching structure of the solution](@id flows-multi-phase-switching)

`label=` names the phase a flow integrates, here `"u = +1"` and `"u = -1"`. It is accepted by
every `Flow` constructor, and the concatenation keeps the labels in order. The trajectory
call returns a solution that keeps the structure of the extremal: its switching times, the
labels of its phases, shown in its summary, and the values on both sides of each switch.

```@repl main
sol_bb = f_bb((0, tf), [-1, 0], [1, 1]; variable=tf)
```

```@repl main
switching_times(sol_bb)
phase_labels(sol_bb)
```

`left_limit(sol, :control, i)` and `right_limit(sol, :control, i)` give the values just before
and just after the `i`-th switch, for `:state`, `:costate` and `:control`. Here the control
jumps from $+1$ to $-1$, and the state and the costate are continuous:

```@repl main
left_limit(sol_bb, :control, 1)
right_limit(sol_bb, :control, 1)
left_limit(sol_bb, :state, 1)
right_limit(sol_bb, :state, 1)
```

```@example main
@assert has_switching(sol_bb) && switching_times(sol_bb) == [t1]                     # hide
@assert phase_labels(sol_bb) == ["u = +1", "u = -1"]                                 # hide
@assert left_limit(sol_bb, :control, 1) ≈ 1 && right_limit(sol_bb, :control, 1) ≈ -1  # hide
@assert isapprox(left_limit(sol_bb, :state, 1), [-0.5, 1]; atol=1e-8)                 # hide
@assert isapprox(right_limit(sol_bb, :state, 1), [-0.5, 1]; atol=1e-8)                # hide
@assert control(sol_bb)(t1) ≈ 1                                                       # hide
nothing                                                                               # hide
```

The limits are not read from the time grid. The left limit is the end of the phase that
finishes at the switch, and the right limit the start of the next phase, after its jump if
there is one. The control on each side is the law of that phase, evaluated there. The
functions of time of the solution are continuous on the left: `control(sol_bb)(1)` is the
value before the switch, $+1$.

The plot draws the switching times as vertical lines, and writes the labels of the phases on
the control (see [Plot with Plots](@ref results-plot-switching) for the keywords that change this):

```@example main
plot(sol_bb)
```

The structure is saved and loaded with the solution (see [Save & load](@ref results-save-load)).

### [The horizon of a call](@id flows-multi-phase-horizon)

`f_bb` switches at $t_1 = 1$, and this time is part of the flow: it does not move with the
horizon $[t_0, t_f]$ of a call. The horizon only decides which phases are integrated: those
it meets, each on its part of the horizon, `f_plus` before $t_1$ and `f_minus` after it. A
concatenation can therefore be called on any horizon, not only on the one of the extremal.

The calls below start from a point of the extremal and land on another one. Along it,
$p(t) = (1, 1 - t)$, and:

| $t$ | $0$ | $0.5$ | $1$ | $1.5$ | $2$ |
| :--- | :--- | :--- | :--- | :--- | :--- |
| $(q, v)(t)$ | $(-1, 0)$ | $(-0.875, 0.5)$ | $(-0.5, 1)$ | $(-0.125, 0.5)$ | $(0, 0)$ |
| $p(t)$ | $(1, 1)$ | $(1, 0.5)$ | $(1, 0)$ | $(1, -0.5)$ | $(1, -1)$ |

**Inside one phase.** The horizon $[0, 0.5]$ ends before the switch: only `f_plus` is
integrated.

```@repl main
x_a, p_a = f_bb(0, [-1, 0], [1, 1], 0.5; variable=tf);
x_a   # (q, v)(0.5)
p_a   # p(0.5)
```

**After the switch.** The horizon $[1.5, 2]$ starts after the switch: only `f_minus` is
integrated, from the values at $t = 1.5$.

```@repl main
x_b, p_b = f_bb(1.5, [-0.125, 0.5], [1, -0.5], tf; variable=tf);
x_b   # (q, v)(2), the target
p_b   # p(2)
```

**A bound at the switching time.** When the horizon starts or ends at $t_1$, the values
given or returned are those on the side of the horizon. `f_bb(t1, x, p, tf)` starts
`f_minus` from $(x, p)$, and `f_bb(0, x0, p0, t1)` returns the end of `f_plus`. A jump at
$t_1$ would not be applied: a jump is applied only at a switching time **strictly inside**
the horizon.

```@repl main
x_c, p_c = f_bb(t1, [-0.5, 1], [1, 0], tf; variable=tf);
x_c   # (q, v)(2): f_minus alone reaches the target
```

**Backward.** With $t_0 > t_f$, the phases are integrated in reverse order: `f_minus` from
$2$ down to $1$, then `f_plus` down to $0$. Called from the end of the extremal, the flow
goes back to its start:

```@repl main
x_d, p_d = f_bb(tf, [0, 0], [1, -1], 0; variable=tf);
x_d   # (q, v)(0)
p_d   # p(0)
```

**Jumps on a backward horizon.** A jump crossed backward is inverted, so that calling back
from the end still gives the start. A jump given as a vector is subtracted. On `h_jump`,
which adds $(10, 0)$ to the costate at $t = 0.5$ (see [Jumps](@ref flows-multi-phase-jumps)):

```@repl main
x_j, p_j = h_jump(0, [-1, 0], [12, 6], 1);
p_j            # p₁ = 12 + 10, after the jump
x_back, p_back = h_jump(1, x_j, p_j, 0);
p_back         # the jump is subtracted: back to (12, 6)
```

A jump given as a function has no known inverse: crossing it backward raises an
`IncorrectArgument`. The costate jumps of a boundary arc are vectors, so the flows of
[Constrained arcs](@ref flows-constrained-arcs) are integrated backward as well.

**The trajectory of a backward call.** It is returned **in increasing time**, whatever the
direction of integration. The solution is the same as the one of the forward call over the
same interval: same time grid, switching times, labels of the phases, and objective, the cost
of the arc.

```@repl main
sol_back = f_bb((tf, 0), [0, 0], [1, -1]; variable=tf);
time_grid(sol_back)[[1, end]]
switching_times(sol_back)
phase_labels(sol_back)
objective(sol_back)
```

```@example main
@assert isapprox(x_a, [-0.875, 0.5]; atol=1e-8) && isapprox(p_a, [1, 0.5]; atol=1e-8)   # hide
@assert isapprox(x_b, [0, 0]; atol=1e-8) && isapprox(p_b, [1, -1]; atol=1e-8)           # hide
@assert isapprox(x_c, [0, 0]; atol=1e-8) && isapprox(p_c, [1, -1]; atol=1e-8)           # hide
@assert isapprox(x_d, [-1, 0]; atol=1e-8) && isapprox(p_d, [1, 1]; atol=1e-8)           # hide
@assert isapprox(p_j, [22, -11]; atol=1e-8)                                             # hide
@assert isapprox(x_back, [-1, 0]; atol=1e-8) && isapprox(p_back, [12, 6]; atol=1e-8)    # hide
@assert time_grid(sol_back)[[1, end]] == [0, tf] && switching_times(sol_back) == [t1]   # hide
@assert phase_labels(sol_back) == ["u = +1", "u = -1"]                                 # hide
@assert isapprox(objective(sol_back), tf; atol=1e-8)                                   # hide
@assert isapprox(state(sol_back)(0.5), [-0.875, 0.5]; atol=1e-8)                      # hide
nothing                                                                                # hide
```

## Example: off arc, then bang

Minimise the $L^1$ norm of the control,
$\int_0^1 |u|$, for $\dot x = -x + u$, $u \in [-1, 1]$, from $x(0) = -1$ to $x(1) = 0$:

```@example main
t0, tf1 = 0, 1
x0, xf1 = -1, 0

ocp_l1 = @def begin
    t ∈ [t0, tf1], time
    x ∈ R, state
    u ∈ R, control
    x(t0) == x0
    x(tf1) == xf1
    -1 ≤ u(t) ≤ 1
    ẋ(t) == -x(t) + u(t)
    ∫(abs(u(t))) → min
end
nothing # hide
```

With $p^0 = -1$, $H = p(-x + u) - |u|$ is maximised by $u = 0$ when $|p| < 1$, and by
$u = \operatorname{sign}(p)$ when $|p| > 1$. Since $\dot p = p$, $p(t) = p_0 e^t$: the
control is $u = 0$ (off arc) until $p$ reaches $1$, at $t_1 = -\ln p_0$, then $u = 1$
(bang arc). Integrating $\dot x = -x$ then $\dot x = -x + 1$ and asking $x(1) = 0$ gives

```math
p_0 = \frac{1}{x_0 - (x_f - 1)e^{t_f}}, \qquad t_1 = -\ln p_0 .
```

```@repl main
p0 = 1 / (x0 - (xf1 - 1) * exp(tf1))
t1_l1 = -log(p0)
f_off = Flow(ocp_l1, (x, p) -> 0);    # off arc: u = 0
f_bang = Flow(ocp_l1, (x, p) -> 1);   # bang arc: u = 1
f_l1 = f_off * (t1_l1, f_bang);
sol_l1 = f_l1((t0, tf1), x0, p0);
state(sol_l1)(tf1)
objective(sol_l1)
```

The flow reaches $x(1) = 0$, and its cost is the length of the bang arc, $t_f - t_1$:

```@example main
@assert abs(state(sol_l1)(tf1)) < 1e-8                         # hide
@assert isapprox(objective(sol_l1), tf1 - t1_l1; atol=1e-6)     # hide
nothing                                                          # hide
```

```@example main
plot(sol_l1)
```

## See also

- [Constrained arcs](@ref flows-constrained-arcs): arcs on the boundary of a state
  constraint, with costate jumps at the junctions.
- [Shooting](@ref flows-shooting): solve for the switching times and the initial costate,
  instead of taking them from the analysis as here.
- [Time minimisation (bang–bang)](@ref examples-double-integrator-time): the bang–bang example
  in full.
