# Page: flows/tips.md
# Claims: the tips of the page, checked every week against the versions of the day (see
# README.md). The page checks them too, with hidden `@assert`s, at each docs build.

include("common.jl")
using OptimalControl
using NLPModelsIpopt
using OrdinaryDiffEqTsit5
using NonlinearSolve

# --- Known upstream bug, CTBase.jl#680 (must be the first ForwardDiff use of this file) ----
# The first NonlinearSolve shooting through a flow with ForwardDiff fails when it is the first
# use of ForwardDiff of the session: NonlinearSolve's tag was counted while precompiling, so it
# counts more than the inner tag of the flow (ForwardDiff.jl#714). When fixed, this check fails: drop the
# note "Finite differences for the Jacobian" of the continuation tip, and this check.
let
    ocp = @def begin
        t ∈ [0, 1], time
        x ∈ R, state
        u ∈ R, control
        x(0) == 0
        x(1) == 0.5
        ẋ(t) == -x(t) + u(t)
        0.5∫(u(t)^2) → min
    end
    f = Flow(ocp, (x, p) -> p)
    shoot!(s, ξ, _) = (s[1]=f(0, 0.0, ξ[1], 1)[1] - 0.5; nothing)
    attempt() =
        try
            NonlinearSolve.solve(NonlinearProblem(shoot!, [0.2])).retcode ==
            NonlinearSolve.ReturnCode.Success
        catch e
            if occursin("Cannot determine ordering of Dual tags", sprint(showerror, e))
                :tag_error
            else
                rethrow()
            end
        end
    check(
        attempt() === :tag_error,
        "CTBase.jl#680: the first ForwardDiff shooting of the session fails on the tag ordering",
    )
end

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
    f_boundary = Flow(
        ocp,
        (x, p, tf) -> u_boundary(x);
        multipliers=((x, u, tf) -> g(x)) => ((x, p, tf) -> μ(x, p)),
    )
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
    tg = time_grid(sol)
    x_d = state(sol)
    p_d = costate(sol)
    φ = [H1(x_d(t), p_d(t)) for t in tg]
    absolute = tg[abs.(φ) .≤ 1e-3]
    relative = tg[abs.(φ) .≤ 1e-3 * maximum(abs, φ)]
    on_boundary = tg[0 .≤ g.(x_d.(tg)) .≤ 1e-3]
    guess(t13) =
        [p_d(t0); minimum(t13); minimum(on_boundary); maximum(on_boundary); variable(sol)]
    return (; sol, absolute, relative, guess)
end
function shoots(k, ξ)
    s = NonlinearSolve.solve(
        NonlinearProblem(shooting_function(k), ξ); abstol=1e-10, reltol=1e-10
    )
    return s.retcode == NonlinearSolve.ReturnCode.Success &&
           isapprox(s.u[4:7], exact; atol=1e-4)
end

d100, d1, d001 = detect(100), detect(1), detect(0.01)
check(successful(d100.sol), "Goddard k=100: the direct method converges")
check(isempty(d100.absolute), "Goddard k=100: |φ| ≤ 1e-3 finds no grid point")
check(
    shoots(100, d100.guess(d100.relative)),
    "Goddard k=100: from the relative threshold, the shooting converges",
)
check(
    minimum(d001.absolute) < 0.01,
    "Goddard k=0.01: the absolute threshold starts the arc before 0.01",
)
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
wagon(box) = box ? @def(
    begin
        t ∈ [0, 1], time
        x = (q, v) ∈ R², state
        u ∈ R, control
        v(t) ≤ v_max, (v_con)
        x(0) == [-1, 0]
        x(1) == [0, 0]
        ẋ(t) == [v(t), u(t)]
        0.5∫(u(t)^2) → min
    end
) : @def(
    begin
        t ∈ [0, 1], time
        x = (q, v) ∈ R², state
        u ∈ R, control
        v(t) - v_max ≤ 0, (v_con)
        x(0) == [-1, 0]
        x(1) == [0, 0]
        ẋ(t) == [v(t), u(t)]
        0.5∫(u(t)^2) → min
    end
)
check(
    dim_state_constraints_box(wagon(true)) == 1 &&
        dim_path_constraints_nl(wagon(false)) == 1,
    "wagon: v ≤ v_max is a box, v - v_max ≤ 0 a path constraint",
)
y(box, N) = (o=wagon(box); dual(solve(o; grid_size=N, display=false), o, :v_con)(0.5))
for N in (50, 200)
    check(
        abs(N * y(true, N) - y(false, N)) < 1e-3,
        "wagon N=$N: box dual / h equals the path dual",
    )
end
check(abs(y(false, 200) - 38.4) < 0.05, "wagon N=200: the path dual is close to μ = 38.4")

# --- Shooting unknowns of different sizes: normalise them --------------------------------
using LinearAlgebra: norm
k_big = 1e6
d_big = detect(k_big)
ξ_big = d_big.guess(d_big.relative)
shoot_big! = shooting_function(k_big)
raw = NonlinearSolve.solve(
    NonlinearProblem(shoot_big!, ξ_big),
    NewtonRaphson();
    abstol=1e-10,
    reltol=1e-10,
    maxiters=50,
)
check(
    raw.retcode != NonlinearSolve.ReturnCode.Success &&
        isapprox(raw.u[4:7], exact; atol=1e-4),
    "Goddard k=1e6: raw Newton stops at 50 iterations, with the right times",
)
function shoot_norm!(s, ξ, _)
    shoot_big!(s, [k_big * ξ[1:3]; ξ[4:7]], nothing)
    s[2:5] ./= k_big
    s[7] /= k_big
    return nothing
