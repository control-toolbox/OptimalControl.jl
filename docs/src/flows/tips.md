# [Tips](@id flows-tips)

Short advice on the indirect method. Each tip names a symptom, gives the fix, and shows it on
a problem; the code that is not the point of the tip is folded.

The direct solution gives the initial guess of the shooting. The documentation already shows
how to read it:

- the **initial costate**, `costate(sol)(t0)`, or the multiplier of the initial condition, and
  a **switching time**, where the switching function changes sign: see
  [Where the initial guess comes from](@ref flows-shooting-initial-guess);
- a **singular arc**, where the switching function stays close to zero: see the
  [turnpike example](@ref examples-turnpike);
- a **boundary arc**, where the dual of the state constraint is positive: see the
  [state constraint example](@ref examples-state-constraint-first-order).

The examples use Ipopt for the direct method, `OrdinaryDiffEqTsit5` to integrate the flows and
`NonlinearSolve` for the shooting:

```@example tips
using OptimalControl
using NLPModelsIpopt
using OrdinaryDiffEqTsit5
using NonlinearSolve
using Printf
using LinearAlgebra: norm
using Plots
nothing # hide
```

## [A singular arc: a threshold relative to the switching function](@id flows-tips-singular-threshold)

!!! tip "Detect a singular arc with a threshold relative to max |φ|"
    The singular arc is where the switching function ``\varphi`` of the direct solution stays
    close to zero. An absolute threshold, ``|\varphi(t)| \le \eta``, depends on the scale of
    the costate, which the scale of the cost sets. A threshold relative to the largest value of
    ``|\varphi|`` on the grid does not.

Take the Goddard problem with a speed limit, as in the
[Goddard tutorial](@extref Tutorials tutorial-goddard): a rocket maximises its final altitude,
and its extremal is a bang arc, a singular arc, a boundary arc on the speed limit, and an off
arc. Multiply its cost by ``k > 0``: the solution does not change, and the costate is
multiplied by ``k``.

::: details The problem, with its cost multiplied by k

```@example tips
const t0, r0, v0, m0, vmax, mf = 0, 1, 0, 1, 0.1, 0.6
const Cd, Tmax, β, b = 310, 3.5, 500, 2
const x0 = [r0, v0, m0]

function F0(x)
    r, v, m = x
    D = Cd * v^2 * exp(-β * (r - 1))
    return [v, -D / m - 1 / r^2, 0]
end
F1(x) = [0, Tmax / x[3], -b * Tmax]

function goddard(k)
    return @def begin
        tf ∈ R, variable
        t ∈ [t0, tf], time
        x = (r, v, m) ∈ R³, state
        u ∈ R, control
        x(t0) == [r0, v0, m0]
        m(tf) == mf
        0 ≤ u(t) ≤ 1
        r(t) ≥ r0
        0 ≤ v(t) ≤ vmax
        ẋ(t) == F0(x(t)) + u(t) * F1(x(t))
        -k * r(tf) → min
    end
end
nothing # hide
```

:::

::: details The four flows and the shooting function, as in the Goddard tutorial

The controls of the singular and boundary arcs, and the multiplier of the speed limit, come
from the Hamiltonian lifts ``H_0``, ``H_1`` of ``F_0``, ``F_1`` and their Poisson brackets
(see [The `@Lie` macro](@ref geometry-lie-macro)):

