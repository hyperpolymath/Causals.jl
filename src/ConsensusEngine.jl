# SPDX-License-Identifier: MPL-2.0
"""
ConsensusEngine: The Automated Inference Engine for Causals.jl.
Intended to combine Granger, Bradford Hill and counterfactual results in one report.
The combination itself is not implemented yet.
"""
module ConsensusEngine

using ..Granger
using ..BradfordHill
using ..Counterfactuals

export causal_consensus, ConsensusReport

struct ConsensusReport
    verdict::Symbol
    confidence::Float64
    contributing_tests::Vector{Symbol}
end

"""
    causal_consensus(data)

Not implemented: always throws an error.

Granger tests, Bradford Hill scores and counterfactual bounds answer different questions on
different scales, and this package has no validated rule for merging them into one verdict.
Run the methods separately and report each result.
"""
function causal_consensus(data)
    error("causal_consensus is not implemented: there is no validated rule for combining " *
          "these methods. Use granger_test, assess_causality and probability_of_necessity separately.")
end

end # module
