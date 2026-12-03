# Page: modelling/tips.md
# Claims: the tips of the page, checked every week against the versions of the day (see
# README.md). The page checks them too, with hidden `@assert`s, at each docs build.

include("common.jl")
using OptimalControl
using NLPModelsIpopt
using OrdinaryDiffEqTsit5
using NonlinearSolve

# --- Name the components ----------------------------------------------------------------
anonymous = @def begin
    t ∈ [0, 1], time
    x ∈ R², state
    u ∈ R, control
    x(0) == [0, 0]
    x(1) == [1, 0]
    ẋ(t) == [x₂(t), u(t)]
    0.5∫(u(t)^2) → min
end
named = @def begin
    t ∈ [0, 1], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    x(0) == [0, 0]
    x(1) == [1, 0]
    ẋ(t) == [v(t), u(t)]
    0.5∫(u(t)^2) → min
end
check(state_components(anonymous) == ["x₁", "x₂"], "names: x ∈ R² has components x₁, x₂")
check(state_components(named) == ["q", "v"], "names: x = (q, v) ∈ R² has components q, v")

# --- Label the constraints you will read -------------------------------------------------
unlabelled = @def begin
    t ∈ [0, 1], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    x(0) == [0, 0]
    x(1) == [1, 0]
    v(t) ≤ 1.2
    ẋ(t) == [v(t), u(t)]
    0.5∫(u(t)^2) → min
end
check(
    startswith(string(only(state_constraints_box(unlabelled)[4])), "label##"),
    "labels: a constraint without a label gets a generated name label##…",
)
labelled = @def begin
    t ∈ [0, 1], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    x(0) == [0, 0], (start)
    x(1) == [1, 0], (target)
    v(t) ≤ 1.2, (speed_limit)
    ẋ(t) == [v(t), u(t)]
    0.5∫(u(t)^2) → min
end
sol_labelled = solve(labelled; display=false)
μ = dual(sol_labelled, labelled, :speed_limit)
check(
    μ(0.5) > 1e-3 && abs(μ(0.05)) < 1e-6 && abs(μ(0.95)) < 1e-6,
    "labels: the dual of speed_limit is positive in the middle, zero near the ends",
)

# --- A bound on one component: write it as a box ------------------------------------------
as_path = @def begin
    t ∈ [0, 1], time
    x = (q, v) ∈ R², state
    u ∈ R, control
    x(0) == [0, 0]
    x(1) == [1, 0]
    v(t) - 1.2 ≤ 0
    ẋ(t) == [v(t), u(t)]
    0.5∫(u(t)^2) → min
end
function nlp_size(ocp)
    docp = OptimalControl.discretize(
        ocp, OptimalControl.Collocation(; grid_size=200, scheme=:trapeze)
    )
    nlp = nlp_model(docp, build_initial_guess(ocp, nothing), OptimalControl.ADNLP())
    return (variables=nlp.meta.nvar, constraints=nlp.meta.ncon)
end
size_box, size_path = nlp_size(unlabelled), nlp_size(as_path)
check(size_box.variables == size_path.variables, "box: same number of unknowns")
check(
    size_path.constraints - size_box.constraints == 201,
    "box: the path form adds 201 constraints on 200 steps",
)
sol_box = solve(unlabelled; grid_size=200, display=false)
sol_path = solve(as_path; grid_size=200, display=false)
check(
    successful(sol_box) &&
        successful(sol_path) &&
        isapprox(objective(sol_box), objective(sol_path); rtol=1e-6),
    "box: both forms converge to the same cost",
)

# --- A singular control: simplify the bracket formula -------------------------------------
t0 = 0
x0, y0 = 0, 0
xf, yf = 1, 0
zermelo = @def begin
    tf ∈ R, variable
    t ∈ [t0, tf], time
    q = (x, y, θ) ∈ R³, state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    -π / 2 ≤ θ(t) ≤ π / 2
    x(t0) == x0
    y(t0) == y0
    x(tf) == xf
    y(tf) == yf
    ∂(q)(t) == [cos(θ(t)), sin(θ(t)) + x(t), u(t)]
    tf → min
end
direct_sol = solve(zermelo; display=false)
ξ_guess = [costate(direct_sol)(t0)..., state(direct_sol)(t0)[3], variable(direct_sol)]
F0(q) = [cos(q[3]), sin(q[3]) + q[1], 0]
F1(q) = [0, 0, 1]
H0, H1 = Lift(F0), Lift(F1)
function shooting(f)
    return function shoot!(s, ξ, _)
        p0, θ0, tf = ξ[1:3], ξ[4], ξ[5]
        q_tf, p_tf = f(t0, [x0, y0, θ0], p0, tf; variable=tf)
        s[1] = q_tf[1] - xf
        s[2] = q_tf[2] - yf
        s[3] = p0[3]
        s[4] = p_tf[3]
        s[5] = H0(q_tf, p_tf) - 1
        return nothing
    end
end
function shoot_with(f)
    return NonlinearSolve.solve(
        NonlinearProblem(shooting(f), ξ_guess),
        NewtonRaphson(; autodiff=AutoFiniteDiff());
        abstol=1e-10,
        reltol=1e-10,
    )
end
H01 = @Lie {H0, H1}
H001 = @Lie {H0, H01}
H101 = @Lie {H1, H01}
f_bracket = Flow(zermelo, (q, p, tf) -> -H001(q, p) / H101(q, p))
f_simple = Flow(zermelo, (q, p, tf) -> sin(q[3])^2)
sol_bracket = shoot_with(f_bracket)
sol_simple = shoot_with(f_simple)
ok(sol) = sol.retcode == NonlinearSolve.ReturnCode.Success
check(ok(sol_bracket) && ok(sol_simple), "singular: the shooting converges with both laws")
check(maximum(abs, sol_bracket.u - sol_simple.u) < 1e-8, "singular: to the same solution")
ξ = sol_simple.u
q0, p0, tf = [x0, y0, ξ[4]], ξ[1:3], ξ[5]
time_of(f) = minimum(@elapsed(f(t0, q0, p0, tf; variable=tf)) for _ in 1:5)
time_of(f_bracket);
time_of(f_simple)
check(
    time_of(f_bracket) > 3 * time_of(f_simple),
    "singular: the flow with the bracket formula is more than 3 times slower",
)
q_b, p_b = f_bracket(t0, q0, p0 .+ [0, 0, 0.05], tf; variable=tf)
q_s, p_s = f_simple(t0, q0, p0 .+ [0, 0, 0.05], tf; variable=tf)
check(abs(p_b[3] - p_s[3]) > 1e-2, "singular: off the arc, the two flows differ")
