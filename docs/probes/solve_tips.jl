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
check(abs(objective(sol_reg) - 3 / 16) < 5e-4, "turnpike: ε = 1e-4 changes the cost by ~1e-4")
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

# --- A fine grid: start from a coarse one -------------------------------------------------
const r0, v0, m0, mf = 1, 0, 1, 0.6
const Cd, Tmax, β, b = 310, 3.5, 500, 2
F0(x) = (D = Cd * x[2]^2 * exp(-β * (x[1] - 1)); [x[2], -D / x[3] - 1 / x[1]^2, 0])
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
check(errors[1] > 0.05 * ω^2, "oscillator: with 20 steps, the cost is more than 5 % too high")
check(
    all(3.5 .< errors[1:end-1] ./ errors[2:end] .< 4.5),
    "oscillator: the error is divided by about 4 when the grid is doubled",
)
