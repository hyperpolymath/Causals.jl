# SPDX-License-Identifier: MPL-2.0
"""
Mediation analysis: natural direct and indirect effects of a binary treatment through a
discrete mediator, by Pearl's mediation formula.
"""
module Mediation

using Statistics: mean

export natural_direct_effect, natural_indirect_effect

# E[Y | x, m] for both arms and P(m | x), P(m | x'), from data
function _mediation_tables(x::Symbol, m::Symbol, y::Symbol, data)
    xs, ms, ys = data[x], data[m], data[y]
    length(xs) == length(ms) == length(ys) ||
        throw(ArgumentError("$x, $m and $y must have the same length"))
    all(v -> v == 0 || v == 1, xs) || throw(ArgumentError("$x must be binary (0/1 or Bool)"))
    n1 = count(==(1), xs)
    n0 = length(xs) - n1
    (n1 > 0 && n0 > 0) || throw(ArgumentError("data must contain both treated and untreated units"))

    rows = map(unique(ms)) do level
        treated = [ys[i] for i in eachindex(xs, ms, ys) if xs[i] == 1 && ms[i] == level]
        control = [ys[i] for i in eachindex(xs, ms, ys) if xs[i] == 0 && ms[i] == level]
        (isempty(treated) || isempty(control)) && throw(ArgumentError(
            "mediator level $level appears in only one treatment arm, so the effect is not " *
            "identified; if $m is continuous, group it into a few levels first"))
        (y1=mean(treated), y0=mean(control), p1=length(treated) / n1, p0=length(control) / n0)
    end
    return rows
end

"""
    natural_direct_effect(treatment, mediator, outcome, data) -> Float64

NDE = Σ_m [E[Y | x, m] - E[Y | x', m]] P(m | x'): the effect of treatment on the outcome
with the mediator held at the value it takes without treatment.

`data` is indexed by column name. The treatment is binary (`Bool` or 0/1) and the mediator
is discrete.

# Assumptions
- No unmeasured confounding of treatment-outcome, treatment-mediator or mediator-outcome,
  and no mediator-outcome confounder that treatment affects.
- Every mediator level occurs in both arms (otherwise an `ArgumentError`).

This is a plug-in estimate from cell means, without a standard error.
"""
function natural_direct_effect(x::Symbol, m::Symbol, y::Symbol, data)
    return sum((r.y1 - r.y0) * r.p0 for r in _mediation_tables(x, m, y, data))
end

"""
    natural_indirect_effect(treatment, mediator, outcome, data) -> Float64

NIE = Σ_m E[Y | x, m] [P(m | x) - P(m | x')]: the effect on treated outcomes of moving the
mediator from its untreated to its treated distribution.

This is the "total" indirect effect, so `NDE + NIE` equals the total effect
`E[Y | x] - E[Y | x']` exactly. Pearl's "pure" version uses `E[Y | x', m]` and differs when
treatment and mediator interact. Same data and assumptions as [`natural_direct_effect`](@ref).
"""
function natural_indirect_effect(x::Symbol, m::Symbol, y::Symbol, data)
    return sum(r.y1 * (r.p1 - r.p0) for r in _mediation_tables(x, m, y, data))
end

end # module
