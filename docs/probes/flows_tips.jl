# Page: flows/tips.md
# Claims: the tips of the page, checked every week against the versions of the day (see
# README.md). The page checks them too, with hidden `@assert`s, at each docs build.

include("common.jl")
using OptimalControl
using NLPModelsIpopt
using OrdinaryDiffEqTsit5
using NonlinearSolve

# --- A singular arc: a threshold relative to the switching function ----------------------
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
H0, H1 = Lift(F0), Lift(F1)
H01 = @Lie {H0, H1}
H001 = @Lie {H0, H01}
H101 = @Lie {H1, H01}
u_singular(x, p) = -H001(x, p) / H101(x, p)
g(x) = vmax - x[2]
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
        s[1] = xf[3] - mf
        s[2:3] = pf[1:2] - [k, 0]
        s[4] = H1(x1, p1)
        s[5] = H01(x1, p1)
        s[6] = g(x2)
        s[7] = H0(xf, pf)
        return nothing
    end
end
const exact = [0.02351, 0.05974, 0.10157, 0.20205]   # t1, t2, t3, tf

function detect(k)
    sol = solve(goddard(k); display=false)
    tg = time_grid(sol); x_d = state(sol); p_d = costate(sol)
    φ = [H1(x_d(t), p_d(t)) for t in tg]
    absolute = tg[abs.(φ) .≤ 1e-3]
    relative = tg[abs.(φ) .≤ 1e-3 * maximum(abs, φ)]
    on_boundary = tg[0 .≤ g.(x_d.(tg)) .≤ 1e-3]
    guess(t13) = [p_d(t0); minimum(t13); minimum(on_boundary); maximum(on_boundary); variable(sol)]
    return (; sol, absolute, relative, guess)
end
function shoots(k, ξ)
    s = NonlinearSolve.solve(NonlinearProblem(shooting_function(k), ξ); abstol=1e-10, reltol=1e-10)
    return s.retcode == NonlinearSolve.ReturnCode.Success && isapprox(s.u[4:7], exact; atol=1e-4)
end

d100, d1, d001 = detect(100), detect(1), detect(0.01)
check(successful(d100.sol), "Goddard k=100: the direct method converges")
check(isempty(d100.absolute), "Goddard k=100: |φ| ≤ 1e-3 finds no grid point")
check(shoots(100, d100.guess(d100.relative)), "Goddard k=100: from the relative threshold, the shooting converges")
check(minimum(d001.absolute) < 0.01, "Goddard k=0.01: the absolute threshold starts the arc before 0.01")
check(
    all(abs(minimum(d.relative) - minimum(d1.relative)) < 1e-3 for d in (d001, d100)),
    "Goddard: the relative threshold gives the same entry time for k = 0.01, 1, 100",
)
check(
    shoots(1, d1.guess(d1.absolute)) && shoots(0.01, d001.guess(d001.absolute)),
    "Goddard k=1, 0.01: from the absolute threshold too, the shooting converges",
)

# --- The dual of a box constraint: divide by the time step --------------------------------
# Known behaviour, CTDirect.jl#639: box duals are not divided by the time step. When it is
# fixed, "box dual / h ≈ path dual" fails: update the tip (it no longer applies).
v_max = 1.2
wagon(box) = box ? @def(begin
        t ∈ [0, 1], time
        x = (q, v) ∈ R², state
        u ∈ R, control
        v(t) ≤ v_max, (v_con)
        x(0) == [-1, 0]
        x(1) == [0, 0]
        ẋ(t) == [v(t), u(t)]
        0.5∫(u(t)^2) → min
    end) : @def(begin
        t ∈ [0, 1], time
        x = (q, v) ∈ R², state
        u ∈ R, control
        v(t) - v_max ≤ 0, (v_con)
        x(0) == [-1, 0]
        x(1) == [0, 0]
        ẋ(t) == [v(t), u(t)]
        0.5∫(u(t)^2) → min
    end)
check(
    dim_state_constraints_box(wagon(true)) == 1 && dim_path_constraints_nl(wagon(false)) == 1,
    "wagon: v ≤ v_max is a box, v - v_max ≤ 0 a path constraint",
)
y(box, N) = (o = wagon(box); dual(solve(o; grid_size=N, display=false), o, :v_con)(0.5))
for N in (50, 200)
    check(abs(N * y(true, N) - y(false, N)) < 1e-3, "wagon N=$N: box dual / h equals the path dual")
end
check(abs(y(false, 200) - 38.4) < 0.05, "wagon N=200: the path dual is close to μ = 38.4")
