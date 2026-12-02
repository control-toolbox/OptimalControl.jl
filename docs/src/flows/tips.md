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
