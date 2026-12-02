# ============================================================================
# ad_backend= in both forms, through OptimalControl
# ============================================================================
# Since CTBase 0.30.17, CTLie 0.3.2 and CTFlows 0.20.2 (control-toolbox/CTBase.jl#676),
# `ad_backend=` takes either a strategy, `OptimalControl.DifferentiationInterface(…)`, or an
# ADTypes backend, `AutoForwardDiff(…)`, which stands for the CPU strategy built from it.
# Before, the operations of Geometry took only the first form and `Flow` only the second;
# the pages Geometry > AD backend and Flows > Overview now say that one value works
# everywhere. These tests pin that claim on the names OptimalControl exports, and the two
# guard rails that stay: a strategy must agree with `method`, and any other value is
# rejected.

module TestADBackendForms

using Test: Test
using OptimalControl
using DifferentiationInterface: AutoForwardDiff
using OrdinaryDiffEqTsit5: OrdinaryDiffEqTsit5 # `Flow` needs an integrator

const VERBOSE = isdefined(Main, :TestOptions) ? Main.TestOptions.VERBOSE : true
const SHOWTIMING = isdefined(Main, :TestOptions) ? Main.TestOptions.SHOWTIMING : true

const ADTYPE = AutoForwardDiff(; chunksize=1)
const STRATEGY = OptimalControl.DifferentiationInterface(; ad_backend=ADTYPE)

# Double integrator, energy cost: with p(0) = (12, 6) the extremal goes from (-1, 0) to
# (0, 0) on [0, 1], and p(1) = (12, -6). Same values as the page Flows > Overview.
const T0 = 0.0
const TF = 1.0
const X0 = [-1.0, 0.0]
const P0 = [12.0, 6.0]

function double_integrator()
    return @def begin
        t ∈ [0, 1], time
        x ∈ R², state
        u ∈ R, control
        x(0) == [-1, 0]
        x(1) == [0, 0]
        ẋ(t) == [x₂(t), u(t)]
        ∫(0.5u(t)^2) → min
    end
end

function test_ad_backend_forms()
    Test.@testset "ad_backend= in both forms" verbose = VERBOSE showtiming = SHOWTIMING begin
        X(x) = [x[2], -x[1]]
        Y(x) = [x[1], x[2]]
        f(x) = x[1]^2 + x[2]^2 + x[1]
        x = [1.0, 2.0]

        Test.@testset "ad: function and vector field" begin
            # X⋅f = 2x₁x₂ - 2x₂x₁ + x₂ = x₂.
            Test.@test ad(X, f; ad_backend=STRATEGY)(x) ≈ 2.0
            Test.@test ad(X, f; ad_backend=ADTYPE)(x) ≈ 2.0
            # Bracket of two vector fields: both forms give the same vector.
            Test.@test ad(X, Y; ad_backend=ADTYPE)(x) ≈ ad(X, Y; ad_backend=STRATEGY)(x)
        end

        Test.@testset "Poisson" begin
            H1(x, p) = p[1] * x[2]
            H2(x, p) = p[2] * x[1]^2
            p = [3.0, 4.0]
            ref = Poisson(H1, H2; ad_backend=STRATEGY)(x, p)
            Test.@test Poisson(H1, H2; ad_backend=ADTYPE)(x, p) ≈ ref
            Test.@test Poisson(H1, H2)(x, p) ≈ ref
        end

        Test.@testset "dg_ad_backend! takes both forms" begin
            previous = dg_ad_backend()
            try
                dg_ad_backend!(ADTYPE)
                # The ADTypes value is stored as the CPU strategy built from it.
                Test.@test dg_ad_backend() isa OptimalControl.DifferentiationInterface
                Test.@test ad(X, f)(x) ≈ 2.0
                dg_ad_backend!(STRATEGY)
                Test.@test dg_ad_backend() === STRATEGY
            finally
                dg_ad_backend!(previous)
            end
            Test.@test dg_ad_backend() === previous
        end

        Test.@testset "any other value is rejected" begin
            Test.@test_throws Exception ad(X, f; ad_backend=1)(x)
        end

        Test.@testset "Flow from a Hamiltonian" begin
            H = Hamiltonian((x, p) -> p[1] * x[2] - x[1] * p[2])
            f_ad = Flow(H; ad_backend=ADTYPE)
            f_di = Flow(H; ad_backend=STRATEGY)
            xa, pa = f_ad(0.0, [1.0, 0.0], [0.0, 1.0], 1.0)
            xd, pd = f_di(0.0, [1.0, 0.0], [0.0, 1.0], 1.0)
            Test.@test xa ≈ xd
            Test.@test pa ≈ pd
        end

        Test.@testset "Flow from an OCP and a control law" begin
            ocp = double_integrator()
            law = (x, p) -> p[2]
            for backend in (ADTYPE, STRATEGY)
                xf, pf = Flow(ocp, law; ad_backend=backend)(T0, X0, P0, TF)
                Test.@test isapprox(xf, [0.0, 0.0]; atol=1e-8)
                Test.@test isapprox(pf, [12.0, -6.0]; atol=1e-8)
            end
        end

        Test.@testset "a strategy follows method, never the other way round" begin
            # A GPU strategy on a flow built for the CPU (the default method) is an error
            # when the flow is built: `method` is not inferred from the strategy.
            ocp = double_integrator()
            gpu = OptimalControl.DifferentiationInterface{GPU}()
            Test.@test_throws OptimalControl.IncorrectArgument Flow(
                ocp, (x, p) -> p[2]; ad_backend=gpu
            )
        end
    end
end

end # module

# Redefine in outer scope for TestRunner
test_ad_backend_forms() = TestADBackendForms.test_ad_backend_forms()
