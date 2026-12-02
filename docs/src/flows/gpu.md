# [GPU](@id flows-gpu)

A flow can integrate on an NVIDIA GPU: built with `method=:gpu`, it takes its initial state
and costate as `CuArray`s, integrates on the device with
[CUDA.jl](https://github.com/JuliaGPU/CUDA.jl), and differentiates the Hamiltonian with
[Mooncake](https://chalk-lab.github.io/Mooncake.jl/stable/). This page lists what to load,
how to write a problem whose flow runs on the device, integrates it, solves a shooting
problem with it, and shows what does not work. For the direct method on the GPU, see
[GPU](@ref solve-gpu) in the Solve section.

!!! note "What you are reading depends on the machine that built this page"

    Every block below is executed when the documentation is built. With a functional CUDA
    device you are reading real GPU output; without one, you are reading the failure this exact
    code really produces. The first block says which of the two it is.

## Prerequisites

A GPU flow needs CUDA and Mooncake besides OptimalControl and the integrator:

```@example flows_gpu
using OptimalControl
using OrdinaryDiffEqTsit5
using NonlinearSolve
using Mooncake
using CUDA
using LinearAlgebra: dot

CUDA.functional()
```

`method=:gpu` is given **when you build** the flow, `Flow(ocp, law; method=:gpu)`, not when
you call it. It selects the GPU variants of the integrator and of the automatic
differentiation backend, whose default on the GPU is Mooncake: ForwardDiff, the CPU default,
reads arrays element by element, which a device array forbids (see
[AD backend](@ref geometry-ad-backend-gpu)). Without `using Mooncake`, the first call raises an
`ExtensionError` that names the missing package.

## A problem for the device

The code that runs on the device is the dynamics, the cost and the control law. None of them
may read or write one component of the state or the costate: `x[1]`, `p[2]` or `r[1] = …`
on a `CuArray` is a scalar access, which CUDA.jl forbids under `CUDA.allowscalar(false)`, and
which Mooncake refuses to differentiate in any case. Write them with matrix products,
broadcasts and reductions (`sum`, `dot`) instead.

With [`@def`](@ref modelling-abstract-syntax), this rules out the usual vector literal
`ẋ(t) == [v(t), u(t)]`: it is compiled to one assignment per component. The double integrator
is written here with a matrix $A$ and a vector $b$, $\dot x = A x + b u$. The function below
builds the problem for a given $A$ and $b$, so that the same code gives a problem for the CPU,
with host arrays, and one for the GPU, with device arrays:

```@example flows_gpu
function double_integrator(A, b)
    return @def begin
        t ∈ [0, 1], time
        x ∈ R², state
        u ∈ R, control
        x(0) == [-1, 0]
        x(1) == [0, 0]
        ẋ(t) == A * x(t) + b * u(t)
        0.5∫(u(t)^2) → min
    end
end

A = [0.0 1.0; 0.0 0.0]
b = [0.0, 1.0]
nothing # hide
```

The pseudo-Hamiltonian is $H = p \cdot (Ax + bu) - u^2/2$, maximised by $u = b \cdot p = p_2$.
The control law is written `dot(b, p)` rather than `p[2]`, for the same reason. The extremal
from $x_0 = (-1, 0)$ that reaches $(0, 0)$ at $t_f = 1$ starts from $p_0 = (12, 6)$. On the CPU:

```@example flows_gpu
t0, tf = 0.0, 1.0
x0 = [-1.0, 0.0]
p0 = [12.0, 6.0]

f_cpu = Flow(double_integrator(A, b), (x, p) -> dot(b, p))
xf_cpu, pf_cpu = f_cpu(t0, x0, p0, tf)
```

## A flow on the GPU

The same problem, built with device arrays, gives a flow that runs on the GPU. It is called
with device arrays, and returns device arrays. The GPU blocks of this page are wrapped in a
`try` block, so that the page builds on a machine without a GPU too:

```@example flows_gpu
try
    A_d, b_d = CuArray(A), CuArray(b)
    global f_gpu = Flow(double_integrator(A_d, b_d), (x, p) -> dot(b_d, p); method=:gpu)
    global xf_gpu, pf_gpu = f_gpu(t0, CuArray(x0), CuArray(p0), tf)
    println("x(tf) = ", xf_gpu, " :: ", typeof(xf_gpu))
    println("p(tf) = ", pf_gpu)
    println("distance to the CPU flow: ", maximum(abs, Array(xf_gpu) - xf_cpu))
catch e
    println("Exception: ", first(sprint(showerror, e), 400))
end
```

```@example flows_gpu
if CUDA.functional()                                          # hide
    @assert xf_gpu isa CuArray                                # hide
    @assert isapprox(Array(xf_gpu), xf_cpu; atol=1e-10)       # hide
    @assert isapprox(Array(pf_gpu), pf_cpu; atol=1e-10)       # hide
end                                                           # hide
nothing                                                       # hide
```

`Array(xf_gpu)` copies the result back to the host. The other options of `Flow`, for
instance `abstol` and `reltol`, are passed as on the CPU.

## Shooting on the GPU

A shooting function evaluates the flow on the GPU and returns its residual on the host: the
unknowns, here the initial costate, are a few numbers, and the nonlinear solver works on the
CPU. The flow is passed as the parameter of the problem:

```@example flows_gpu
function shoot!(s, p0, flow)
    xf, _ = flow(t0, CuArray(x0), CuArray(p0), tf; unsafe=true)
    s .= Array(xf) .- [0.0, 0.0]   # target x(tf) = (0, 0)
    return nothing
end
nothing # hide
```

Newton's method needs the Jacobian of `shoot!`. It cannot be computed with ForwardDiff, the
default of `NonlinearSolve`, through a flow that Mooncake differentiates (see below): it is
computed by finite differences, with `autodiff=AutoFiniteDiff()`.

```@example flows_gpu
try
    prob = NonlinearProblem(shoot!, [10.0, 5.0], f_gpu)
    global sol = NonlinearSolve.solve(prob, NewtonRaphson(; autodiff=AutoFiniteDiff());
                                      abstol=1e-10, reltol=1e-10)
    println("retcode = ", sol.retcode)
    println("p0      = ", sol.u)
catch e
    println("Exception: ", first(sprint(showerror, e), 400))
end
```

```@example flows_gpu
CUDA.functional() && @assert isapprox(sol.u, p0; atol=1e-8)  # hide
nothing                                                      # hide
```

The initial guess $(10, 5)$ is arbitrary here. On a real problem it comes from a direct
solution, as on the CPU (see [Shooting](@ref flows-shooting)).

## What does not work

A flow built with `method=:gpu` refuses host arrays. The error is raised at the call, before
the integration, and on any machine:

```@repl flows_gpu
f_host = Flow(double_integrator(A, b), (x, p) -> dot(b, p); method=:gpu);
f_host(t0, x0, p0, tf)
```

Newton's method with ForwardDiff, the default of `NonlinearSolve`, differentiates the flow with
ForwardDiff while the flow differentiates the Hamiltonian with Mooncake: nested automatic
differentiation, which Mooncake does not support. The error says so:

```@example flows_gpu
try
    prob = NonlinearProblem(shoot!, [10.0, 5.0], f_gpu)
    NonlinearSolve.solve(prob, NewtonRaphson(); abstol=1e-10, reltol=1e-10)
catch e
    global msg_fd = sprint(showerror, e) # hide
    println("Exception: ", first(sprint(showerror, e), 400))
end
```

```@example flows_gpu
CUDA.functional() && @assert occursin("cannot differentiate values of type ForwardDiff.Dual", msg_fd) # hide
nothing # hide
```

A problem written with the vector literal `ẋ(t) == [v(t), u(t)]`, or a control law that reads
`p[2]`, fails at the first call, with Mooncake's
`ArgumentError: Mooncake: scalar indexing of CuArray is not differentiable` (see
[CTParser.jl#444](https://github.com/control-toolbox/CTParser.jl/issues/444)).

```@example flows_gpu
if CUDA.functional()                                                       # hide
    ocp_literal = @def begin                                               # hide
        t ∈ [0, 1], time                                                   # hide
        x = (q, v) ∈ R², state                                             # hide
        u ∈ R, control                                                     # hide
        x(0) == [-1, 0]                                                    # hide
        x(1) == [0, 0]                                                     # hide
        ẋ(t) == [v(t), u(t)]                                               # hide
        0.5∫(u(t)^2) → min                                                 # hide
    end                                                                    # hide
    b_d = CuArray(b)                                                       # hide
    f_literal = Flow(ocp_literal, (x, p) -> dot(b_d, p); method=:gpu)      # hide
    msg = try                                                              # hide
        f_literal(t0, CuArray(x0), CuArray(p0), tf); ""                    # hide
    catch e                                                                # hide
        sprint(showerror, e)                                               # hide
    end                                                                    # hide
    @assert occursin("scalar indexing of CuArray is not differentiable", msg) # hide
end                                                                        # hide
nothing                                                                    # hide
```

`method` is a keyword of the constructor only: `f_gpu(t0, x0, p0, tf; method=:gpu)` is
rejected, with a `MethodError` for now
([CTFlows.jl#562](https://github.com/control-toolbox/CTFlows.jl/issues/562)).

## Performance notes

The GPU pays off for **large states**. Each call of a GPU flow has a fixed cost, the launch of
the device kernels, which does not grow much with the dimension; the CPU cost grows with it.
For a state of a few components, such as the double integrator above, the CPU flow is much
faster: the GPU flow is then useful only to compose with a computation that already lives on
the device. For a state of a few hundred components and beyond, the GPU flow is faster.

The [GPU flows page of CTFlows](https://control-toolbox.org/CTFlows.jl/stable/flows/gpu) gives
more details: the rules the functions must follow on the device, the flows that run on it, and
the ensembles, which integrate many trajectories in parallel, where the GPU pays off for small
states too.

## See also

- [Flows overview](@ref flows-overview): `method=:cpu` and `method=:gpu` among the options of
  `Flow`.
- [Shooting](@ref flows-shooting): the shooting method on the CPU.
- [AD backend](@ref geometry-ad-backend-gpu): the GPU backend and how to change it.
- [GPU](@ref solve-gpu): the direct method on the GPU.
