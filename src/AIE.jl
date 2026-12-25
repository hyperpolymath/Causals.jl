# SPDX-License-Identifier: MPL-2.0
"""
Applied Information Economics (AIE) implementation based on Hubbard's framework.
Focuses on the Value of Information (VoI) and reducing uncertainty in causal models.
"""
module AIE

using Distributions: Normal, quantile
using Statistics: mean, var

export evoi, reduce_uncertainty

"""
    evoi(opportunity_loss, prob_of_wrong_decision)
Calculates the Expected Value of Information. 
Helps determine if further investigation/data collection is economically justified.
"""
function evoi(loss::Float64, p_wrong::Float64)
    println("Calculating EVOI for decision node... 💰")
    return loss * p_wrong
end

"""
    reduce_uncertainty(prior, data) -> (lower, upper)

Update a calibrated 90% interval with measurements, and return the new 90% interval.

`prior` has fields `lower` and `upper`; `data` holds at least two measurements of the
quantity.

# Assumptions
- The prior is normal, with `prior` as its central 90% interval.
- Measurements are independent, unbiased and roughly normal. Their variance is estimated
  from `data` and then treated as known, which is optimistic for very small samples.
"""
function reduce_uncertainty(prior, data::AbstractVector{<:Real})
    prior.lower < prior.upper || throw(ArgumentError("prior.lower must be below prior.upper"))
    length(data) >= 2 || throw(ArgumentError("need at least two measurements"))
    s2 = var(data)
    s2 > 0 || throw(ArgumentError("measurements are all equal, so their error cannot be estimated"))
    z = quantile(Normal(), 0.95)
    prior_mean = (prior.lower + prior.upper) / 2
    prior_precision = (2z / (prior.upper - prior.lower))^2
    data_precision = length(data) / s2
    precision = prior_precision + data_precision
    centre = (prior_precision * prior_mean + data_precision * mean(data)) / precision
    half = z / sqrt(precision)
    return (lower=centre - half, upper=centre + half)
end

end # module
