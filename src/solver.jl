"""
    SARSOPSolver(; fast=false, randomization=false, precision=1e-3,
        timeout=nothing, memory=nothing, trial_improvement_factor=0.5,
        policy_interval=nothing, verbose=true,
        policy_filename="policy.out", pomdp_filename="model.pomdpx")

Solver that runs the `pomdpsol` binary from SARSOP. Solving a `POMDP`
returns an `AlphaVectorPolicy`, and solving a `MOMDP` returns a
`MOMDPAlphaVectorPolicy`. The keyword arguments are passed to
`pomdpsol` as command-line options (e.g. `trial_improvement_factor`
becomes `--trial-improvement-factor`); options set to `nothing` are omitted,
leaving the `pomdpsol` default in place.

# Keyword Arguments

- `fast::Bool = false`: use the fast (but very picky) alternate parser for `.pomdp` files.
- `randomization::Bool = false`: turn on randomization in the sampling algorithm.
- `precision::Float64 = 1e-3`: run ends when the target precision is reached.
- `timeout::Union{Nothing, Float64} = nothing`: time limit in seconds; if the running time exceeds this value, `pomdpsol` writes out a policy and terminates.
- `memory::Union{Nothing, Float64} = nothing`: memory limit in MB; if memory usage exceeds this value, `pomdpsol` writes out a policy and terminates.
- `trial_improvement_factor::Float64 = 0.5`: a sampling trial terminates at a belief when the gap between its upper and lower bounds is this fraction of the current precision at the initial belief.
- `policy_interval::Union{Nothing, Float64} = nothing`: time interval in seconds between two consecutive write-outs of policy files.
- `verbose::Bool = true`: print output from the solver.
- `policy_filename::String = "policy.out"`: file the solved policy is written to.
- `pomdp_filename::String = "model.pomdpx"`: file the POMDP model is written to before solving.
"""
@with_kw mutable struct SARSOPSolver <: Solver
    fast::Bool = false 
    randomization::Bool = false 
    precision::Float64 = 1e-3
    timeout::Union{Nothing, Float64} = nothing
    memory::Union{Nothing, Float64} = nothing
    trial_improvement_factor::Float64 = 0.5
    policy_interval::Union{Nothing, Float64} = nothing
    verbose::Bool = true
    policy_filename::String = "policy.out"
    pomdp_filename::String = "model.pomdpx"
end

function get_solver_options(solver::SARSOPSolver)
    options_list = AbstractString[]
    if solver.fast 
        push!(options_list, "--fast")
    end
    if solver.randomization
        push!(options_list, "--randomization")
    end
    push!(options_list, "--precision")
    push!(options_list, string(solver.precision))
    if solver.timeout != nothing
        push!(options_list, "--timeout")
        push!(options_list, string(solver.timeout))
    end
    if solver.memory != nothing
        push!(options_list, "--memory")
        push!(options_list, string(solver.memory))
    end
    push!(options_list, "--trial-improvement-factor")
    push!(options_list, string(solver.trial_improvement_factor))
    if solver.policy_interval != nothing
        push!(options_list, "--policy-interval")
        push!(options_list, string(solver.policy_interval))
    end
    return options_list
end

"""
    solve(solver, pomdp, policy)

Runs pomdpsol using the options in 'solver' on 'pomdp',
and writes out a .policy xml file specified by 'policy'.
"""
function POMDPs.solve(solver::SARSOPSolver, pomdp::POMDP; kwargs...)
    if !isempty(kwargs)
        @warn("Keyword args for solve(::SARSOPSolver, ::POMDP) are no longer supported. Use the options in the SARSOPSolver")
    end
    pomdp_file = POMDPFile(pomdp, solver.pomdp_filename, verbose=solver.verbose)
    options = get_solver_options(solver)
    if solver.verbose
        run(`$(pomdpsol()) $(pomdp_file.filename) --output $(solver.policy_filename) $options`)
    else
        success(`$(pomdpsol()) $(pomdp_file.filename) --output $(solver.policy_filename) $options`)
    end
    alphas = POMDPAlphas(solver.policy_filename)
    action_map = broadcast(x -> getindex(ordered_actions(pomdp), x), alphas.alpha_actions .+ 1)
    return AlphaVectorPolicy(pomdp, alphas.alpha_vectors, action_map)
