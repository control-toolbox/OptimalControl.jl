# Page: solve/tips.md
# Claims: each tip shows a solve that fails or misbehaves, and its fix. The page checks them
# with hidden `@assert`s at each docs build; this probe checks them every week too, against
# the versions of the day, so that an upstream change (Ipopt, CTDirect, …) that makes a tip
# stale is caught between two pull requests. When a "fails" claim no longer holds, the tip
# needs another example, or is no longer needed: for the free final time, see
# control-toolbox/CTDirect.jl#381 (an automatic constraint tf > t0).

include("common.jl")
using OptimalControl
using NLPModelsIpopt

# --- An L¹ cost: split the control -------------------------------------------------------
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
J_l1 = 1 - log(ℯ - 1)
sol_abs = solve(l1_abs; grid_size=50, display=false)
sol_split = solve(l1_split; grid_size=50, display=false)
check(!successful(sol_abs), "L¹: the cost ∫abs(u) does not converge (grid_size=50)")
check(objective(sol_abs) - J_l1 > 0.02, "L¹: the cost of the abs version is too high")
check(
    successful(sol_split) && abs(objective(sol_split) - J_l1) < 1e-4,
    "L¹: the split u⁺ - u⁻ converges to 1 - ln(e - 1)",
)

# --- Oscillations along a singular arc: regularise ---------------------------------------
turnpike(ε) = @def begin
    t ∈ [0, 2], time
    x ∈ R, state
    u ∈ R, control
    -1 ≤ u(t) ≤ 1
    x(0) == 1
    x(2) == 0.5
    ẋ(t) == u(t)
    ∫(0.5x(t)^2 + ε * u(t)^2) → min
end
variation(sol) = sum(abs, diff(control(sol).(time_grid(sol))))
sol_osc = solve(turnpike(0); display=false)
sol_reg = solve(turnpike(1e-4); display=false)
sol_100 = solve(turnpike(0); grid_size=100, display=false)
sol_150 = solve(turnpike(0); grid_size=150, display=false)
check(variation(sol_osc) > 4, "turnpike: the control oscillates on the default grid")
check(abs(variation(sol_reg) - 2) < 0.1, "turnpike: ε = 1e-4 removes the oscillations")
check(
    abs(objective(sol_reg) - 3 / 16) < 5e-4, "turnpike: ε = 1e-4 changes the cost by ~1e-4"
)
check(variation(sol_100) < 2.5, "turnpike: almost no oscillation with grid_size=100")
check(variation(sol_150) > 4, "turnpike: the oscillations come back with grid_size=150")

# --- Free final time: bound it below -----------------------------------------------------
tf_problem(lb) = @def begin
    tf ∈ R, variable
    t ∈ [0, tf], time
    x ∈ R², state
    u ∈ R, control
    tf ≥ lb
    x(0) == [-1, 0]
    x(tf) == [0, 0]
    ẋ(t) == [x₂(t), u(t)]
    tf + 0.5∫(u(t)^2) → min
end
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
check(!successful(solve(tf_free; display=false)), "free tf: no bound, the solve fails")
sol_guess = solve(tf_free; init=(variable=1.0,), display=false)
check(
    !successful(sol_guess) && variable(sol_guess) < 0,
    "free tf: no bound, a guess tf = 1 does not save it (tf goes below 0)",
)
sol_nonneg = solve(tf_problem(0); display=false)
check(
    !successful(sol_nonneg) && variable(sol_nonneg) < 1e-6,
    "free tf: tf ≥ 0 is not enough (tf goes to 0)",
)
sol_bounded = solve(tf_problem(0.1); display=false)
check(
    successful(sol_bounded) && abs(variable(sol_bounded) - 18^(1 / 4)) < 1e-3,
    "free tf: tf ≥ 0.1 converges to 18^(1/4)",
)

# --- Bounds: a box is not a path constraint ----------------------------------------------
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
check(
    dim_control_constraints_box(bound_box) == 1 && dim_path_constraints_nl(bound_path) == 1,
    "bounds: -1 ≤ u(t) ≤ 1 is a box, u(t)^2 ≤ 1 a path constraint",
)
u_start(ocp, u0) = control(solve(ocp; init=(control=u0,), max_iter=0, display=false))(0.5)
check(
    0.98 < u_start(bound_box, 3.0) < 1,
    "bounds: a box moves the guess u = 3 inside, to 0.99",
)
check(0.98 < u_start(bound_box, 1.0) < 1, "bounds: a box moves a guess on the bound inside")
check(u_start(bound_path, 3.0) == 3, "bounds: a path constraint keeps the guess u = 3")

