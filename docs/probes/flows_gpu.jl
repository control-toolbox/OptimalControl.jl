# Page: flows/gpu.md, sections "Prerequisites" and "What does not work"
# Claims:
# - without `using Mooncake`, a flow built with `method=:gpu` raises at its first call an
#   ExtensionError that names Mooncake. The docs build loads Mooncake, so it cannot show it;
#   and the host-array check comes first, so the claim needs device arrays, hence a GPU.
#   Skipped on a machine without a functional GPU.
# - `method` passed at the call is rejected with a MethodError: the current behaviour,
#   see control-toolbox/CTFlows.jl#562. When a structured error replaces it, this probe
#   fails: update the sentence of the page and the probe.

include("common.jl")
using OptimalControl
using OrdinaryDiffEqTsit5
using CUDA
using LinearAlgebra: dot

A = [0.0 1.0; 0.0 0.0]
b = [0.0, 1.0]
ocp = @def begin
    t ∈ [0, 1], time
    x ∈ R², state
    u ∈ R, control
    x(0) == [-1, 0]
    x(1) == [0, 0]
    ẋ(t) == A * x(t) + b * u(t)
    0.5∫(u(t)^2) → min
end

f_cpu = Flow(ocp, (x, p) -> dot(b, p))
msg = error_text(() -> f_cpu(0.0, [-1.0, 0.0], [12.0, 6.0], 1.0; method=:gpu))
check(
    startswith(msg, "MethodError") && occursin("method", msg),
    "method= at the call is rejected with a MethodError (CTFlows.jl#562)",
)

if CUDA.functional()
    CUDA.allowscalar(false)
    A_d, b_d = CuArray(A), CuArray(b)
    ocp_d = @def begin
        t ∈ [0, 1], time
        x ∈ R², state
        u ∈ R, control
        x(0) == [-1, 0]
        x(1) == [0, 0]
        ẋ(t) == A_d * x(t) + b_d * u(t)
        0.5∫(u(t)^2) → min
    end
    f_gpu = Flow(ocp_d, (x, p) -> dot(b_d, p); method=:gpu)
    msg = error_text(() -> f_gpu(0.0, CuArray([-1.0, 0.0]), CuArray([12.0, 6.0]), 1.0))
    check(
        occursin("ExtensionError", msg) && occursin("Mooncake", msg),
        "without Mooncake, a method=:gpu flow raises an ExtensionError naming Mooncake",
    )
else
    println("  - skipped: no functional GPU, the Mooncake claim needs device arrays")
end
