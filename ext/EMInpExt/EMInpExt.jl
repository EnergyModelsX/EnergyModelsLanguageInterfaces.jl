module EMInpExt

using Dates
using EnergyModelsBase
using EnergyModelsHeat: ResourceHeat
using EnergyModelsLanguageInterfaces
using EnergyModelsRenewableProducers
using EnergyModelsInputs
using EnergyModelsInputs: AbstractCaseData, NODE_MAP
using EnergyModelsInputs.OrderedCollections: OrderedDict
using JSON
using TimeStruct

const EMB = EnergyModelsBase
const EMLI = EnergyModelsLanguageInterfaces
const EMRP = EnergyModelsRenewableProducers
const EMInp = EnergyModelsInputs

include(joinpath("add_functions", "node.jl"))
include(joinpath("add_functions", "resource.jl"))
include(joinpath("add_functions", "sampling.jl"))
include(joinpath("create_input_functions", "node.jl"))
include(joinpath("create_input_functions", "resource.jl"))
include("utils.jl")

function __init__()
    EMInp.RESOURCE_MAP["ResourceBio"] = ResourceBio

    NODE_MAP["PV"] = PV
    NODE_MAP["WindPower"] = WindPower
    NODE_MAP["CSPandPV"] = CSPandPV
    NODE_MAP["Building"] = Building
    NODE_MAP["MultipleBuildingTypes"] = MultipleBuildingTypes
    NODE_MAP["BioCHP"] = BioCHP
end

end
