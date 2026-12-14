"""
    is_sampled(node_data::Dict, fields::Vector{String}, id)

Return whether a node is created through its sampling constructor, that is, whether its
field `sampling` is equal to `true` (*e.g.*, `true` or `1`). The `fields`, which are created
by the sampling, are ignored in this case. Throws an `ArgumentError` if neither the flag nor
all `fields` are given.
"""
function is_sampled(node_data::Dict, fields::Vector{String}, id)
    # A node with the field `sampling: true` is sampled, its sampled fields are ignored
    get(node_data, "sampling", false) == true && return true
    fields_missing = filter(field -> !haskey(node_data, field), fields)
    isempty(fields_missing) || throw(
        ArgumentError(
            "The node `$(id)` has neither the field `sampling: true` nor the field(s) " *
            "`$(join(fields_missing, "`, `"))`. Please provide either the flag or the " *
            "field(s).",
        ),
    )
    return false
end

"""
    sampling_arguments(node_type::Type{PV}, id, node_data::Dict, case_data::AbstractCaseData)
    sampling_arguments(node_type::Type{WindPower}, id, node_data::Dict, case_data::AbstractCaseData)
    sampling_arguments(node_type::Type{CSPandPV}, id, node_data::Dict, case_data::AbstractCaseData)
    sampling_arguments(node_type::Type{MultipleBuildingTypes}, id, node_data::Dict, case_data::AbstractCaseData)
    sampling_arguments(node_type::Type{BioCHP}, id, node_data::Dict, case_data::AbstractCaseData)

Return the positional and keyword arguments of the sampling constructor of `node_type`
from the fields with the prefix `sampling_` of the input data.
"""
function sampling_arguments(
    node_type::Type{PV},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
)
    params = PVParameters(
        node_data["sampling_latitude"],
        node_data["sampling_longitude"];
        node_kwargs(
            node_data,
            "sampling_loss" => :loss,
            "sampling_technology" => :pvtechchoice,
            "sampling_mounting_place" => :mountingplace,
            "sampling_optimal_angles" => :optimalangles,
            "sampling_use_horizon" => :usehorizon,
        )...,
    )
    args = (
        sampling_time(node_data, "sampling_time_start", id),
        sampling_time(node_data, "sampling_time_end", id),
        params,
    )
    kwargs = (data_path = cache_folder(node_data, id, case_data),)
    return args, kwargs
end
function sampling_arguments(
    node_type::Type{WindPower},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
)
    params = WindFarmParameters(
        string(get(node_data, "sampling_farm_id", id)),
        node_data["sampling_latitude"],
        node_data["sampling_longitude"],
        node_data["sampling_turbine_height"];
        node_kwargs(
            node_data,
            "sampling_orientation" => :orientation,
            "sampling_shape" => :shape,
            "sampling_method" => :method,
            "sampling_source" => :source,
            "sampling_turbine_power_curve" => :turbine_power_curve,
            "sampling_sigma" => :sigma,
            "sampling_wake_loss" => :wakeloss,
        )...,
    )
    args = (
        sampling_time(node_data, "sampling_time_start", id),
        sampling_time(node_data, "sampling_time_end", id),
        params,
    )
    kwargs = (data_path = cache_folder(node_data, id, case_data),)
    return args, kwargs
end
function sampling_arguments(
    node_type::Type{CSPandPV},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
)
    args = (
        payload(node_data, case_data),
        sampling_time(node_data, "sampling_time_start", id),
        sampling_time(node_data, "sampling_time_end", id),
        resource_map(node_data, case_data),
    )
    kwargs = (;
        data_location = cache_folder(node_data, id, case_data),
        node_kwargs(node_data, "sampling_overwrite_cache" => :overwrite_saved_data)...,
    )
    return args, kwargs
end
function sampling_arguments(
    node_type::Type{MultipleBuildingTypes},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    args = (
        payload(node_data, case_data),
        sampling_time(node_data, "sampling_time_start", id),
        sampling_time(node_data, "sampling_time_end", id),
        String.(node_data["sampling_building_types"]),
        resource_map(node_data, case_data),
        𝒯,
        resource_dict(Dict(node_data["penalty_surplus"]), 𝒫, 𝒯, dir_data),
        resource_dict(Dict(node_data["penalty_deficit"]), 𝒫, 𝒯, dir_data),
    )
    kwargs = (;
        data_location = cache_folder(node_data, id, case_data),
        node_kwargs(node_data, "sampling_overwrite_cache" => :overwrite_saved_data)...,
    )
    return args, kwargs
end
function sampling_arguments(
    node_type::Type{BioCHP},
    id,
    node_data::Dict,
    case_data::AbstractCaseData,
)
    # Extract the time structure and the resources
    𝒯 = get_time_struct(case_data)
    𝒫 = get_products(case_data)
    dir_data = data_path(case_data)

    # The sampling requires a single value for the capacity and `ResourceHeat`s as heat
    cap = time_profile(node_data["capacity"], 𝒯, dir_data)
    isa(cap, FixedProfile) || throw(
        ArgumentError(
            "The field `capacity` of the node `$(id)` must be a single number, as the " *
            "node is sampled.",
        ),
    )
    heat_ratios = resource_dict(Dict(node_data["sampling_heat_output_ratios"]), 𝒫)
    𝒫ⁿᵒᵗ = [p.id for p ∈ keys(heat_ratios) if !isa(p, ResourceHeat)]
    !isempty(𝒫ⁿᵒᵗ) && throw(
        ArgumentError(
            "The resource(s) `$(join(𝒫ⁿᵒᵗ, "`, `"))` of the field " *
            "`sampling_heat_output_ratios` of the node `$(id)` must be of the type " *
            "`ResourceHeat`.",
        ),
    )
    args = (
        bio_dict(Dict(node_data["sampling_mass_fractions"]), 𝒫, id),
        heat_ratios,
        match_resource(node_data["resource_electricity"], 𝒫),
    )

    # Add the investment arguments of the constructor of the extension `EMIExt`
    inv_fields =
        ["sampling_invest_capacity_initial", "sampling_invest_capacity_max_installed"]
    inv_given = filter(field -> haskey(node_data, field), inv_fields)
    if isempty(inv_given)
        args = (cap, args...)
    elseif length(inv_given) == length(inv_fields)
        isnothing(Base.get_extension(EMLI, :EMIExt)) && throw(
            ArgumentError(
                "The investment fields of the node `$(id)` require that " *
                "`EnergyModelsInvestments` is loaded.",
            ),
        )
        inv_args = Tuple(time_profile(node_data[field], 𝒯, dir_data) for field ∈ inv_fields)
        args = (cap, inv_args..., args...)
    else
        throw(
            ArgumentError(
                "The node `$(id)` must include either both or none of the fields " *
                "`$(join(inv_fields, "`, `"))`.",
            ),
        )
    end
    kwargs = path_kwargs(node_data, case_data, "sampling_library_path" => :libpath)
    return args, kwargs
end
