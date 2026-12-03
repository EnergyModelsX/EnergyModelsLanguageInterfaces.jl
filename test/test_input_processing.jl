# Declare all resources of the cases
power = ResourceCarrier("Power", 0.0)
heat = ResourceCarrier("Heat", 0.0)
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

        # Test that the node is created through the method of `AbstractNonDisRES` of
        # `EnergyModelsRenewableProducers`, which warns that the node is created with the
        # fields of a `NonDisRES`
        # - EMInp.create_single_node(node_type::Type{<:AbstractNonDisRES}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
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
            msg = r"`PV`.*`NonDisRES`"
            n = @test_logs (:warn, msg) EMInp.create_single_node(node_type, "ndr", args...)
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
    end

    @testset "WindPower" begin
        case, modeltype = inp_case(ndr_node(WindPower))
        𝒯 = get_time_struct(case)

        # Test that the node is created through the method of `AbstractNonDisRES` of
        # `EnergyModelsRenewableProducers`, which warns that the node is created with the
        # fields of a `NonDisRES`
        # - EMInp.create_single_node(node_type::Type{<:AbstractNonDisRES}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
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
            msg = r"`WindPower`.*`NonDisRES`"
            n = @test_logs (:warn, msg) EMInp.create_single_node(node_type, "ndr", args...)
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
    end

    @testset "MultipleBuildingTypes" begin
        case, modeltype = inp_case(bld_node(MultipleBuildingTypes))
        𝒯 = get_time_struct(case)

        # Test that the node is created from the input data, with the emission data added by
        # its constructor
        # - EMInp.create_single_node(node_type::Type{<:EMLI.AbstractBuildings}, id, node_data::Dict, case_data::AbstractCaseData, storyline::AbstractStoryline, modeltype::EnergyModel)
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
    end
end
