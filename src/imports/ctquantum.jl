# CTQuantum: quantum optimal control
#
# CTQuantum is reached as the submodule `quOC`, its short name: `using OptimalControl.quOC`.
# It is the only module name exported. The names of the submodule are not re-exported: it has
# its own `@def`, `control`, ... which are not those of OptimalControl, so a program loads one
# or the other. `solve` is the same function since CTQuantum v0.1.1, with methods for the
# models of quOC.
#
# Guarded by test/suite/reexport/test_ctquantum.jl.

@reexport import CTQuantum: quOC