# --- A fine grid: start from a coarse one -------------------------------------------------
const r0, v0, m0, mf = 1, 0, 1, 0.6
const Cd, Tmax, β, b = 310, 3.5, 500, 2
F0(x) = (D=Cd * x[2]^2 * exp(-β * (x[1] - 1)); [x[2], -D / x[3] - 1 / x[1]^2, 0])
F1(x) = [0, Tmax / x[3], -b * Tmax]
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
sol_direct = solve(goddard; grid_size=500, display=false)
sol_coarse = solve(goddard; grid_size=20, display=false)
sol_fine = solve(goddard; grid_size=500, init=sol_coarse, display=false)
check(
    successful(sol_direct) && successful(sol_coarse) && successful(sol_fine),
    "Goddard: the direct, coarse and fine solves succeed",
)
check(
    abs(objective(sol_fine) - objective(sol_direct)) < 1e-6,
    "Goddard: both reach the same solution",
)
check(
    4 * iterations(sol_fine) < iterations(sol_direct),
    "Goddard: from the coarse solution, the fine grid needs far fewer iterations",
)

# --- Check a solution: refine the grid ----------------------------------------------------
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
errors = objective.(sols) .- ω^2
check(all(successful, sols), "oscillator: every grid reports success")
check(
    errors[1] > 0.05 * ω^2, "oscillator: with 20 steps, the cost is more than 5 % too high"
)
check(
    all(3.5 .< errors[1:(end - 1)] ./ errors[2:end] .< 4.5),
    "oscillator: the error is divided by about 4 when the grid is doubled",
)

# --- Variables of very different sizes: normalise ----------------------------------------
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
pendulums_normalised = @def begin
    t ∈ [0, 3], time
    z = (θ₁, ω₁, θ₂, ω₂) ∈ R⁴, state
    w = (w₁, w₂) ∈ R², control
    z(0) == [π / 2, 0, π / 2, 0]
    z(3) == [π, 0, π, 0]
    ż(t) == [ω₁(t), -sin(θ₁(t)) + w₁(t), ω₂(t), -sin(θ₂(t)) + w₂(t)]
    0.5∫(w₁(t)^2 + w₂(t)^2) → min
end
function energy(sol, i, scale)
    return (
        ts=time_grid(sol);
        w=[u[i] / scale for u in control(sol).(ts)];
        0.5 * sum(diff(ts) .* w[1:(end - 1)] .^ 2)
    )
end
sol_units = solve(pendulums; display=false)
sol_normalised = solve(pendulums_normalised; display=false)
check(successful(sol_normalised), "pendulums: the normalised solve reports success")
check(
    energy(sol_units, 2, c) > 100 * energy(sol_normalised, 2, 1),
    "pendulums: in units, the second pendulum spends far more energy",
)

# --- A square root in the dynamics: a smooth version -------------------------------------
using MadNLP
asqrt(x; ε=1e-9) = sqrt(sqrt(x^2 + ε^2))
function tank(f; bound=true)
    return bound ? @def(
        begin
            t ∈ [0, 3], time
            x ∈ R, state
            u ∈ R, control
            0 ≤ u(t) ≤ 1
            x(t) ≥ 0
            x(0) == 1
            x(3) == 0.5
            ẋ(t) == -f(x(t)) + u(t)
            ∫(u(t)^2) → min
        end
    ) : @def(
        begin
            t ∈ [0, 3], time
            x ∈ R, state
            u ∈ R, control
            0 ≤ u(t) ≤ 1
            x(0) == 1
            x(3) == 0.5
            ẋ(t) == -f(x(t)) + u(t)
            ∫(u(t)^2) → min
        end
    )
end
sol_sqrt = solve(tank(sqrt); display=false)
check(successful(sol_sqrt), "tank: sqrt converges from the default guess")
err = try
    solve(tank(sqrt); init=(state=-0.1,), display=false)
    nothing
catch e
    e
end
check(err isa DomainError, "tank: sqrt, guess x = -0.1, DomainError")
sol_asqrt = solve(tank(asqrt); init=(state=-0.1,), display=false)
check(
    successful(sol_asqrt) && abs(objective(sol_asqrt) - objective(sol_sqrt)) < 1e-6,
    "tank: asqrt, guess x = -0.1, converges to the same cost",
)
# Not on the page (Ipopt crashes the process on this case, see the PR): MadNLP stops cleanly.
sol_zero = solve(tank(sqrt; bound=false), :madnlp; init=(state=0.0,), display=false)
check(
    !successful(sol_zero) && occursin("INVALID_NUMBER", string(status(sol_zero))),
    "tank: sqrt, no bound, guess x = 0, MadNLP stops on an invalid Jacobian",
)
sol_zero_a = solve(tank(asqrt; bound=false), :madnlp; init=(state=0.0,), display=false)
check(successful(sol_zero_a), "tank: asqrt, no bound, guess x = 0, MadNLP converges")
sol_zero_ai = solve(tank(asqrt; bound=false); init=(state=0.0,), display=false)
check(successful(sol_zero_ai), "tank: asqrt, no bound, guess x = 0, Ipopt converges")
