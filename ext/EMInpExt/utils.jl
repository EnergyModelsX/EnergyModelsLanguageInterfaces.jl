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

"""
    sampling_time(node_data::Dict, field::String, id)

Return the entry `field` of `node_data` as `DateTime`.
"""
function sampling_time(node_data::Dict, field::String, id)
    val = node_data[field]
    isa(val, DateTime) && return val
    isa(val, Date) && return DateTime(val)
    isa(val, AbstractString) && return DateTime(val)
    throw(
        ArgumentError(
            "The field `$(field)` of the node `$(id)` must be a date, a date with time, " *
            "or a string.",
        ),
    )
end

"""
    node_kwargs(node_data::Dict, names::Pair{String,Symbol}...)

Return the keyword arguments for the entries `names` of `node_data` that are given.
"""
function node_kwargs(node_data::Dict, names::Pair{String,Symbol}...)
    return (;
        (kw => node_data[field] for (field, kw) ∈ names if haskey(node_data, field))...
    )
end

"""
    cache_folder(node_data::Dict, id, case_data::AbstractCaseData)

Return the absolute path of the cache folder of the sampling, which is the field
`sampling_cache_folder` of `node_data` or the folder `id` within the folder of the input
data if the field is missing.
"""
function cache_folder(node_data::Dict, id, case_data::AbstractCaseData)
    folder = get(node_data, "sampling_cache_folder", string(id))
    return normpath(joinpath(data_path(case_data), folder))
end

"""
    path_kwargs(node_data::Dict, case_data::AbstractCaseData, names::Pair{String,Symbol}...)

Return the keyword arguments for the entries `names` of `node_data` that are given, as
absolute paths.
"""
function path_kwargs(
    node_data::Dict,
    case_data::AbstractCaseData,
    names::Pair{String,Symbol}...,
)
    dir_data = data_path(case_data)
    return (;
        (
            kw => normpath(joinpath(dir_data, node_data[field])) for
            (field, kw) ∈ names if haskey(node_data, field)
        )...
    )
end

"""
    payload(node_data::Dict, case_data::AbstractCaseData)

Return the content of the JSON file given by the field `sampling_payload_file`.
"""
function payload(node_data::Dict, case_data::AbstractCaseData)
    file = normpath(joinpath(data_path(case_data), node_data["sampling_payload_file"]))
    return JSON.parsefile(file; dicttype = Dict{String,Any})
end

"""
    resource_map(node_data::Dict, case_data::AbstractCaseData)

Return the map from the keys of the field `sampling_resource_map` to the resources of the
case.
"""
function resource_map(node_data::Dict, case_data::AbstractCaseData)
    𝒫 = get_products(case_data)
    return Dict{String,Resource}(
        string(key) => match_resource(p_id, 𝒫) for
        (key, p_id) ∈ node_data["sampling_resource_map"]
    )
end
