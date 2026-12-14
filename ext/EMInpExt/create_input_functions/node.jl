function EMInp.input_map(::CSPandPV)
    return OrderedDict{String,Any}(
        "type" => x -> nameof(typeof(x)),
        "capacity" => capacity,
        "profile" => EMRP.profile,
        "OPEX_variable" => opex_var,
        "OPEX_fixed" => opex_fixed,
        "output" => EMInp.output_dict,
    )
end

function EMInp.add_additional_fields!(
    map::OrderedDict{String,Any},
    ::EMLI.AbstractBuildings,
)
    map["capacity"] = capacity
end
function EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::BioCHP)
    map["resource_electricity"] = EMLI.electricity_resource
end
