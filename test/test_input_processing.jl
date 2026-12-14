const EMInpExt = Base.get_extension(EMLI, :EMInpExt)

# Declare all resources of the cases
power = ResourceCarrier("Power", 0.0)
heat = ResourceCarrier("Heat", 0.0)
heat_dh = ResourceHeat("HeatDH", 80.0, 40.0)
co2 = ResourceEmit("CO₂", 1.0)
bio = ResourceBio("BioStem", "spruce_stem", 0.4, 0.1)

"""
    inp_case(n::EMB.Node)

Create the `Case` and `modeltype` for the tests of the extension `EMInpExt` with the node
`n`. The node is connected to an availability node through `Direct` links, as the nodes
are only read from and written to input files.
"""
function inp_case(n::EMB.Node)
    𝒯 = TwoLevel(2, 1, SimpleTimes(4, 1))
    𝒫 = [power, heat, co2, bio]
    modeltype = OperationalModel(
        Dict(co2 => FixedProfile(100)),
        Dict(co2 => FixedProfile(0)),
        co2,
    )
    av = GenAvailability("av", 𝒫)
    ℒ = Link[]
    has_output(n) && push!(ℒ, Direct("n-av", n, av, Linear()))
    has_input(n) && push!(ℒ, Direct("av-n", av, n, Linear()))
    return Case(𝒯, 𝒫, [EMB.Node[n, av], ℒ]), modeltype
end

# Read the case written to input files and return the node with the id `id`
function inp_round_trip(case, modeltype, id)
    dir = mktempdir()
    create_input_files(case, modeltype, dir; casename = "case_emli")
    case_inp, _ =
        setup_case(dir, OperationalModel, get_time_struct(case), BaseCase("case_emli"))
    return only(filter(n -> n.id == id, get_nodes(case_inp))), get_products(case_inp)
end

# Compare all fields of two nodes, except for the fields `skip`
same_fields(a, b; skip = ()) =
    all(getproperty(a, f) == getproperty(b, f) for f ∈ fieldnames(typeof(a)) if f ∉ skip)

# Compare the profiles of two dictionaries in all operational periods
same_profiles(a::Dict, b::Dict, 𝒯) =
    keys(a) == keys(b) && all(a[p][t] == b[p][t] for p ∈ keys(a) for t ∈ 𝒯)

# Profiles and nodes of the tests
prof = OperationalProfile([0.1, 0.5, 0.8, 0.2])
prof_data = Dict("type" => "operational", "values" => [0.1, 0.5, 0.8, 0.2])
ndr_node(ndr_type) =
    ndr_type(
        "ndr",
        FixedProfile(10),
        prof,
        FixedProfile(1),
        FixedProfile(2),
        Dict(power => 1),
    )