```@example tips
H0 = Lift(F0)
H1 = Lift(F1)
H01 = @Lie {H0, H1}
H001 = @Lie {H0, H01}
H101 = @Lie {H1, H01}
u_singular(x, p) = -H001(x, p) / H101(x, p)

g(x) = vmax - x[2]              # the speed limit, g ≥ 0
F0g, F1g = ad(F0, g), ad(F1, g)
u_boundary(x) = -F0g(x) / F1g(x)
μ(x, p) = H01(x, p) / F1g(x)

function shooting_function(k)
    ocp = goddard(k)
    f_bang = Flow(ocp, (x, p, tf) -> 1)
    f_singular = Flow(ocp, (x, p, tf) -> u_singular(x, p))
    f_boundary = Flow(ocp, (x, p, tf) -> u_boundary(x);
                      multipliers=((x, u, tf) -> g(x)) => ((x, p, tf) -> μ(x, p)))
    f_off = Flow(ocp, (x, p, tf) -> 0)
    return function shoot!(s, ξ, _)
        p0, t1, t2, t3, tf = ξ[1:3], ξ[4], ξ[5], ξ[6], ξ[7]
        x1, p1 = f_bang(t0, x0, p0, t1; variable=tf, unsafe=true)
        x2, p2 = f_singular(t1, x1, p1, t2; variable=tf, unsafe=true)
        x3, p3 = f_boundary(t2, x2, p2, t3; variable=tf, unsafe=true)
        xf, pf = f_off(t3, x3, p3, tf; variable=tf, unsafe=true)
        s[1] = xf[3] - mf             # final mass
        s[2:3] = pf[1:2] - [k, 0]     # transversality: r(tf) maximised with weight k, v(tf) free
        s[4] = H1(x1, p1)             # entry of the singular arc: H₁ = 0
        s[5] = H01(x1, p1)            #                            and H₀₁ = 0
        s[6] = g(x2)                  # entry of the boundary arc
        s[7] = H0(xf, pf)             # free final time
        return nothing
    end
end
nothing # hide
```

:::

Solve with ``k = 100`` by the direct method, and compute the switching function
``\varphi = H_1`` on the grid:

```@repl tips
k = 100;
sol_d = solve(goddard(k); display=false);
tg = time_grid(sol_d); x_d = state(sol_d); p_d = costate(sol_d);
φ = [H1(x_d(t), p_d(t)) for t in tg];
maximum(abs, φ)
```

The absolute threshold ``|\varphi| \le 10^{-3}``, as in the tutorial, finds no point of the
grid, and the guess cannot be built:

```@repl tips
count(abs.(φ) .≤ 1e-3)
```

A threshold relative to ``\max |\varphi|`` finds the singular arc. The boundary arc is read on
the constraint ``g``, which does not depend on the costate:

```@repl tips
η = 1e-3 * maximum(abs, φ);
t1 = minimum(tg[abs.(φ) .≤ η])
on_boundary = tg[0 .≤ g.(x_d.(tg)) .≤ 1e-3];
t2, t3 = minimum(on_boundary), maximum(on_boundary)
```

From this guess, the shooting converges:

```@repl tips
ξ_guess = [p_d(t0); t1; t2; t3; variable(sol_d)];
shoot! = shooting_function(k);
sol_s = NonlinearSolve.solve(NonlinearProblem(shoot!, ξ_guess); abstol=1e-10, reltol=1e-10);
sol_s.retcode
sol_s.u[4:7]   # t1, t2, t3, tf
```

```@example tips
@assert successful(sol_d)                                                 # hide
@assert count(abs.(φ) .≤ 1e-3) == 0                                       # hide
@assert sol_s.retcode == NonlinearSolve.ReturnCode.Success               # hide
@assert isapprox(sol_s.u[4:7], [0.02351, 0.05974, 0.10157, 0.20205]; atol=1e-4) # hide
nothing # hide
```

With the cost multiplied by ``k = 0.01`` instead, the absolute threshold finds points, but the
arc it detects starts too early; the relative one gives the same entry time for ``k = 0.01``,
``1`` and ``100``:

```@example tips
function entry_times(k)
    sol = solve(goddard(k); display=false)
    tg = time_grid(sol)
    φ = [H1(state(sol)(t), costate(sol)(t)) for t in tg]
    absolute = tg[abs.(φ) .≤ 1e-3]
    relative = tg[abs.(φ) .≤ 1e-3 * maximum(abs, φ)]
    return (k=k, absolute=isempty(absolute) ? nothing : minimum(absolute),
            relative=minimum(relative))
end
entries = [entry_times(k) for k in (0.01, 1, 100)]
for e in entries                                                          # hide
    println(e)                                                            # hide
end                                                                       # hide
@assert entries[1].absolute < 0.01                                        # hide
@assert entries[3].absolute === nothing                                   # hide
@assert all(abs(e.relative - entries[2].relative) < 1e-3 for e in entries) # hide
nothing # hide
```