end
nrm = NonlinearSolve.solve(
    NonlinearProblem(shoot_norm!, [ξ_big[1:3] / k_big; ξ_big[4:7]]),
    NewtonRaphson();
    abstol=1e-10,
    reltol=1e-10,
    maxiters=50,
)
check(
    nrm.retcode == NonlinearSolve.ReturnCode.Success && nrm.stats.nsteps < 10,
    "Goddard k=1e6: normalised Newton converges in fewer than 10 iterations",
)

# --- A long horizon: shoot from the middle -------------------------------------------------
y_start, y_end = [1.0, 1.0], [3.0, 0.0]
y_static, p_static = [2.0, 0.0], [-2.0, -2.0]
function turnpike_shots(T)
    ocp = @def begin
        t ∈ [0, T], time
        y = (y₁, y₂) ∈ R², state
        u ∈ R, control
        y(0) == y_start
        y(T) == y_end
        ẏ(t) == [y₂(t), 1 - y₁(t) + y₂(t)^3 + u(t)]
        ∫((y₁(t) - 1)^2 + (y₂(t) - 1)^2 + (u(t) - 2)^2) → min
    end
    f = Flow(ocp, (y, p) -> 2 + p[2] / 2)
    simple!(s, p0, _) = (s[:]=f(0, y_start, p0, T; unsafe=true)[1] - y_end; nothing)
    function middle!(s, ξ, _)
        s[1:2] = f(T / 2, ξ[1:2], ξ[3:4], 0; unsafe=true)[1] - y_start
        s[3:4] = f(T / 2, ξ[1:2], ξ[3:4], T; unsafe=true)[1] - y_end
        return nothing
    end
    p0_direct = costate(solve(ocp; display=false))(0)
    res(F!, ξ) = (
        sol=NonlinearSolve.solve(
            NonlinearProblem(F!, ξ); abstol=1e-10, reltol=1e-10, maxiters=50
        );
        s=similar(ξ);
        F!(s, sol.u, nothing);
        norm(s)
    )
    mid = NonlinearSolve.solve(
        NonlinearProblem(middle!, [y_static; p_static]); abstol=1e-10, reltol=1e-10
    )
    sm = zeros(4)
    middle!(sm, mid.u, nothing)
    return (
        simple_static=res(simple!, copy(p_static)),
        simple_direct=res(simple!, p0_direct),
        middle_ok=mid.retcode == NonlinearSolve.ReturnCode.Success,
        middle_res=norm(sm),
    )
end
for T in (5, 10, 20)
    r = turnpike_shots(T)
    check(
        r.simple_static > 1 && r.simple_direct > 1,
        "turnpike T=$T: the simple shooting fails",
    )
    check(
        r.middle_ok && r.middle_res < 1e-8,
        "turnpike T=$T: the shooting from the middle converges",
    )
end
r40 = turnpike_shots(40)
check(
    !r40.middle_ok && r40.middle_res < 1e-6,
    "turnpike T=40: from the middle, stops at a small residual",
)

# --- A family of problems: discrete continuation ------------------------------------------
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
function u_barrier(x, p, ε)
    ψ = abs(p) - 1
    u = -2ε / (ψ - 2ε - sqrt(ψ^2 + 4ε^2))
    return p < 0 ? -u : u
end
f_l1 = Flow(l1, u_barrier)
shoot_l1!(s, ξ, ε) = (s[1]=f_l1(0, x_start, ξ[1], 2; variable=ε)[1] - x_target; nothing)
function solve_l1(ε, guess)
    return NonlinearSolve.solve(
        NonlinearProblem(shoot_l1!, [guess], ε),
        NewtonRaphson(; autodiff=AutoFiniteDiff());
        abstol=1e-10,
        reltol=1e-10,
    )
end
εs = 10 .^ range(0, -4; length=13)
cont = let guess = 0.0
    map(εs) do ε
        sol = solve_l1(ε, guess)
        guess = sol.u[1]
        return sol
    end
end
ok(sol) = sol.retcode == NonlinearSolve.ReturnCode.Success
p0s = [sol.u[1] for sol in cont]
errs = abs.(p0s .- exp(-1))
check(
    all(ok, cont),
    "continuation: from p0 = 0 at ε = 1, every shooting converges down to ε = 1e-4",
)
check(abs(p0s[end] - exp(-1)) < 1e-4, "continuation: p0(1e-4) is within 1e-4 of e^-1")
check(
    all(0.08 < errs[i + 3] / errs[i] < 0.12 for i in 7:10),
    "continuation: from ε = 1e-2 on, the error on p0 is divided by 10 when ε is",
)
uε(t) = u_barrier(0, p0s[end] * exp(t), εs[end])
check(uε(0.5) < 1e-3 && uε(1.5) > 1 - 1e-3, "continuation: at ε = 1e-4, u ≈ 0 then u ≈ 1")
check(
    0.05 < u_barrier(0, p0s[1], εs[1]) && u_barrier(0, p0s[1] * exp(2), εs[1]) < 0.95,
    "continuation: at ε = 1, the control stays away from 0 and 1",
)