csp_pv = CSPandPV(
    "csp_pv",
    Dict(power => FixedProfile(5), heat => FixedProfile(8)),
    Dict(power => prof, heat => FixedProfile(0.5)),
    Dict(power => FixedProfile(1), heat => FixedProfile(2)),
    Dict(power => FixedProfile(3), heat => FixedProfile(4)),
    Dict(power => 1, heat => 1),
)
bld_node(bld_type) = bld_type(
    "building",
    Dict(heat => prof, power => FixedProfile(2)),
    Dict(heat => FixedProfile(0), power => FixedProfile(0)),
    Dict(heat => FixedProfile(100), power => FixedProfile(200)),
    Dict(heat => 1, power => 1),
)
chp = BioCHP(
    "chp",
    FixedProfile(10),
    power,
    FixedProfile(1),
    FixedProfile(2),
    Dict(bio => 2.5),
    Dict(power => 1, heat => 0.8),
)
@testset "Input processing" begin
    @testset "ResourceBio" begin
        # Test that the resource is created from the input data
        # - EMInp.create_single_resource(res_type::Type{ResourceBio}, p_data::Dict, dir_data::String, id, 𝒯::TimeStructure, storyline::AbstractStoryline, case_type::EMInp.AbstractInputCase)
        @testset "Reading" begin
            p_data = Dict(
                "type" => "ResourceBio",
                "co2_intensity" => 0.1,
                "bio_type" => "spruce_stem",
                "moisture" => 0.4,
            )
            res_type = EMInp.RESOURCE_MAP[p_data["type"]]
            𝒯 = TwoLevel(2, 1, SimpleTimes(4, 1))
            args = (p_data, "", "BioStem", 𝒯, BaseStoryline(), BaseCase("case"))
            @test EMInp.create_single_resource(res_type, args...) == bio
        end

        # Test that the resource is written to input files and read again
        # - EMInp.input_map(::ResourceBio)
        @testset "Writing" begin
            case, modeltype = inp_case(chp)
            _, 𝒫 = inp_round_trip(case, modeltype, "chp")
            @test only(filter(p -> p.id == "BioStem", 𝒫)) == bio
        end
    end

    @testset "PV" begin
        case, modeltype = inp_case(ndr_node(PV))
        𝒯 = get_time_struct(case)

        # Test that the node is created from the input data without a warning
        # - EMInp.create_single_node(node_type::Type{<:Union{PV,WindPower}}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        @testset "Reading" begin
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)
            node_data = Dict(
                "type" => "PV",
                "capacity" => 10,
                "profile" => prof_data,
                "OPEX_variable" => 1,
                "OPEX_fixed" => 2,
                "output" => Dict("Power" => 1),
            )
            node_type = EMInp.NODE_MAP[node_data["type"]]
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = @test_logs EMInp.create_single_node(node_type, "ndr", args...)
            n_ref = get_nodes(case)[1]
            @test typeof(n) == typeof(n_ref)
            @test same_fields(n, n_ref; skip = (:profile,))
            @test all(EMRP.profile(n, t) == EMRP.profile(n_ref, t) for t ∈ 𝒯)
        end

        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::AbstractNonDisRES)
        @testset "Writing" begin
            n, _ = inp_round_trip(case, modeltype, "ndr")
            n_ref = get_nodes(case)[1]
            @test typeof(n) == typeof(n_ref)
            @test capacity(n) == capacity(n_ref)
            @test all(EMRP.profile(n, t) == EMRP.profile(n_ref, t) for t ∈ 𝒯)
            @test opex_var(n) == opex_var(n_ref)
            @test opex_fixed(n) == opex_fixed(n_ref)
            @test outputs(n, power) == 1
            @test isempty(EMB.node_data(n))
        end

        @testset "Sampling" begin
            dir = mktempdir()
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype; data_path = dir)
            node_data = Dict(
                "type" => "PV",
                "capacity" => 10,
                "OPEX_variable" => 1,
                "OPEX_fixed" => 2,
                "output" => Dict("Power" => 1),
                "sampling" => true,
                "sampling_time_start" => Date(2022, 5, 1),
                "sampling_time_end" => "2022-05-01T03:00:00",
                "sampling_latitude" => 52.0,
                "sampling_longitude" => 5.0,
                "sampling_loss" => 10.0,
                "sampling_technology" => "CIS",
                "sampling_mounting_place" => "building",
                "sampling_optimal_angles" => false,
                "sampling_use_horizon" => false,
                "sampling_cache_folder" => "cache",
            )

            # Test that the arguments of the sampling constructor are created from the fields
            # with the prefix `sampling_`
            # - EMInpExt.sampling_arguments(node_type::Type{PV}, id, node_data::Dict, case_data::AbstractCaseData)
            args, kwargs = EMInpExt.sampling_arguments(PV, "pv", node_data, case_data)
            params = PVParameters(52.0, 5.0, 10.0, "CIS", "building", false, false)
            @test args == (DateTime(2022, 5, 1), DateTime(2022, 5, 1, 3), params)
            @test kwargs == (data_path = normpath(joinpath(dir, "cache")),)

            # Test that the cache folder is the folder of the node id if it is not given
            # - EMInpExt.cache_folder(node_data::Dict, id, case_data::AbstractCaseData)
            node_data_def = delete!(copy(node_data), "sampling_cache_folder")
            _, kwargs = EMInpExt.sampling_arguments(PV, "pv", node_data_def, case_data)
            @test kwargs == (data_path = normpath(joinpath(dir, "pv")),)

            # Test that the profile is read from the cached PVGIS file of the sampling
            # - EMInp.create_single_node(node_type::Type{<:Union{PV,WindPower}}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
            mkpath(joinpath(dir, "cache"))
            write(
                joinpath(dir, "cache", "pvgis_v$(EMLI.PVGIS_CACHE_VERSION)_20220501_1.csv"),
                "time_utc,pv\n2022-05-01T00:00:00,0.0\n2022-05-01T01:00:00,0.1\n" *
                "2022-05-01T02:00:00,0.5\n2022-05-01T03:00:00,0.8\n" *
                "2022-05-01T04:00:00,0.3\n",
            )
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(PV, "pv", args...)
            @test same_fields(n, ndr_node(PV); skip = (:id, :profile))
            exp_prof = OperationalProfile([0.0, 0.1, 0.5, 0.8])
            @test all(EMRP.profile(n, t) == exp_prof[t] for t ∈ 𝒯)

            # Test that the fields with the prefix `sampling_` are ignored without the flag
            node_data_plain = Dict(node_data..., "sampling" => false, "profile" => 0.5)
            args = (node_data_plain, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(PV, "pv", args...)
            @test all(EMRP.profile(n, t) == 0.5 for t ∈ 𝒯)

            # Test that the sampled fields are ignored with the flag
            # - EMInpExt.is_sampled(node_data::Dict, fields::Vector{String}, id)
            node_data_both = Dict(node_data..., "profile" => 0.5)
            args = (node_data_both, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(PV, "pv", args...)
            @test all(EMRP.profile(n, t) == exp_prof[t] for t ∈ 𝒯)

            # Test that a node with neither the flag nor the sampled fields is rejected
            node_data_err = delete!(copy(node_data), "sampling")
            args = (node_data_err, case_data, BaseStoryline(), modeltype)
            @test_throws ArgumentError EMInp.create_single_node(PV, "pv", args...)

            # Test that every value equal to `true` is a flag, while a string is not
            @test EMInpExt.is_sampled(Dict("sampling" => 1), ["profile"], "pv")
            @test EMInpExt.is_sampled(Dict("sampling" => 1.0), ["profile"], "pv")
            node_data_str = Dict("sampling" => "true", "profile" => 0.5)
            @test !EMInpExt.is_sampled(node_data_str, ["profile"], "pv")

            # Test that a time that is neither a date nor a string is rejected
            # - EMInpExt.sampling_time(node_data::Dict, field::String, id)
            node_data_err = Dict("sampling_time_start" => 2022)
            @test_throws ArgumentError begin
                EMInpExt.sampling_time(node_data_err, "sampling_time_start", "pv")
            end
        end
    end

    @testset "WindPower" begin
        case, modeltype = inp_case(ndr_node(WindPower))
        𝒯 = get_time_struct(case)

        # Test that the node is created from the input data without a warning
        # - EMInp.create_single_node(node_type::Type{<:Union{PV,WindPower}}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        @testset "Reading" begin
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)
            node_data = Dict(
                "type" => "WindPower",
                "capacity" => 10,
                "profile" => prof_data,
                "OPEX_variable" => 1,
                "OPEX_fixed" => 2,
                "output" => Dict("Power" => 1),
            )
            node_type = EMInp.NODE_MAP[node_data["type"]]
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = @test_logs EMInp.create_single_node(node_type, "ndr", args...)
            n_ref = get_nodes(case)[1]
            @test typeof(n) == typeof(n_ref)
            @test same_fields(n, n_ref; skip = (:profile,))
            @test all(EMRP.profile(n, t) == EMRP.profile(n_ref, t) for t ∈ 𝒯)
        end

        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::AbstractNonDisRES)
        @testset "Writing" begin
            n, _ = inp_round_trip(case, modeltype, "ndr")
            n_ref = get_nodes(case)[1]
            @test typeof(n) == typeof(n_ref)
            @test capacity(n) == capacity(n_ref)
            @test all(EMRP.profile(n, t) == EMRP.profile(n_ref, t) for t ∈ 𝒯)
            @test opex_var(n) == opex_var(n_ref)
            @test opex_fixed(n) == opex_fixed(n_ref)
            @test outputs(n, power) == 1
            @test isempty(EMB.node_data(n))
        end

        @testset "Sampling" begin
            dir = mktempdir()
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype; data_path = dir)
            node_data = Dict(
                "type" => "WindPower",
                "sampling" => true,
                "sampling_time_start" => DateTime(2022, 5, 1),
                "sampling_time_end" => Date(2022, 5, 2),
                "sampling_latitude" => 55,
                "sampling_longitude" => 9,
                "sampling_turbine_height" => 150,
                "sampling_orientation" => 90,
                "sampling_shape" => 2.0,
                "sampling_method" => "Ninja",
                "sampling_source" => "ERA5",
                "sampling_turbine_power_curve" => "VestasV80",
                "sampling_sigma" => 0.1,
                "sampling_wake_loss" => 0.05,
                "sampling_cache_folder" => "cache",
            )

            # Test that the arguments of the sampling constructor are created from the fields
            # with the prefix `sampling_`, with the node id as default for the id of the wind
            # farm
            # - EMInpExt.sampling_arguments(node_type::Type{WindPower}, id, node_data::Dict, case_data::AbstractCaseData)
            args, kwargs =
                EMInpExt.sampling_arguments(WindPower, "wind", node_data, case_data)
            params = WindFarmParameters(
                "wind", 55, 9, 150, 90, 2.0, "Ninja", "ERA5", "VestasV80", 0.1, 0.05,
            )
            @test args == (DateTime(2022, 5, 1), DateTime(2022, 5, 2), params)
            @test kwargs == (data_path = normpath(joinpath(dir, "cache")),)
            node_data["sampling_farm_id"] = "farm"
            args, _ = EMInpExt.sampling_arguments(WindPower, "wind", node_data, case_data)
            @test args[3].id == "farm"

            # Test that the cache folder is the folder of the node id if it is not given
            # - EMInpExt.cache_folder(node_data::Dict, id, case_data::AbstractCaseData)
            delete!(node_data, "sampling_cache_folder")
            _, kwargs =
                EMInpExt.sampling_arguments(WindPower, "wind", node_data, case_data)
            @test kwargs == (data_path = normpath(joinpath(dir, "wind")),)
        end
    end

    @testset "CSPandPV" begin
        case, modeltype = inp_case(csp_pv)
        𝒯 = get_time_struct(case)

        # Test that the node is created from the input data
        # - EMInp.create_single_node(node_type::Type{CSPandPV}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        @testset "Reading" begin
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)
            node_data = Dict(
                "type" => "CSPandPV",
                "capacity" => Dict("Power" => 5, "Heat" => 8),
                "profile" => Dict("Power" => prof_data, "Heat" => 0.5),
                "OPEX_variable" => Dict("Power" => 1, "Heat" => 2),
                "OPEX_fixed" => Dict("Power" => 3, "Heat" => 4),
                "output" => Dict("Power" => 1, "Heat" => 1),
            )
            node_type = EMInp.NODE_MAP[node_data["type"]]
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(node_type, "csp_pv", args...)
            @test same_fields(n, csp_pv; skip = (:profile,))
            @test same_profiles(EMRP.profile(n), EMRP.profile(csp_pv), 𝒯)
        end

        # Test that the node is written to input files and read again
        # - EMInp.input_map(::CSPandPV)
        @testset "Writing" begin
            n, _ = inp_round_trip(case, modeltype, "csp_pv")
            @test isa(n, CSPandPV)
            @test capacity(n) == capacity(csp_pv)
            @test same_profiles(EMRP.profile(n), EMRP.profile(csp_pv), 𝒯)
            @test opex_var(n) == opex_var(csp_pv)
            @test opex_fixed(n) == opex_fixed(csp_pv)
            @test all(outputs(n, p) == 1 for p ∈ [power, heat])
            @test isempty(EMB.node_data(n))
        end

        @testset "Sampling" begin
            dir = mktempdir()
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype; data_path = dir)
            node_data = Dict(
                "type" => "CSPandPV",
                "sampling" => true,
                "sampling_time_start" => "2022-05-01",
                "sampling_time_end" => "2022-05-02",
                "sampling_payload_file" => "payload.json",
                "sampling_resource_map" => Dict("Ppv" => "Power", "Pthermal" => "Heat"),
                "sampling_cache_folder" => "cache",
                "sampling_overwrite_cache" => false,
            )
            write(joinpath(dir, "payload.json"), """{"opex_pv": 3, "opex_thermal": 4}""")

            # Test that the arguments of the sampling constructor are created from the fields
            # with the prefix `sampling_`
            # - EMInpExt.sampling_arguments(node_type::Type{CSPandPV}, id, node_data::Dict, case_data::AbstractCaseData)
            args, kwargs =
                EMInpExt.sampling_arguments(CSPandPV, "csp_pv", node_data, case_data)
            payload = Dict{String,Any}("opex_pv" => 3, "opex_thermal" => 4)
            res_map = Dict("Ppv" => power, "Pthermal" => heat)
            @test args == (payload, DateTime(2022, 5, 1), DateTime(2022, 5, 2), res_map)
            @test kwargs == (
                data_location = normpath(joinpath(dir, "cache")),
                overwrite_saved_data = false,
            )

            # Test that the cache folder is the folder of the node id if it is not given
            # - EMInpExt.cache_folder(node_data::Dict, id, case_data::AbstractCaseData)
            node_data_def = delete!(copy(node_data), "sampling_cache_folder")
            _, kwargs =
                EMInpExt.sampling_arguments(CSPandPV, "csp_pv", node_data_def, case_data)
            @test kwargs.data_location == normpath(joinpath(dir, "csp_pv"))

            # Test that the node is created from the cached file of the sampling
            # - EMInp.create_single_node(node_type::Type{CSPandPV}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
            mkpath(joinpath(dir, "cache"))
            write(
                joinpath(dir, "cache", "CSPandPV.yml"),
                "Ppv: [0.0, 2.0, 4.0, 1.0]\nPthermal: [0.0, 0.0, 0.0, 0.0]\n",
            )
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(CSPandPV, "csp_pv", args...)
            exp_prof = Dict(
                power => OperationalProfile([0.0, 0.5, 1.0, 0.25]),
                heat => FixedProfile(0.0),
            )
            @test capacity(n) == Dict(power => FixedProfile(4.0), heat => FixedProfile(0.0))
            @test all(
                EMRP.profile(n, t, p) == exp_prof[p][t]
                for p ∈ [power, heat] for t ∈ 𝒯)
            @test opex_var(n) == Dict(power => FixedProfile(0), heat => FixedProfile(0))
            @test opex_fixed(n) == Dict(power => FixedProfile(3), heat => FixedProfile(4))
            @test all(outputs(n, p) == 1 for p ∈ [power, heat])
        end
    end

    @testset "Building" begin
        case, modeltype = inp_case(bld_node(Building))
        𝒯 = get_time_struct(case)

        # Test that the node is created from the input data
        # - EMInp.create_single_node(node_type::Type{<:EMLI.AbstractBuildings}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        @testset "Reading" begin
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)
            node_data = Dict(
                "type" => "Building",
                "capacity" => Dict("Heat" => prof_data, "Power" => 2),
                "penalty_surplus" => Dict("Heat" => 0, "Power" => 0),
                "penalty_deficit" => Dict("Heat" => 100, "Power" => 200),
                "input" => Dict("Heat" => 1, "Power" => 1),
            )
            node_type = EMInp.NODE_MAP[node_data["type"]]
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(node_type, "building", args...)
            n_ref = get_nodes(case)[1]
            @test typeof(n) == typeof(n_ref)
            @test same_fields(n, n_ref; skip = (:cap,))
            @test same_profiles(capacity(n), capacity(n_ref), 𝒯)
        end

        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::EMLI.AbstractBuildings)
        @testset "Writing" begin
            n, _ = inp_round_trip(case, modeltype, "building")
            n_ref = get_nodes(case)[1]
            @test typeof(n) == typeof(n_ref)
            @test same_profiles(capacity(n), capacity(n_ref), 𝒯)
            @test surplus_penalty(n) == surplus_penalty(n_ref)
            @test deficit_penalty(n) == deficit_penalty(n_ref)
            @test all(inputs(n, p) == 1 for p ∈ [power, heat])
            @test EMB.node_data(n) == EMB.node_data(n_ref)
        end

        @testset "Sampling" begin
            # Test that a `Building` cannot be sampled
            # - EMInp.create_single_node(node_type::Type{<:EMLI.AbstractBuildings}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)
            node_data = Dict("type" => "Building", "sampling" => true)
            args = (node_data, case_data, BaseStoryline(), modeltype)
            @test_throws ArgumentError EMInp.create_single_node(Building, "bld", args...)
        end
    end

    @testset "MultipleBuildingTypes" begin
        case, modeltype = inp_case(bld_node(MultipleBuildingTypes))
        𝒯 = get_time_struct(case)

        # Test that the node is created from the input data, with the emission data added by
        # its constructor
        # - EMInp.create_single_node(node_type::Type{MultipleBuildingTypes}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        @testset "Reading" begin
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)
            node_data = Dict(
                "type" => "MultipleBuildingTypes",
                "capacity" => Dict("Heat" => prof_data, "Power" => 2),
                "penalty_surplus" => Dict("Heat" => 0, "Power" => 0),
                "penalty_deficit" => Dict("Heat" => 100, "Power" => 200),
                "input" => Dict("Heat" => 1, "Power" => 1),
            )
            node_type = EMInp.NODE_MAP[node_data["type"]]
            args = (node_data, case_data, BaseStoryline(), modeltype)
            n = EMInp.create_single_node(node_type, "building", args...)
            n_ref = get_nodes(case)[1]
            @test typeof(n) == typeof(n_ref)
            @test same_fields(n, n_ref; skip = (:cap,))
            @test same_profiles(capacity(n), capacity(n_ref), 𝒯)
        end

        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::EMLI.AbstractBuildings)
        @testset "Writing" begin
            n, _ = inp_round_trip(case, modeltype, "building")
            n_ref = get_nodes(case)[1]
            @test typeof(n) == typeof(n_ref)
            @test same_profiles(capacity(n), capacity(n_ref), 𝒯)
            @test surplus_penalty(n) == surplus_penalty(n_ref)
            @test deficit_penalty(n) == deficit_penalty(n_ref)
            @test all(inputs(n, p) == 1 for p ∈ [power, heat])
            @test EMB.node_data(n) == EMB.node_data(n_ref)
        end

        @testset "Sampling" begin
            dir = mktempdir()
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype; data_path = dir)
            node_data = Dict(
                "type" => "MultipleBuildingTypes",
                "penalty_surplus" => Dict("Heat" => 0, "Power" => 0),
                "penalty_deficit" => Dict("Heat" => 100, "Power" => 200),
                "sampling" => true,
                "sampling_time_start" => "2022-05-01",
                "sampling_time_end" => "2022-05-02",
                "sampling_payload_file" => "payload.json",
                "sampling_building_types" => ["Offices"],
                "sampling_resource_map" =>
                    Dict("Electricity" => "Power", "Heat" => "Heat"),
                "sampling_cache_folder" => "cache",
            )
            args = (node_data, case_data, BaseStoryline(), modeltype)
            write(joinpath(dir, "payload.json"), "{}")

            # Test that the arguments of the sampling constructor are created from the fields
            # with the prefix `sampling_`
            # - EMInpExt.sampling_arguments(node_type::Type{MultipleBuildingTypes}, id, node_data::Dict, case_data::AbstractCaseData)
            bld_args, kwargs = EMInpExt.sampling_arguments(
                MultipleBuildingTypes,
                "bld",
                node_data,
                case_data,
            )
            @test bld_args == (
                Dict{String,Any}(),
                DateTime(2022, 5, 1),
                DateTime(2022, 5, 2),
                ["Offices"],
                Dict("Electricity" => power, "Heat" => heat),
                𝒯,
                Dict(heat => FixedProfile(0), power => FixedProfile(0)),
                Dict(heat => FixedProfile(100), power => FixedProfile(200)),
            )
            @test kwargs == (data_location = normpath(joinpath(dir, "cache")),)

            # Test that the cache folder is the folder of the node id if it is not given
            # - EMInpExt.cache_folder(node_data::Dict, id, case_data::AbstractCaseData)
            node_data_def = delete!(copy(node_data), "sampling_cache_folder")
            _, kwargs = EMInpExt.sampling_arguments(
                MultipleBuildingTypes,
                "bld",
                node_data_def,
                case_data,
            )
            @test kwargs == (data_location = normpath(joinpath(dir, "bld")),)

            # Test that the node is created from the cached file of the sampling
            # - EMInp.create_single_node(node_type::Type{MultipleBuildingTypes}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
            mkpath(joinpath(dir, "cache"))
            write(
                joinpath(dir, "cache", "all_buildings.yml"),
                "Offices:\n  Electricity: [1.0, 2.0, 3.0, 4.0]\n  Heat: [2.0, 2.0, 2.0, 2.0]\n",
            )
            n = EMInp.create_single_node(MultipleBuildingTypes, "bld", args...)
            exp_cap = Dict(
                power => OperationalProfile([1.0, 2.0, 3.0, 4.0]),
                heat => FixedProfile(2.0),
            )
            @test all(capacity(n, t, p) == exp_cap[p][t] for p ∈ [power, heat] for t ∈ 𝒯)
            n_ref = bld_node(MultipleBuildingTypes)
            @test surplus_penalty(n) == surplus_penalty(n_ref)
            @test deficit_penalty(n) == deficit_penalty(n_ref)
            @test all(inputs(n, p) == 1 for p ∈ [power, heat])
            @test EMB.node_data(n) == [EmissionsEnergy()]
        end
    end

    @testset "BioCHP" begin
        case, modeltype = inp_case(chp)
        𝒯 = get_time_struct(case)

        # Test that the node is created from the input data
        # - EMInp.create_single_node(node_type::Type{BioCHP}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
        @testset "Reading" begin
            case_data = EMInp.CaseData(𝒯, get_products(case), modeltype)
            node_data = Dict(
                "type" => "BioCHP",
                "capacity" => 10,
                "resource_electricity" => "Power",
                "OPEX_variable" => 1,
                "OPEX_fixed" => 2,
                "input" => Dict("BioStem" => 2.5),
                "output" => Dict("Power" => 1, "Heat" => 0.8),
                "additional_data" => ["EmissionsData"],
                "emissions_type" => "EmissionsEnergy",
            )
            node_type = EMInp.NODE_MAP[node_data["type"]]
            args = (node_data, case_data, BaseStoryline(), modeltype)
            @test same_fields(EMInp.create_single_node(node_type, "chp", args...), chp)

            # Test that `EmissionsEnergy` is added if the input has no emission data
            delete!(node_data, "additional_data")
            n = EMInp.create_single_node(node_type, "chp", args...)
            @test EMB.node_data(n) == [EmissionsEnergy()]

            # Test that an input resource that is not a `ResourceBio` is rejected
            node_data["input"] = Dict("Heat" => 2.5)
            @test_throws ArgumentError EMInp.create_single_node(node_type, "chp", args...)
        end

        # Test that the node is written to input files and read again
        # - EMInp.add_additional_fields!(map::OrderedDict{String,Any}, ::BioCHP)
        @testset "Writing" begin
            n, _ = inp_round_trip(case, modeltype, "chp")
            @test isa(n, BioCHP)
            @test capacity(n) == capacity(chp)
            @test EMLI.electricity_resource(n) == power
            @test opex_var(n) == opex_var(chp)
            @test opex_fixed(n) == opex_fixed(chp)
            @test inputs(n, bio) == 2.5
            @test outputs(n, power) == 1
            @test outputs(n, heat) == 0.8
            @test EMB.node_data(n) == EMB.node_data(chp)
        end

        @testset "Sampling" begin
            dir = mktempdir()
            𝒫 = [power, heat, heat_dh, co2, bio]
            case_data = EMInp.CaseData(𝒯, 𝒫, modeltype; data_path = dir)
            node_data = Dict(
                "type" => "BioCHP",
                "capacity" => 10,
                "resource_electricity" => "Power",
                "sampling" => true,
                "sampling_mass_fractions" => Dict("BioStem" => 1),
                "sampling_heat_output_ratios" => Dict("HeatDH" => 0.8),
                "sampling_library_path" => "lib/libbioCHP_wrapper.so",
            )

            # Test that the arguments of the sampling constructors are created from the fields
            # with the prefix `sampling_`, with and without investment fields
            # - EMInpExt.sampling_arguments(node_type::Type{BioCHP}, id, node_data::Dict, case_data::AbstractCaseData)
            args, kwargs = EMInpExt.sampling_arguments(BioCHP, "chp", node_data, case_data)
            mass_fracs = Dict(bio => 1)
            heat_ratios = Dict(heat_dh => 0.8)
            @test args == (FixedProfile(10), mass_fracs, heat_ratios, power)
            @test kwargs == (libpath = normpath(joinpath(dir, "lib/libbioCHP_wrapper.so")),)
            node_data_inv = Dict(
                node_data...,
                "sampling_invest_capacity_initial" => 2,
                "sampling_invest_capacity_max_installed" => 20,
            )
            args, _ = EMInpExt.sampling_arguments(BioCHP, "chp", node_data_inv, case_data)
            cap_inv = (FixedProfile(10), FixedProfile(2), FixedProfile(20))
            @test args == (cap_inv..., mass_fracs, heat_ratios, power)

            # Test that a single investment field, a capacity that is not a single number, and
            # a heat output that is not a `ResourceHeat` are rejected
            delete!(node_data_inv, "sampling_invest_capacity_initial")
            args = (BioCHP, "chp", node_data_inv, case_data)
            @test_throws ArgumentError EMInpExt.sampling_arguments(args...)
            node_data_err = Dict(node_data..., "capacity" => [10, 20])
            args = (BioCHP, "chp", node_data_err, case_data)
            @test_throws ArgumentError EMInpExt.sampling_arguments(args...)
            heat_err = Dict("Heat" => 0.8)
            node_data_err = Dict(node_data..., "sampling_heat_output_ratios" => heat_err)
            args = (BioCHP, "chp", node_data_err, case_data)
            @test_throws ArgumentError EMInpExt.sampling_arguments(args...)
        end
    end
end
