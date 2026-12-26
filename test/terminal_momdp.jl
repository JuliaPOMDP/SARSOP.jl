# MOMDP with known values. x = 1 stays with probability 0.25 and moves to x = 2 with probability
# 0.75, x = 2 is never left, and y never changes. The reward is x, also in terminal states, where
# it must not be collected.
struct TerminalMOMDP <: MOMDP{Int,Int,Int,Int}
    terminals::Vector{Tuple{Int,Int}}
end

POMDPs.isterminal(m::TerminalMOMDP, s::Tuple{Int,Int}) = s in m.terminals
POMDPs.discount(::TerminalMOMDP) = 0.9
POMDPs.actions(::TerminalMOMDP) = 1:2
POMDPs.actionindex(::TerminalMOMDP, a::Int) = a
POMDPs.observations(::TerminalMOMDP) = 1:2
POMDPs.obsindex(::TerminalMOMDP, o::Int) = o
POMDPs.observation(::TerminalMOMDP, a::Int, sp::Tuple{Int,Int}) = Deterministic(1)
POMDPs.reward(::TerminalMOMDP, s::Tuple{Int,Int}, a::Int) = Float64(s[1])
MOMDPs.states_x(::TerminalMOMDP) = 1:2
MOMDPs.states_y(::TerminalMOMDP) = 1:2
MOMDPs.stateindex_x(::TerminalMOMDP, x::Int) = x
MOMDPs.stateindex_x(::TerminalMOMDP, s::Tuple{Int,Int}) = s[1]
MOMDPs.stateindex_y(::TerminalMOMDP, y::Int) = y
MOMDPs.stateindex_y(::TerminalMOMDP, s::Tuple{Int,Int}) = s[2]
MOMDPs.initialstate_x(::TerminalMOMDP) = Deterministic(1)
MOMDPs.initialstate_y(::TerminalMOMDP, x::Int) = Uniform(1:2)
MOMDPs.is_x_prime_dependent_on_y(::TerminalMOMDP) = false
MOMDPs.transition_x(::TerminalMOMDP, s::Tuple{Int,Int}, a::Int) =
    s[1] == 1 ? SparseCat([1, 2], [0.25, 0.75]) : Deterministic(2)
MOMDPs.transition_y(::TerminalMOMDP, s::Tuple{Int,Int}, a::Int, xp::Int) = Deterministic(s[2])

@testset "MOMDP terminal states" begin
    # Value of (1, y) from V1 = 1 + 0.9 * (0.25 * V1 + 0.75 * V2), where V2 is 2 / (1 - 0.9) = 20,
    # or 0 if (2, y) is terminal
    v_live = (1 + 0.9 * 0.75 * 20) / (1 - 0.9 * 0.25)
    v_stop = 1 / (1 - 0.9 * 0.25)
    for (terminals, known) in (
        [] => v_live,
        [(2, 1), (2, 2)] => v_stop,
        [(2, 1)] => (v_stop + v_live) / 2,
        [(1, 1)] => v_live / 2,
        [(1, 2)] => v_live / 2,
    )
        m = TerminalMOMDP(terminals)
        # The other tests share the model and policy files in the working directory
        policy = cd(mktempdir()) do
            solve(SARSOPSolver(precision=1e-5, timeout=10.0, verbose=false), m)
        end
        @test value(policy, initialstate(m)) ≈ known atol=1e-3
    end
end
