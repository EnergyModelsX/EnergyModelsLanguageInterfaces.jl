function EMInp.create_single_resource(
    res_type::Type{ResourceBio},
    p_data::Dict,
    dir_data::String,
    id,
    𝒯::TimeStructure,
    storyline::AbstractStoryline,
    case_type::EMInp.AbstractInputCase,
)
    return ResourceBio(
        id,
        string(p_data["bio_type"]),
        Float64(p_data["moisture"]),
        p_data["co2_intensity"],
    )
end
