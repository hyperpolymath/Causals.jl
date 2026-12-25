# SPDX-License-Identifier: MPL-2.0
"""
Counterfactual reasoning using Structural Causal Models (SCMs).
Enables "But-for" analysis and probability of necessity/sufficiency.
"""
module Counterfactuals

using ..CausalDAG
using ..DoCalculus
using Graphs: topological_sort_by_dfs, inneighbors

export counterfactual_query, probability_of_necessity, probability_of_sufficiency
export counterfactual, twin_network, probability_of_necessity_and_sufficiency

"""
    counterfactual_query(g, evidence, intervention, target; equations)

Value `target` would have taken for this unit under `do(intervention)`, given the
observed `evidence`. Uses Pearl's three steps: abduction, action, prediction.

`equations` maps each node to a function `f(parents::Dict{Symbol,Any})` giving its
value from its parents.

# Assumptions
- `g` is the true causal graph and `equations` are the true structural equations.
- Noise is additive: `node = f(parents) + noise`. This is what lets the unit's noise be
  recovered from `evidence`.

Throws an `ArgumentError` if an equation or an observation that the answer depends on is
missing: without them the query is not identified.

# Example
```julia
g = CausalGraph([:X, :M, :Y]); add_edge!(g, :X, :M); add_edge!(g, :M, :Y)
equations = Dict(:M => pa -> 2pa[:X], :Y => pa -> 3pa[:M])
# noise is 0.5 on M and 1.0 on Y, so Y would have been 3 * 0.5 + 1.0
counterfactual_query(g, Dict(:X => 1.0, :M => 2.5, :Y => 8.5), Dict(:X => 0.0), :Y; equations)  # 2.5
```
"""
function counterfactual_query(g::CausalGraph, e::Dict, x::Dict, y::Symbol;
                              equations::AbstractDict=Dict{Symbol,Function}())
    for v in Iterators.flatten((keys(x), (y,)))
        haskey(g.name_to_index, v) || throw(ArgumentError("$v is not a node of the graph"))
    end
    observed(v) = haskey(e, v) ? e[v] :
        throw(ArgumentError("the query needs an observed value for $v in the evidence"))

    # Only the target and its ancestors matter
    needed = union(ancestors(g, y), Set([y]))
    values = Dict{Symbol,Any}()
    changed = Set{Symbol}()   # nodes the intervention can reach
    for i in topological_sort_by_dfs(g.graph)
        v = g.names[i]
        v in needed || continue
        parents = [g.names[j] for j in inneighbors(g.graph, i)]
        if haskey(x, v)                                  # action
            values[v] = x[v]
            push!(changed, v)
        elseif any(in(changed), parents)
            haskey(equations, v) || throw(ArgumentError("the query needs a structural equation for $v"))
            factual = Dict{Symbol,Any}(p => observed(p) for p in parents)
            noise = observed(v) - equations[v](factual)  # abduction
            under_do = Dict{Symbol,Any}(p => (haskey(values, p) ? values[p] : observed(p)) for p in parents)
            values[v] = equations[v](under_do) + noise   # prediction
            push!(changed, v)
        elseif haskey(e, v)                              # not affected: keeps its observed value
            values[v] = e[v]
        end
    end
    return haskey(values, y) ? values[y] : observed(y)
end

# P(y | x) and P(y | x') from binary data
function _outcome_rates(x::Symbol, y::Symbol, data)
    xs, ys = data[x], data[y]
    length(xs) == length(ys) || throw(ArgumentError("$x and $y must have the same length"))
    all(v -> v == 0 || v == 1, xs) || throw(ArgumentError("$x must be binary (0/1 or Bool)"))
    all(v -> v == 0 || v == 1, ys) || throw(ArgumentError("$y must be binary (0/1 or Bool)"))
    n1 = count(==(1), xs)
    n0 = length(xs) - n1
    (n1 > 0 && n0 > 0) || throw(ArgumentError("data must contain both treated and untreated units"))
    p1 = count(i -> xs[i] == 1 && ys[i] == 1, eachindex(xs, ys)) / n1
    p0 = count(i -> xs[i] == 0 && ys[i] == 1, eachindex(xs, ys)) / n0
    return p1, p0
end

function _bounds(lower, upper, p1, p0, monotonic)
    monotonic || return (lower=lower, upper=upper)
    p1 >= p0 || throw(ArgumentError(
        "the data contradict monotonicity: P(y|x) = $p1 is below P(y|x') = $p0"))
    return (lower=lower, upper=lower)
