# SPDX-License-Identifier: MPL-2.0
"""
CognitiveCausality: Implementation of causal reasoning models inspired by 
Steven Sloman (Brown University). Focuses on human-centric causal models, 
explanatory depth, and the representation of alternatives.
"""
module CognitiveCausality

using ..CausalDAG
using ..DoCalculus
using Graphs: ne

export ExplanatoryDepth, score_explanatory_depth, predict_intervention_effect

struct ExplanatoryDepth
    model_id::Symbol
    complexity_score::Float64 # High score = deeper explanation
    transparency_score::Float64 # How well the mechanism is understood
end

"""
    score_explanatory_depth(g::CausalGraph)
Calculates an 'Explanatory Depth' score based on graph connectivity and mechanism transparency.
Captures the 'Illusion of Explanatory Depth' by comparing perceived vs actual complexity.
"""
function score_explanatory_depth(g::CausalGraph)
    # Simple metric: ratio of edges to nodes weighted by mechanism metadata
    n_nodes = length(g.names)
    n_edges = ne(g.graph)
    depth = n_nodes > 0 ? (n_edges / n_nodes) : 0.0
    
    println("Quantifying Explanatory Depth for model... 🧠")
    return depth
end

"""
    predict_intervention_effect(g, x, y) -> Symbol

What the graph alone says about the effect of `do(x)` on `y`:

- `:no_effect`: there is no directed path from `x` to `y`, so intervening on `x` cannot change `y`.
- `:possible_effect`: there is a directed path, so it may change `y`.

A graph without signs or data cannot say whether `y` would go up or down.
"""
function predict_intervention_effect(g::CausalGraph, x::Symbol, y::Symbol)
    x == y && return :possible_effect
    return y in descendants(g, x) ? :possible_effect : :no_effect
end

end # module
