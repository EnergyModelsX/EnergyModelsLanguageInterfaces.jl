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

    # Create the node through the sampling constructor if the node has `sampling: true`
    fields = ["capacity", "profile", "OPEX_variable", "OPEX_fixed", "output"]
    if is_sampled(node_data, fields, id)
        args, kwargs = sampling_arguments(node_type, id, node_data, case_data)
        data = create_data(node_type, node_data, case_data, modeltype)
        n = CSPandPV(id, args...; data, kwargs...)
    else
        # Create the node with profiles for each output resource
        n = CSPandPV(
            id,
            resource_dict(Dict(node_data["capacity"]), 𝒫, 𝒯, dir_data),
            resource_dict(Dict(node_data["profile"]), 𝒫, 𝒯, dir_data),
            resource_dict(Dict(node_data["OPEX_variable"]), 𝒫, 𝒯, dir_data),
            resource_dict(Dict(node_data["OPEX_fixed"]), 𝒫, 𝒯, dir_data),
            resource_dict(Dict(node_data["output"]), 𝒫),
            create_data(node_type, node_data, case_data, modeltype),
        )
    end
    return n
end
function EMInp.create_single_node(
    node_type::Type{<:EMLI.AbstractBuildings},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Sampling a `Building` requires a Julia function and is hence not possible
    get(node_data, "sampling", false) == true && throw(
        ArgumentError(
            "The node `$(id)` of the type `$(nameof(node_type))` cannot be sampled from " *
            "input files, as the sampling of a `Building` requires a Julia function for " *
            "the demand. Please remove `sampling: true` and provide the field " *
            "`capacity` or create the node in Julia.",
        ),
    )
    return create_buildings(node_type, id, node_data, case_data, modeltype)
end

"""
    create_buildings(node_type::Type{<:EMLI.AbstractBuildings}, id, node_data::Dict, case_data::AbstractCaseData, modeltype::EnergyModel)

Return a buildings node of type `node_type` from the input data, without sampling.
"""
function create_buildings(
    node_type::Type{<:EMLI.AbstractBuildings},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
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
    # Extract the time structure, the resources, and the data
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)
    data = create_data(node_type, node_data, case_data, modeltype)

    # Create the node through the sampling constructor if the node has `sampling: true`
    # The constructor adds `EmissionsEnergy` to the data, hence the conversion of the vector
    if is_sampled(node_data, ["OPEX_variable", "OPEX_fixed", "input", "output"], id)
        args, kwargs = sampling_arguments(node_type, id, node_data, case_data)
        n = BioCHP(id, args...; data = convert(Vector{ExtensionData}, data), kwargs...)
    else
        # Add `EmissionsEnergy` if the data has no emission data, as the constructor does
        if !any(d -> isa(d, EmissionsData), data)
            data = ExtensionData[data..., EmissionsEnergy()]
        end

        # Create the node
        n = BioCHP(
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
    return n
end
function EMInp.create_single_node(
    node_type::Type{<:Union{PV,WindPower}},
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

    # Extract the fields that are not sampled
    cap = time_profile(node_data["capacity"], 𝒯, dir_data)
    opex_var = time_profile(node_data["OPEX_variable"], 𝒯, dir_data)
    opex_fixed = time_profile(node_data["OPEX_fixed"], 𝒯, dir_data)
    output = resource_dict(Dict(node_data["output"]), 𝒫)
    data = create_data(node_type, node_data, case_data, modeltype)

    # Create the node through the sampling constructor if the node has `sampling: true`
    if is_sampled(node_data, ["profile"], id)
        args, kwargs = sampling_arguments(node_type, id, node_data, case_data)
        n = node_type(id, cap, opex_var, opex_fixed, output, args...; data, kwargs...)
    else
        profile = time_profile(node_data["profile"], 𝒯, dir_data)
        n = node_type(id, cap, profile, opex_var, opex_fixed, output, data)
    end
    return n
end
function EMInp.create_single_node(
    node_type::Type{MultipleBuildingTypes},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
    storyline::AbstractStoryline,
    modeltype::EnergyModel,
)
    # Create the node through the sampling constructor if the node has `sampling: true`
    if is_sampled(node_data, ["capacity", "input"], id)
        args, kwargs = sampling_arguments(node_type, id, node_data, case_data)
        data = create_data(node_type, node_data, case_data, modeltype)
        n = MultipleBuildingTypes(id, args...; data, kwargs...)
    else
        n = create_buildings(node_type, id, node_data, case_data, modeltype)
    end
    return n
end
