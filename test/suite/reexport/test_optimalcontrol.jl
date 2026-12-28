# ============================================================================
# OptimalControl Specific Exports Tests
# ============================================================================
# This file tests the exports that are specific to the `OptimalControl` package
# itself, ensuring that its native API functions (like `methods`) are correctly
# exposed to the user.

module TestOptimalControl

using Test: Test
using OptimalControl # using is mandatory since we test exported symbols

const VERBOSE = isdefined(Main, :TestOptions) ? Main.TestOptions.VERBOSE : true
const SHOWTIMING = isdefined(Main, :TestOptions) ? Main.TestOptions.SHOWTIMING : true

const CurrentModule = TestOptimalControl

function test_optimalcontrol()
    Test.@testset "OptimalControl exports" verbose = VERBOSE showtiming = SHOWTIMING begin
        Test.@testset "Functions" begin
            for f in (:methods, :solve)
                Test.@testset "$f" begin
                    Test.@test isdefined(OptimalControl, f)
                    Test.@test isdefined(CurrentModule, f)
                    Test.@test getfield(OptimalControl, f) isa Function
                end
            end
        end

        Test.@testset "No module name exported, except quOC" begin
            # `using OptimalControl` brings no implementation package into the user's
            # namespace (#966, #967): the generated code of `@def`, `@init` and `@Lie`
            # holds the modules themselves. `quOC` is the submodule of quantum control
            # (test_ctquantum.jl).
            exported_modules = filter(
                n -> getglobal(OptimalControl, n) isa Module, names(OptimalControl)
            )
            Test.@test exported_modules == [:OptimalControl, :quOC]
        end

        Test.@testset "Method Signatures" begin
            Test.@testset "solve - Layer 1 (dispatch)" begin
                Test.@test hasmethod(
                    solve, Tuple{OptimalControl.AbstractModel,Vararg{Symbol}}
                )
            end
            Test.@testset "solve - Layer 3 (canonical)" begin
                Test.@test hasmethod(
                    solve,
                    Tuple{
                        OptimalControl.AbstractModel,
                        OptimalControl.AbstractInitialGuess,
                        OptimalControl.AbstractDiscretizer,
                        OptimalControl.AbstractNLPModeler,
                        OptimalControl.AbstractNLPSolver,
                    },
                )
            end
            Test.@testset "methods" begin
                Test.@test hasmethod(methods, Tuple{})
            end
        end
    end
end

end # module

# Redefine in outer scope for TestRunner
test_optimalcontrol() = TestOptimalControl.test_optimalcontrol()