end

"""
    solve(solver, momdp, policy)

Runs pomdpsol using the options in 'solver' on 'pomdp',
and writes out a .policy xml file specified by 'policy'.
"""
function POMDPs.solve(solver::SARSOPSolver, momdp::MOMDP; kwargs...)
    if !isempty(kwargs)
        @warn("Keyword args for solve(::SARSOPSolver, ::MOMDP) are no longer supported. Use the options in the SARSOPSolver")
    end
    pomdp_file = POMDPFile(momdp, solver.pomdp_filename, verbose=solver.verbose)
    options = SARSOP.get_solver_options(solver)
    if solver.verbose
        run(`$(SARSOP.pomdpsol()) $(pomdp_file.filename) --output $(solver.policy_filename) $options`)
    else
        success(`$(SARSOP.pomdpsol()) $(pomdp_file.filename) --output $(solver.policy_filename) $options`)
    end
    alphas = MOMDPAlphas(solver.policy_filename)
    action_map = broadcast(x -> getindex(ordered_actions(momdp), x), alphas.alpha_actions .+ 1)
    vis_state_map = broadcast(x -> getindex(ordered_states_x(momdp), x), alphas.alpha_visible_states .+ 1)
    
    return MOMDPAlphaVectorPolicy(momdp, alphas.alpha_vectors, action_map, vis_state_map)
end

POMDPs.solve(solver::SARSOPSolver, mdp::MDP) = mdp_error()

# utilities 

"""
    load_policy(pomdp::POMDP, file_name::AbstractString)

Load a policy from an xml file output by SARSOP.
"""
function load_policy(pomdp::POMDP, file_name::AbstractString)
    alphas = nothing
    if isfile(file_name)
        alphas = POMDPAlphas(file_name)
    else
        error("Policy file ", file_name, " does not exist")
    end
    action_map = broadcast(x -> getindex(ordered_actions(pomdp), x), alphas.alpha_actions .+ 1)
    return AlphaVectorPolicy(pomdp, alphas.alpha_vectors, action_map)
end

"""
    load_policy(momdp::MOMDP, file_name::AbstractString)

Load a policy from an xml file output by SARSOP.
"""
function load_policy(momdp::MOMDP, file_name::AbstractString)
    alphas = nothing
    if isfile(file_name)
        alphas = MOMDPAlphas(file_name)
    else
        error("Policy file ", file_name, " does not exist")
    end
    action_map = broadcast(x -> getindex(ordered_actions(momdp), x), alphas.alpha_actions .+ 1)
    vis_state_map = broadcast(x -> getindex(ordered_states_x(momdp), x), alphas.alpha_visible_states .+ 1)
    return MOMDPAlphaVectorPolicy(momdp, alphas.alpha_vectors, action_map, vis_state_map)
end

"""
    to_pomdpx(pomdp::POMDPFile)

Convert a .pomdp file to a .pomdpx file.
"""
function to_pomdpx(pomdp::POMDPFile)
    @assert(splitext(pomdp.filename)[2] == ".pomdp")
    run(`$(pomdpconvert()) $(pomdp.filename)`)
end

mdp_error() = error("SARSOP is designed to solve POMDPs and is not set up to solve MDPs; consider using DiscreteValueIteration.jl to solve MDPs.")

POMDPLinter.@POMDP_require solve(solver::SARSOPSolver, pomdp::POMDP) begin
    P = typeof(pomdp)
    S = statetype(P)
    A = actiontype(P)
    O = obstype(P)
    @req discount(::P)
    @subreq ordered_states(pomdp)
    @subreq ordered_actions(pomdp)
    @subreq ordered_observations(pomdp)
    @req transition(::P,::S,::A)
    @req reward(::P,::S,::A)
    @req stateindex(::P,::S)
    @req obsindex(::P,::O)
    @req observations(::P)
    @req observation(::P,::A,::S)
    @req actionindex(::P, ::A)
    @req actions(::P, ::S)
    as = actions(pomdp)
    ss = states(pomdp)
    a = first(as)
    s = first(ss)
    dist = transition(pomdp, s, a)
    D = typeof(dist)
    @req support(::D)
    @req pdf(::D,::S)
end
