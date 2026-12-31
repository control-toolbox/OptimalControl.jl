# ============================================================================
# CTQuantum Reexports Tests
# ============================================================================
# CTQuantum is reached as the submodule `quOC`: its name is exported, those it holds are not.

module TestCtquantum

using Test: Test
using OptimalControl # using is mandatory since we test exported symbols
using MadNLP: MadNLP # arms the solver of quOC

include(joinpath(@__DIR__, "..", "..", "helpers", "reexport.jl"))
using .ReexportUtils: is_exported

const VERBOSE = isdefined(Main, :TestOptions) ? Main.TestOptions.VERBOSE : true
const SHOWTIMING = isdefined(Main, :TestOptions) ? Main.TestOptions.SHOWTIMING : true

const CurrentModule = TestCtquantum

# What a user writes: `using OptimalControl.quOC` is enough to define and solve a problem.
module QuantumOnly
    using OptimalControl.quOC
    # a rotation of a qubit from the state e₁ to the state e₂
    problem() = @def begin
        t ∈ [0, 5], time
        q ∈ L(C²), state
        u ∈ R², control
        (X, Y, Z) = spin_matrices, operators
        q̇(t) == -im * (u₁(t) * X₁ + u₂(t) * Y₁) * q(t)
        -ones(2) ≤ u(t) ≤ ones(2)
        gate_infidelity(q(5), [0 1; 1 0]) → min
    end
    run() = solve(problem(); N=10)
    cost(sol) = objective(sol)
    success(sol) = successful(sol)
end

function test_ctquantum()
    Test.@testset "CTQuantum reexports" verbose = VERBOSE showtiming = SHOWTIMING begin
        Test.@testset "Submodule quOC" begin
            Test.@test is_exported(OptimalControl, :quOC)
            Test.@test isdefined(CurrentModule, :quOC)
            Test.@test nameof(OptimalControl.quOC) === :CTQuantum
            Test.@test !is_exported(OptimalControl, :CTQuantum)
        end

        Test.@testset "Names of quOC not re-exported" begin
            for f in (:gate_infidelity, :propagate, :autotune)
                Test.@test is_exported(quOC, f)
                Test.@test !isdefined(OptimalControl, f)
            end
            # same name, other function: OptimalControl keeps its own
            Test.@test OptimalControl.control !== quOC.control
            Test.@test CurrentModule.control === OptimalControl.control
        end

        Test.@testset "Solve a problem" begin
            sol = QuantumOnly.run()
            Test.@test QuantumOnly.success(sol)
            Test.@test QuantumOnly.cost(sol) < 1e-6
        end
    end
end

end # module

# Redefine in outer scope for TestRunner
test_ctquantum() = TestCtquantum.test_ctquantum()
