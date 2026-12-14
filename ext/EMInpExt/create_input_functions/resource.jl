function EMInp.input_map(::ResourceBio)
    return OrderedDict{String,Any}(
        "type" => x -> nameof(typeof(x)),
        "co2_intensity" => co2_int,
        "bio_type" => EMLI.bio_type,
        "moisture" => EMLI.moisture,
    )
end
