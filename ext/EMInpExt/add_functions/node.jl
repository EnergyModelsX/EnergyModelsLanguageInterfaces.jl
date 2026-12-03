function EMInp.create_single_node(
    node_type::Type{CSPandPV},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node with profiles for each output resource
    return CSPandPV(
        id,
        resource_dict(Dict(node_data["capacity"]), 𝒫, 𝒯, dir_data),
        resource_dict(Dict(node_data["profile"]), 𝒫, 𝒯, dir_data),
        resource_dict(Dict(node_data["OPEX_variable"]), 𝒫, 𝒯, dir_data),
        resource_dict(Dict(node_data["OPEX_fixed"]), 𝒫, 𝒯, dir_data),
        resource_dict(Dict(node_data["output"]), 𝒫),
        create_data(node_type, node_data, case_data, modeltype),
    )
end
function EMInp.create_single_node(
    node_type::Type{<:EMLI.AbstractBuildings},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Create the node with profiles for each input resource
    return node_type(
        id,
        resource_dict(Dict(node_data["capacity"]), 𝒫, 𝒯, dir_data),
        resource_dict(Dict(node_data["penalty_surplus"]), 𝒫, 𝒯, dir_data),
        resource_dict(Dict(node_data["penalty_deficit"]), 𝒫, 𝒯, dir_data),
        resource_dict(Dict(node_data["input"]), 𝒫),
        create_data(node_type, node_data, case_data, modeltype),
    )
end
function EMInp.create_single_node(
    node_type::Type{BioCHP},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # Add `EmissionsEnergy` if the data has no emission data, as the constructor does
    data = create_data(node_type, node_data, case_data, modeltype)
    if !any(d -> isa(d, EmissionsData), data)
        data = ExtensionData[data..., EmissionsEnergy()]
    end

    # Create the node
    return BioCHP(
        id,
        time_profile(node_data["capacity"], 𝒯, dir_data),
        match_resource(node_data["resource_electricity"], 𝒫),
        time_profile(node_data["OPEX_variable"], 𝒯, dir_data),
        time_profile(node_data["OPEX_fixed"], 𝒯, dir_data),
        bio_dict(Dict(node_data["input"]), 𝒫, id),
        resource_dict(Dict(node_data["output"]), 𝒫),
        data,
    )
end