The exact entry time is ``t_1 \approx 0.0235``. On this problem, the shooting converges from
the guesses of both thresholds when they exist; the absolute one fails only when it detects no
point.

## [The dual of a box constraint: divide by the time step](@id flows-tips-box-dual)

!!! tip "Divide the dual of a box constraint by the time step"
    To compare the dual of a state constraint given by the direct method with the multiplier
    ``\mu`` of the maximum principle, as for the guess of a boundary arc, mind its form. The
    dual of a **path** constraint estimates ``\mu``. The dual of a **box** constraint, a bound
    on one component, estimates ``\mu\, h``, with ``h`` the time step: divide it by ``h``.

!!! note "A temporary difference"
    The duals of box constraints are not divided by the time step for now:
    [CTDirect.jl#639](https://github.com/control-toolbox/CTDirect.jl/issues/639). Once it is
    fixed, both forms give ``\mu``, and this tip no longer applies.

Take the wagon of the [state constraint example](@ref examples-state-constraint-first-order),
with the speed limit ``v(t) \le v_{\max} = 1.2``: on the boundary arc ``[1/4, 3/4]``, the
multiplier is ``\mu = 38.4``. Write the limit as a box, ``v(t) \le v_{\max}``, or as a path
constraint, ``v(t) - v_{\max} \le 0``:

```@example tips
v_max = 1.2
wagon_box = @def begin
    t ∈ [0, 1], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    v(t) ≤ v_max, (v_con)
    x(0) == [-1, 0]
    x(1) == [0, 0]
    ẋ(t) == [v(t), u(t)]
    0.5∫(u(t)^2) → min
end

wagon_path = @def begin
    t ∈ [0, 1], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    v(t) - v_max ≤ 0, (v_con)
    x(0) == [-1, 0]
    x(1) == [0, 0]
    ẋ(t) == [v(t), u(t)]
    0.5∫(u(t)^2) → min
end
nothing # hide
```

```@repl tips
dim_state_constraints_box(wagon_box), dim_path_constraints_nl(wagon_path)
```

Read the dual of `v_con` in the middle of the arc, ``t = 1/2``, on grids of ``N`` steps,
``h = 1/N``:

```@example tips
duals = map((25, 50, 100, 200)) do N
    y_box = dual(solve(wagon_box; grid_size=N, display=false), wagon_box, :v_con)
    y_path = dual(solve(wagon_path; grid_size=N, display=false), wagon_path, :v_con)
    (N=N, box=y_box(0.5), box_over_h=N * y_box(0.5), path=y_path(0.5))
end
println("    N    box dual   box dual / h   path dual")
for d in duals
    @printf("%5d  %9.4f  %13.4f  %10.4f\n", d.N, d.box, d.box_over_h, d.path)
end
```

```@example tips
@assert all(abs(d.box_over_h - d.path) < 1e-3 for d in duals)            # hide
@assert all(abs(d.path - 38.4) < 1 for d in duals)                        # hide
@assert abs(duals[end].path - 38.4) < 0.05                                # hide
@assert duals[end].box < duals[1].box / 4                                 # hide
nothing # hide
```

The dual of the box goes to zero as the grid is refined, like ``\mu\, h``. Divided by ``h``,
it equals the dual of the path constraint, and both tend to ``\mu = 38.4``. The two forms
appear in the documentation: [Constrained arcs](@ref flows-constrained-arcs) writes a path
constraint, ``x(t) - l_b \ge 0``, and compares its dual with the multiplier of the flow
directly; the [state constraint example](@ref examples-state-constraint-first-order) writes a
box and divides its dual by ``h``. See [Solution object](@ref results-solution) for the duals
and their sign.

## [Shooting unknowns of different sizes: normalise them](@id flows-tips-normalise-shooting)

!!! tip "Normalise the unknowns and the equations of the shooting function"
    When the unknowns of a shooting function, or its equations, differ by orders of magnitude,
    the solver may stop before the requested tolerance, even near the solution. Change the
    unknowns, and scale the equations, so that each is of order 1, or set the tolerances to the
    size of each equation.

Take the Goddard problem of the first tip, with its cost multiplied by ``k = 10^6``: the
initial costate is of order ``10^6``, the times of order ``10^{-2}`` to ``10^{-1}``, and the
transversality conditions and the conditions on ``H_1``, ``H_{01}`` and ``H_0`` are linear in
the costate, so of order ``10^6`` too.

::: details The guess from the direct solution, as in the first tip

```@example tips
function shooting_guess(sol)
    tg = time_grid(sol); x_d = state(sol); p_d = costate(sol)
    φ = [H1(x_d(t), p_d(t)) for t in tg]
    t13 = tg[abs.(φ) .≤ 1e-3 * maximum(abs, φ)]
    on_boundary = tg[0 .≤ g.(x_d.(tg)) .≤ 1e-3]
    return [p_d(t0); minimum(t13); minimum(on_boundary); maximum(on_boundary); variable(sol)]
end
nothing # hide
```

:::

From the guess of the direct solution, Newton's method stops at 50 iterations, without reaching
the tolerance:

```@repl tips
k = 1e6;
ξ_big = shooting_guess(solve(goddard(k); display=false));
shoot_big! = shooting_function(k);
sol_big = NonlinearSolve.solve(NonlinearProblem(shoot_big!, ξ_big), NewtonRaphson();
                               abstol=1e-10, reltol=1e-10, maxiters=50);
sol_big.retcode
s = zeros(7); shoot_big!(s, sol_big.u, nothing); norm(s)
sol_big.u[4:7]   # t1, t2, t3, tf
```

The times are right, but the residual stays far above the tolerance: on quantities of order
``10^6``, the relative precision of the floating-point numbers, about ``2 \cdot 10^{-16}``, is
an absolute precision of about ``2 \cdot 10^{-10}``, the size of the tolerance asked for. The
residual cannot be computed more precisely than that.

Normalise: take ``\tilde p_0 = p_0 / k`` as unknown, and divide by ``k`` the equations that are
linear in the costate:

```@example tips
function normalised(shoot!, k)
    return function (s, ξ, _)
        shoot!(s, [k * ξ[1:3]; ξ[4:7]], nothing)
        s[2:5] ./= k   # transversality, H₁ and H₀₁: linear in the costate
        s[7] /= k      # H₀: linear in the costate
        return nothing
    end
end
nothing # hide
```

```@repl tips
shoot_norm! = normalised(shoot_big!, k);
ξ_norm = [ξ_big[1:3] / k; ξ_big[4:7]];
sol_norm = NonlinearSolve.solve(NonlinearProblem(shoot_norm!, ξ_norm), NewtonRaphson();
                                abstol=1e-10, reltol=1e-10, maxiters=50);
sol_norm.retcode, sol_norm.stats.nsteps
sol_norm.u[4:7]   # t1, t2, t3, tf
```

```@example tips
@assert sol_big.retcode != NonlinearSolve.ReturnCode.Success                    # hide
@assert isapprox(sol_big.u[4:7], [0.02351, 0.05974, 0.10157, 0.20205]; atol=1e-4) # hide
@assert norm(s) > 1e-9                                                          # hide
@assert sol_norm.retcode == NonlinearSolve.ReturnCode.Success                   # hide
@assert sol_norm.stats.nsteps < 10                                              # hide
@assert isapprox(sol_norm.u[4:7], [0.02351, 0.05974, 0.10157, 0.20205]; atol=1e-4) # hide
nothing # hide
```

The initial costate of the problem is ``k\, \tilde p_0``. In exact arithmetic, Newton's method
is invariant under such changes: with ``\xi = D \tilde\xi`` and the equations multiplied by a
constant invertible matrix, its iterates correspond one to one. What the normalisation changes
is what is not invariant: the stopping test, here an absolute tolerance on the residual, the
rounding errors, and the globalisation of a solver (the radius of a trust region, measured on
the unknowns, and the decrease of the residual, measured on the equations). In the language of
linear algebra, scaling the equations is a left preconditioning, and changing the unknowns a
right one.

Here the costate scales with the cost; in a problem in physical units, the sizes of the state,
of the costate and of the times come from the units, and the same change of unknowns applies.
See also the tip [Normalise](@ref solve-tips-normalise) of the direct method.

## [A long horizon: shoot from the middle](@id flows-tips-shoot-middle)

!!! tip "On a turnpike problem, take the point at the middle of the horizon as unknown"
    On a long horizon, the extremal of a turnpike problem stays near a stationary point in the
    middle, and the shooting from the initial time integrates an unstable dynamics: an error on
    the initial costate grows with the horizon. Take the state and the costate at the middle as
    unknowns, integrate backward to the initial time and forward to the final time, and start
    from the stationary point.

Take the turnpike problem of Trélat and Zuazua[^TZ], on the horizon ``T = 20``:

```@example tips
y_start, y_end = [1.0, 1.0], [3.0, 0.0]
horizon = 20
turnpike = @def begin
    t ∈ [0, horizon], time
    y = (y₁, y₂) ∈ R², state
    u ∈ R, control
    y(0) == y_start
    y(horizon) == y_end
    ẏ(t) == [y₂(t), 1 - y₁(t) + y₂(t)^3 + u(t)]
    ∫((y₁(t) - 1)^2 + (y₂(t) - 1)^2 + (u(t) - 2)^2) → min
end
nothing # hide
```

With the conventions of [Notation and conventions](@ref modelling-formulation-conventions), the
maximising control is ``u = 2 + p_2/2``. The stationary point minimises the cost among the
equilibria, ``y_2 = 0`` and ``u = y_1 - 1``: ``\bar y = (2, 0)``, ``\bar u = 1``, and the adjoint
equation at rest gives ``\bar p = (-2, -2)``.

```@example tips
f_turnpike = Flow(turnpike, (y, p) -> 2 + p[2] / 2)
y_static, p_static = [2.0, 0.0], [-2.0, -2.0]
nothing # hide
```

The simple shooting, from the initial time, fails from the stationary costate and from the
costate of the direct solution: along the iterations, the integration of the extremal from
``t = 0`` blows up, and the integrator stops with a warning (the warnings are hidden on this
page).

```@example tips
Base.CoreLogging.disable_logging(Base.CoreLogging.Warn) # hide
nothing # hide
```

```@repl tips
simple!(s, p0, _) = (s[:] = f_turnpike(0, y_start, p0, horizon; unsafe=true)[1] - y_end; nothing);
sol_direct = solve(turnpike; display=false);
shoot_simple(guess) = NonlinearSolve.solve(NonlinearProblem(simple!, guess);
                                           abstol=1e-10, reltol=1e-10, maxiters=50);
s2 = zeros(2);
simple!(s2, shoot_simple(p_static).u, nothing); norm(s2)
simple!(s2, shoot_simple(costate(sol_direct)(0)).u, nothing); norm(s2)
```

From the middle, the unknowns are the state and the costate at ``T/2``, and the conditions are
the initial and final states:

```@repl tips
function middle!(s, ξ, _)
    ym, pm = ξ[1:2], ξ[3:4]
    s[1:2] = f_turnpike(horizon / 2, ym, pm, 0; unsafe=true)[1] - y_start
    s[3:4] = f_turnpike(horizon / 2, ym, pm, horizon; unsafe=true)[1] - y_end
    return nothing
end;
sol_middle = NonlinearSolve.solve(NonlinearProblem(middle!, [y_static; p_static]);
                                  abstol=1e-10, reltol=1e-10);
sol_middle.retcode
s4 = zeros(4); middle!(s4, sol_middle.u, nothing); norm(s4)
sol_middle.u   # state and costate at T/2
```

```@example tips
simple!(s2, shoot_simple(p_static).u, nothing)                            # hide
@assert norm(s2) > 1                                                      # hide
simple!(s2, shoot_simple(costate(sol_direct)(0)).u, nothing)              # hide
@assert norm(s2) > 1                                                      # hide
@assert sol_middle.retcode == NonlinearSolve.ReturnCode.Success           # hide
@assert norm(s4) < 1e-8                                                   # hide
@assert norm(sol_middle.u - [y_static; p_static]) < 0.05                  # hide
Base.CoreLogging.disable_logging(Base.CoreLogging.BelowMinLevel)          # hide
nothing # hide
```

At the middle, the extremal is close to the stationary point, which is why it is a good guess.
On this problem, the shooting from the middle converges for ``T = 5``, ``10`` and ``20``; for
``T = 40``, from the same guess, it stops at a residual of about ``10^{-8}``.

[^TZ]: E. Trélat, E. Zuazua, *The turnpike property in finite-dimensional nonlinear optimal control*, J. Differential Equations, 258 (2015), no. 1, 81–114.

## [A family of problems: regularise, then watch the structure appear](@id flows-tips-continuation)

!!! tip "Start from a strong regularisation and decrease it"
    The shooting needs the structure of the solution: its bang, singular and boundary arcs. To
    find it, regularise the problem with a parameter, take the parameter large enough for the
    problem to be smooth and the shooting to converge from a crude guess, then decrease it, each
    shooting started from the previous solution. The structure appears along the family of
    solutions.

Take ``\dot x = -x + u``, from ``x(0) = 0`` to ``x(2) = 1 - \mathrm{e}^{-1}``, with the L¹ cost
``\int_0^2 |u(t)|\,\mathrm{d}t`` and ``|u| \le 1``. The optimal control is ``u = 0`` on
``[0, 1]`` and ``u = 1`` on ``[1, 2]``, and the costate is ``p(t) = p_0\, \mathrm{e}^t`` with
``|p(1)| = 1``: ``p_0 = \mathrm{e}^{-1}``. Regularise the cost with a logarithmic barrier of
weight ``\varepsilon``, which keeps ``|u| < 1`` and makes the maximising control a smooth
function of the costate:

```@example tips
x_start, x_target = 0, 1 - exp(-1)
l1 = @def begin
    ε ∈ R, variable
    t ∈ [0, 2], time
    x ∈ R, state
    u ∈ R, control
    x(0) == x_start
    x(2) == x_target
    ẋ(t) == -x(t) + u(t)
    ∫(abs(u(t)) - ε * (log(abs(u(t))) + log(max(1 - abs(u(t)), 1e-8)))) → min
end

function u_barrier(x, p, ε)          # the maximising control, for ε > 0
    ψ = abs(p) - 1
    u = -2ε / (ψ - 2ε - sqrt(ψ^2 + 4ε^2))
    return p < 0 ? -u : u
end

f_l1 = Flow(l1, u_barrier)
shoot_l1!(s, ξ, ε) = (s[1] = f_l1(0, x_start, ξ[1], 2; variable=ε)[1] - x_target; nothing)
nothing # hide
```

Start at ``\varepsilon = 1`` from ``p_0 = 0``, and decrease ``\varepsilon`` to ``10^{-4}``,
each shooting started from the previous solution:

```@example tips
εs = 10 .^ range(0, -4; length=13)
p0s, steps = Float64[], Int[]
let guess = 0.0
    for ε in εs
        sol = NonlinearSolve.solve(NonlinearProblem(shoot_l1!, [guess], ε),
                                   NewtonRaphson(; autodiff=AutoFiniteDiff());
                                   abstol=1e-10, reltol=1e-10)
        @assert sol.retcode == NonlinearSolve.ReturnCode.Success # hide
        guess = sol.u[1]
        push!(p0s, guess); push!(steps, sol.stats.nsteps)
    end
end
println("      ε          p0      Newton iterations")
for (ε, p0, n) in zip(εs, p0s, steps)
    @printf("%10.2e  %10.6f  %4d\n", ε, p0, n)
end
```

Since ``\dot p = p``, the costate is ``p_0\,\mathrm{e}^t`` for every ``\varepsilon``, and the
control is ``u_\varepsilon(t) = u(x(t), p_0\,\mathrm{e}^t, \varepsilon)``; it does not depend on
``x``.

::: details Code of the figure

```@example tips
ts = range(0, 2; length=401)
plt_u = plot(; xlabel="t", ylabel="u", title="controls", legend=:topleft)
for i in (1, 4, 7, 13)       # ε = 1, 10⁻¹, 10⁻², 10⁻⁴
    plot!(plt_u, ts, [u_barrier(0, p0s[i] * exp(t), εs[i]) for t in ts];
          label=@sprintf("ε = %.0e", εs[i]))
end
plot!(plt_u, ts, [t < 1 ? 0.0 : 1.0 for t in ts]; label="L¹", color=:black, linestyle=:dash)
errs = abs.(p0s .- exp(-1))
plt_err = plot(εs, errs; xscale=:log10, yscale=:log10, xflip=true, marker=:circle,
               label="|p₀(ε) − e⁻¹|", xlabel="ε", title="error on p₀", legend=:topright)
plot!(plt_err, εs, εs; label="ε", color=:black, linestyle=:dash)
plt_cont = plot(plt_u, plt_err; layout=(1, 2), size=(800, 320), margin=10Plots.px)
nothing # hide
```

:::

```@example tips
plt_cont # hide
```

```@example tips
uε(t) = u_barrier(0, p0s[end] * exp(t), εs[end])                                   # hide
@assert uε(0.5) < 1e-3 && uε(1.5) > 1 - 1e-3                                       # hide
@assert 0.05 < u_barrier(0, p0s[1], εs[1]) && u_barrier(0, p0s[1] * exp(2), εs[1]) < 0.95 # hide
@assert abs(p0s[end] - exp(-1)) < 1e-4                                             # hide
@assert all(0.08 < errs[i + 3] / errs[i] < 0.12 for i in 7:10)                    # hide
nothing # hide
```

At ``\varepsilon = 1``, the control is smooth and stays away from ``0`` and ``1``; as
``\varepsilon`` decreases, it tends to the L¹ control, ``0`` then ``1`` with the switch at
``t = 1``. The error on ``p_0`` is of order ``\varepsilon``: from ``\varepsilon = 10^{-2}``
on, it is divided by 10 when ``\varepsilon`` is. A regularisation of the cost, as in the tip
[Oscillations along a singular arc](@ref solve-tips-regularisation), is another way to embed a
problem in a family.

This is the simplest continuation: a fixed sequence of parameters, and the previous solution as
the guess. It can be improved in several ways:
- a predictor, which extrapolates the guess from the previous solutions, along the tangent to
  the curve of solutions, rather than taking the last one;
- a step adapted to the shooting: smaller after a failure, larger after a fast convergence;
- a pseudo-arclength continuation, as in BifurcationKit.jl, which follows the curve of solutions
  beyond its turning points, where a continuation in the parameter stops.

!!! note "Finite differences for the Jacobian"
    The shootings above use `NewtonRaphson(; autodiff=AutoFiniteDiff())`. With ForwardDiff,
    the default of `NonlinearSolve`, the first shooting through a flow fails with "Cannot
    determine ordering of Dual tags" when it is the first use of ForwardDiff in the session,
    for instance in a script without a direct solve before
    ([CTBase.jl#680](https://github.com/control-toolbox/CTBase.jl/issues/680)).
