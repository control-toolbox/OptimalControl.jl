# ============================================================================
# @init with indexed left-hand sides, through OptimalControl
# ============================================================================
# Since CTParser 0.9.7 (control-toolbox/CTParser.jl#434), `@init` accepts the indexed
# left-hand sides that `@def` accepts: `x[i](t)`, `x[i]`, `x[i](T)`, `x[i:j](t)`, `x[i:j]`.
# The page Solve > Initial guess documents the forms and their rules (#1101); these tests
# pin each rule, and check that an indexed guess goes through `solve`.

module TestInitIndexed

using Test: Test
using OptimalControl
using NLPModelsIpopt: NLPModelsIpopt

const VERBOSE = isdefined(Main, :TestOptions) ? Main.TestOptions.VERBOSE : true
const SHOWTIMING = isdefined(Main, :TestOptions) ? Main.TestOptions.SHOWTIMING : true

# Three states so that a range can be a strict part of the block.
function ocp3()
    return @def begin
        t ∈ [0, 1], time
        x ∈ R³, state
        u ∈ R, control
        x(0) == [-1, 0, 0]
        x(1) == [0, 0, 0]
        ẋ(t) == [x₂(t), u(t), -x₃(t)]
        ∫(0.5u(t)^2) → min
    end
end

# A run-time index: `@init` must refuse it, as it only reads literal indices (and aliases).
k_runtime = 2

function test_init_indexed()
    Test.@testset "@init: indexed left-hand sides" verbose = VERBOSE showtiming = SHOWTIMING begin
        ocp = ocp3()

        Test.@testset "one component, by index" begin
            ig = @init ocp begin
                x[1](t) := -1 + t
                x[2] := 0.5
            end
            # Components not given fall back to the default 0.1.
            Test.@test state(ig)(0.5) ≈ [-0.5, 0.5, 0.1]
        end

        Test.@testset "x[i] and xᵢ name the same component" begin
            ig_index = @init ocp begin
                x[2](t) := 2t
            end
            ig_label = @init ocp begin
                x₂(t) := 2t
            end
            Test.@test state(ig_index)(0.25) ≈ state(ig_label)(0.25)
        end

        Test.@testset "contiguous range" begin
            ig = @init ocp begin
                x[2:3] := [0.0, 1.0]
            end
            Test.@test state(ig)(0.5) ≈ [0.1, 0.0, 1.0]
            ig = @init ocp begin
                x[1:2](t) := [t, 1 - t]
            end
            Test.@test state(ig)(0.25) ≈ [0.25, 0.75, 0.1]
        end

        Test.@testset "one component on a time grid" begin
            T = [0.0, 1.0]
            X1 = [0.0, 1.0]
            ig = @init ocp begin
                x[1](T) := X1
            end
            Test.@test state(ig)(0.5) ≈ [0.5, 0.1, 0.1]
        end

        Test.@testset "an alias as index" begin
            ig = @init ocp begin
                i = 2
                x[i] := 0.5
            end
            Test.@test state(ig)(0.5) ≈ [0.1, 0.5, 0.1]
        end

        Test.@testset "reference to an earlier indexed specification" begin
            ig = @init ocp begin
                x[1](t) := t
                x[2](t) := 2x[1](t)
            end
            Test.@test state(ig)(0.5) ≈ [0.5, 1.0, 0.1]
        end

        Test.@testset "refused forms" begin
            # Not literal: x[end], a run-time value.
            Test.@test_throws OptimalControl.ParsingError @eval @init $ocp begin
                x[end] := 0.5
            end
            Test.@test_throws OptimalControl.ParsingError @eval @init $ocp begin
                x[k_runtime] := 0.5
            end
            # A time grid on a range.
            T = [0.0, 1.0]
            X = [[0.0, 1.0], [1.0, 0.0]]
            Test.@test_throws OptimalControl.PreconditionError @init ocp begin
                x[1:2](T) := X
            end
            # The same component twice, by index and by label.
            Test.@test_throws OptimalControl.PreconditionError @init ocp begin
                x[1] := 0.0
                x₁ := 1.0
            end
            # A component together with its block.
            Test.@test_throws OptimalControl.IncorrectArgument @init ocp begin
                x[1] := 0.0
                x := [1.0, 2.0, 3.0]
            end
        end

        Test.@testset "an indexed guess goes through solve" begin
            ig = @init ocp begin
                x[1](t) := -1 + t
                x[2:3] := [0.0, 0.0]
                u(t) := 0.0
            end
            sol = solve(ocp; init=ig, display=false)
            Test.@test successful(sol)
            Test.@test isapprox(state(sol)(1.0), [0.0, 0.0, 0.0]; atol=1e-6)
        end
    end
end

end # module

# Redefine in outer scope for TestRunner
test_init_indexed() = TestInitIndexed.test_init_indexed()