end

"""
    probability_of_necessity(x, y, data; monotonic=false) -> (lower, upper)

Bounds on PN = P(y_x' = 0 | x, y): among treated units with the outcome, the probability
that the outcome would not have occurred without treatment.

`data[x]` and `data[y]` are binary vectors (`Bool` or 0/1).

# Assumptions
- Treatment is unconfounded (exogenous), as in a randomised trial.
- PN is not identified from such data alone, so the result is the Tian-Pearl (2000) bounds:
  `max(0, (p1 - p0) / p1) <= PN <= min(1, (1 - p0) / p1)`, with `p1 = P(y|x)`, `p0 = P(y|x')`.
- With `monotonic=true` (treatment never prevents the outcome) PN is identified and equals
  the lower bound, so `lower == upper`.

The bounds use sample proportions and do not include sampling error.
"""
function probability_of_necessity(x::Symbol, y::Symbol, data; monotonic::Bool=false)
    p1, p0 = _outcome_rates(x, y, data)
    p1 > 0 || throw(ArgumentError("PN is undefined: no treated unit has the outcome"))
    return _bounds(max(0.0, (p1 - p0) / p1), min(1.0, (1 - p0) / p1), p1, p0, monotonic)
end

"""
    probability_of_sufficiency(x, y, data; monotonic=false) -> (lower, upper)

Bounds on PS = P(y_x = 1 | x', y'): among untreated units without the outcome, the
probability that treatment would have produced it.

Same data and assumptions as [`probability_of_necessity`](@ref). The bounds are
`max(0, (p1 - p0) / (1 - p0)) <= PS <= min(1, p1 / (1 - p0))`.
"""
function probability_of_sufficiency(x::Symbol, y::Symbol, data; monotonic::Bool=false)
    p1, p0 = _outcome_rates(x, y, data)
    p0 < 1 || throw(ArgumentError("PS is undefined: every untreated unit has the outcome"))
    return _bounds(max(0.0, (p1 - p0) / (1 - p0)), min(1.0, p1 / (1 - p0)), p1, p0, monotonic)
end

"""
    counterfactual(g, target, intervention::Pair, observations; equations)

Three-step abduction-action-prediction. `equations` is a `Dict{Symbol,Function}`
keyed by node, each `(parents::Dict, noise::Dict) -> value`. Returns the
counterfactual value of `target` under the supplied intervention.
"""
function counterfactual(g::CausalGraph,
                        target::Symbol,
                        intervention::Pair{Symbol,<:Any},
                        observations::Dict{Symbol,<:Any};
                        equations::Dict{Symbol,Function}=Dict{Symbol,Function}())
    int_var, int_val = intervention
    noise = Dict{Symbol,Any}()
    if haskey(equations, target)
        # Abduction: recover noise on target from observation if present.
        if haskey(observations, target) && haskey(equations, int_var)
            base = equations[target](Dict(int_var => get(observations, int_var, 0.0)), noise)
            noise[Symbol("U_$(target)")] = observations[target] - base
        end
        # Action+Prediction: evaluate target with intervention.
        return equations[target](Dict(int_var => int_val), noise)
    end
    return nothing
end

"""
    twin_network(g::CausalGraph)

Build the twin-network graph used for counterfactual identification: a copy
of `g` paired with primed counterparts of every node. Edges within each copy
are preserved; exogenous noise nodes (none here) would be shared.
"""
function twin_network(g::CausalGraph)
    prime = [Symbol(string(n, "'")) for n in g.names]
    return CausalGraph(vcat(g.names, prime))
end

"""
    probability_of_necessity_and_sufficiency(x, y, data; monotonic=false) -> (lower, upper)

Bounds on PNS = P(y_x = 1, y_x' = 0): the probability that a unit has the outcome if
treated and not otherwise.

Same data and assumptions as [`probability_of_necessity`](@ref). The bounds are
`max(0, p1 - p0) <= PNS <= min(p1, 1 - p0)`.
"""
function probability_of_necessity_and_sufficiency(x::Symbol, y::Symbol, data; monotonic::Bool=false)
    p1, p0 = _outcome_rates(x, y, data)
    return _bounds(max(0.0, p1 - p0), min(p1, 1 - p0), p1, p0, monotonic)
end

end # module
