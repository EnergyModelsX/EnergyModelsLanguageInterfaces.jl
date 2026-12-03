"""
    bio_dict(dict::Dict, 𝒫::Vector{<:Resource}, id)

Return the dictionary of resources and values from the input data. Throws an `ArgumentError`
if a resource is not a `ResourceBio`.
"""
function bio_dict(dict::Dict, 𝒫::Vector{<:Resource}, id)
    # Only `ResourceBio`s are allowed as keys
    res_dict = resource_dict(dict, 𝒫)
    𝒫ⁿᵒᵗ = [p.id for p ∈ keys(res_dict) if !isa(p, ResourceBio)]
    !isempty(𝒫ⁿᵒᵗ) && throw(
        ArgumentError(
            "The resource(s) `$(join(𝒫ⁿᵒᵗ, "`, `"))` of the node `$(id)` must be of " *
            "the type `ResourceBio`.",
        ),
    )
    return res_dict
end
