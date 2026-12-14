# [Use input files](@id how_to-inp)

[`EnergyModelsInputs`](https://energymodelsx.github.io/EnergyModelsInputs.jl/stable/) builds cases from YAML and CSV input files and writes input files from an existing case.
`EnergyModelsLanguageInterfaces` includes the package extension `EMInpExt`, which is loaded when both `EnergyModelsInputs` and `EnergyModelsLanguageInterfaces` are loaded.
The extension adds support for all introduced types.
The node types `PV`, `WindPower`, `CSPandPV`, `MultipleBuildingTypes`, and `BioCHP` can in addition be created through their sampling constructors, as described in the Section *[Sampling](@ref how_to-inp-sampling)*.

The fields are described in tables with the columns and kinds explained in the *[introduction to the field reference](@extref EnergyModelsInputs fields-intro)* of `EnergyModelsInputs`.
The additional kind of the extension is explained in the Section *[Kinds](@ref how_to-inp-kinds)*.
The YAML snippets on this page show the entries of individual elements within the key `techs` of a case file and of individual resources in the file `resources.yml`.

## Index

```@contents
Pages = [
    "use_input_files.md",
]
Depth = 2:3
```

## [Kinds](@id how_to-inp-kinds)

The extension uses the kinds explained in the Section *[Kinds](@extref EnergyModelsInputs fields-shared-kinds)* of the introduction to the field reference, in particular `{id: number}` and `{id: profile}` for fields with a value for each resource, and in addition the following kind:

| Kind | Accepted YAML value | Resulting Julia value |
| :--- | :--- | :--- |
| `{string: id(resource)}` | A dictionary with strings as keys and resource `id`s as values | A `Dict{String,<:Resource}` |

The kind is used by the field `sampling_resource_map`, which maps the names of the energy carriers of a Python model to the resources of the case.

## [Direct creation](@id how_to-inp-direct)

The following sections describe the fields of the types that are created directly from their fields in the input files.

### [`ResourceBio`](@id how_to-inp-ResourceBio)

The individual fields of a [`ResourceBio`](@ref) are described in more detail on its *[resource page](@ref resources-ResourceBio)*.
A `ResourceBio` is declared in the file `resources.yml`.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the resource given as the name of the composite type, here `ResourceBio`. **Kind:** `enum(RESOURCE_MAP)` |
| `co2_intensity` | `co2_int` | CO₂ intensity of the resource. **Kind:** `number` |
| `bio_type` | `bio_type` | Type of the biomass, *e.g.*, `spruce_stem`. **Kind:** `string` |
| `moisture` | `moisture` | Moisture content of the biomass. **Kind:** `number` **Restrictions:** in the range [0, 1]. |

```yaml
BioStem:
  type: ResourceBio
  co2_intensity: 0
  bio_type: spruce_stem
  moisture: 0.4
```

### [`PV` and `WindPower`](@id how_to-inp-PV)

The individual fields of a [`PV`](@ref) and a [`WindPower`](@ref) node are described in more detail on the *[nodal page of `PV`](@ref nodes-PV)* and the *[nodal page of `WindPower`](@ref nodes-WindPower)*.
Both node types have the fields of a `NonDisRES` node of `EnergyModelsRenewableProducers`.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `PV` or `WindPower`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period. **Kind:** `profile` **Restrictions:** non-negative in all operational periods. |
| `profile` | `profile` | Capacity factor, that is, the maximum production in each operational period as fraction of the installed capacity. **Kind:** `profile` **Restrictions:** in the range [0, 1] in all operational periods. **Required for:** a node without `sampling: true`. |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of capacity utilization. **Kind:** `profile` |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |
| `sampling` | `-` | Flag for the creation of the node through its sampling constructor, as described in the Section *[`PV`](@ref how_to-inp-sampling-PV)* or *[`WindPower`](@ref how_to-inp-sampling-WindPower)*. **Kind:** `bool` **Optional:** the default is `false`, in which case the field `profile` is required. |

```yaml
pv_plant:
  type: PV
  capacity: 10
  profile: 0.2
  OPEX_variable: 0
  OPEX_fixed: 0
  output: {Power: 1}
wind_farm:
  type: WindPower
  capacity: 50
  profile: 0.4
  OPEX_variable: 0
  OPEX_fixed: 0
  output: {Power: 1}
```

### [`CSPandPV`](@id how_to-inp-CSPandPV)

The individual fields of a [`CSPandPV`](@ref) node are described in more detail on its *[nodal page](@ref nodes-CSPandPV)*.
The capacity, the profile, and the operating expenses are provided for each output resource.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `CSPandPV`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of each output resource in each operational period. **Kind:** `{id: profile}` **Required for:** a node without `sampling: true`. |
| `profile` | `profile` | Capacity factor of each output resource in each operational period. **Kind:** `{id: profile}` **Required for:** a node without `sampling: true`. |
| `OPEX_variable` | `opex_var` | Variable operating expense of each output resource per unit of capacity utilization. **Kind:** `{id: profile}` **Required for:** a node without `sampling: true`. |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense of each output resource per unit of installed capacity in each strategic period. **Kind:** `{id: profile}` **Required for:** a node without `sampling: true`. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Required for:** a node without `sampling: true`. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |
| `sampling` | `-` | Flag for the creation of the node through its sampling constructor, as described in the Section *[`CSPandPV`](@ref how_to-inp-sampling-CSPandPV)*. **Kind:** `bool` **Optional:** the default is `false`, in which case the fields above are required. |

```yaml
csp_pv_plant:
  type: CSPandPV
  capacity: {Power: 10}
  profile: {Power: 0.2}
  OPEX_variable: {Power: 0}
  OPEX_fixed: {Power: 0}
  output: {Power: 1}
```

### [`Building` and `MultipleBuildingTypes`](@id how_to-inp-buildings)

The individual fields of a [`Building`](@ref) and a [`MultipleBuildingTypes`](@ref) node are described in more detail on their *[nodal page](@ref nodes-AbstractBuildings)*.
The demand, given in the field `capacity`, and the penalties are provided for each input resource.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `Building` or `MultipleBuildingTypes`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Demand of each input resource in each operational period. **Kind:** `{id: profile}` **Required for:** a node without `sampling: true`. |
| `penalty_surplus` | `penalty_surplus` | Penalty for a surplus of each input resource in each operational period. **Kind:** `{id: profile}` |
| `penalty_deficit` | `penalty_deficit` | Penalty for a deficit of each input resource in each operational period. **Kind:** `{id: profile}` |
| `input` | `input` | Input resources of the node with their conversion values relative to the demand. **Kind:** `{id: number}` **Required for:** a node without `sampling: true`. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |
| `sampling` | `-` | Flag for the creation of the node through its sampling constructor, as described in the Section *[`MultipleBuildingTypes`](@ref how_to-inp-sampling-MultipleBuildingTypes)*. **Kind:** `bool` **Restrictions:** `true` is not allowed for a `Building`. **Optional:** the default is `false`, in which case the fields `capacity` and `input` are required. |

```yaml
building:
  type: Building
  capacity: {Power: 10}
  penalty_surplus: {Power: 0}
  penalty_deficit: {Power: 1000}
  input: {Power: 1}
buildings:
  type: MultipleBuildingTypes
  capacity: {Power: 10}
  penalty_surplus: {Power: 0}
  penalty_deficit: {Power: 1000}
  input: {Power: 1}
```

### [`BioCHP`](@id how_to-inp-BioCHP)

The individual fields of a [`BioCHP`](@ref) node are described in more detail on its *[nodal page](@ref nodes-BioCHP)*.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `type` | `-` | Type of the node given as the name of the composite type, here `BioCHP`. **Kind:** `enum(NODE_MAP)` |
| `capacity` | `cap` | Installed capacity of the node in each operational period. **Kind:** `profile` **Restrictions:** a single number if the node has `sampling: true`. |
| `resource_electricity` | `electricity_resource` | Electricity resource of the node. **Kind:** `id(resource)` |
| `OPEX_variable` | `opex_var` | Variable operating expense per unit of capacity utilization. **Kind:** `profile` **Required for:** a node without `sampling: true`. |
| `OPEX_fixed` | `opex_fixed` | Fixed operating expense per unit of installed capacity in each strategic period. **Kind:** `profile` **Required for:** a node without `sampling: true`. |
| `input` | `input` | Input resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Restrictions:** only `ResourceBio`s. **Required for:** a node without `sampling: true`. |
| `output` | `output` | Output resources of the node with their conversion values relative to the capacity utilization. **Kind:** `{id: number}` **Required for:** a node without `sampling: true`. |
| `additional_data` | `data` | Extension data of the node as keys of `EXTDATA_MAP`. **Kind:** `[string]` **Optional:** an empty array or a missing field results in no extension data. |
| `sampling` | `-` | Flag for the creation of the node through its sampling constructor, as described in the Section *[`BioCHP`](@ref how_to-inp-sampling-BioCHP)*. **Kind:** `bool` **Optional:** the default is `false`, in which case the fields above are required. |

```yaml
bio_chp:
  type: BioCHP
  capacity: 10
  resource_electricity: Power
  OPEX_variable: 0
  OPEX_fixed: 0
  input: {BioStem: 1}
  output: {Power: 0.3}
```

!!! warning "Emission data"
    If `additional_data` includes no emission data, the extension adds `EmissionsEnergy`, as the constructor without extension data does.

## [Sampling](@id how_to-inp-sampling)

A node with the field `sampling: true` is created through the sampling constructor of its type.
The arguments of the sampling constructor are provided as fields of the node with the prefix `sampling_`, while the fields of the node that are not sampled are provided as described in the Section *[Direct creation](@ref how_to-inp-direct)*.
A node without the field `sampling` or with `sampling: false` is created from its fields, and its fields with the prefix `sampling_` are ignored.
The fields of a node with `sampling: true` that are created by the sampling are ignored.

!!! tip "Switching between sampling and provided values"
    A node can include both the fields with the prefix `sampling_` and the fields created by the sampling.
    The value of the field `sampling` then switches between the sampled and the provided values without further changes of the input file.

The following rules apply to the fields with the prefix `sampling_` of all nodes:

- `sampling_time_start` and `sampling_time_end` are the start and end of the sampling, given as a date (`2022-05-01`), a date with time (`2022-05-01T00:00:00`), or a string that can be converted to a `DateTime`.
- Paths, that is, `sampling_cache_folder`, `sampling_payload_file`, and `sampling_library_path`, are relative to the folder of the input data or to `path_time_profiles`.
- A missing `sampling_cache_folder` results in the folder named by the id of the node within the folder of the input data or within `path_time_profiles`, *e.g.*, `<folder of the input data>/pv_plant` for the node `pv_plant`.
- A missing optional field results in the default value of the respective keyword argument of the sampling constructor.

!!! warning "External models"
    The sampling constructors download data or run Python or C models.
    `PV`, `CSPandPV`, and `MultipleBuildingTypes` read the cached data instead if it exists in the folder `sampling_cache_folder`.
    The sampling of `WindPower` always runs a Python model, and the sampling of `BioCHP` always runs a C library.

### [`PV`](@id how_to-inp-sampling-PV)

The fields correspond to the arguments of the sampling constructor of `PV` and the fields of [`PVParameters`](@ref).

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `sampling_time_start` | `time_start` | Start of the time range for which the PV production is requested. **Kind:** `string` |
| `sampling_time_end` | `time_end` | End of the time range for which the PV production is requested. **Kind:** `string` |
| `sampling_latitude` | `lat` | Latitude of the location in decimal degrees. **Kind:** `number` **Restrictions:** in the range [-90, 90]. |
| `sampling_longitude` | `lon` | Longitude of the location in decimal degrees. **Kind:** `number` **Restrictions:** in the range [-180, 180]. |
| `sampling_loss` | `loss` | Total system losses in percent. **Kind:** `number` **Restrictions:** non-negative. **Optional:** `14.0` if the field is not provided. |
| `sampling_technology` | `pvtechchoice` | Type of the PV technology. **Kind:** `string` **Restrictions:** `crystSi`, `CIS`, or `CdTe`. **Optional:** `crystSi` if the field is not provided. |
| `sampling_mounting_place` | `mountingplace` | Mounting type of the PV system. **Kind:** `string` **Restrictions:** `free` or `building`. **Optional:** `free` if the field is not provided. |
| `sampling_optimal_angles` | `optimalangles` | Flag for the use of optimal tilt and azimuth angles. **Kind:** `bool` **Optional:** `true` if the field is not provided. |
| `sampling_use_horizon` | `usehorizon` | Flag for the inclusion of the effect of the horizon. **Kind:** `bool` **Optional:** `true` if the field is not provided. |
| `sampling_cache_folder` | `data_path` | Folder in which the downloaded data is cached. **Kind:** `string` **Optional:** the folder named by the id of the node is used if the field is not provided. |

```yaml
pv_plant:
  type: PV
  capacity: 10
  OPEX_variable: 0
  OPEX_fixed: 0
  output: {Power: 1}
  sampling: true
  sampling_time_start: 2019-01-01T00:00:00
  sampling_time_end: 2019-12-31T23:00:00
  sampling_latitude: 63.43
  sampling_longitude: 10.39
```

### [`WindPower`](@id how_to-inp-sampling-WindPower)

The fields correspond to the arguments of the sampling constructor of `WindPower` and the fields of [`WindFarmParameters`](@ref).
The field `sampling_farm_id` is optional and defaults to the id of the node.
The field `sampling_turbine_power_curve` can only be given as a string.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `sampling_time_start` | `time_start` | Start of the time range for which the wind power production is requested. **Kind:** `string` |
| `sampling_time_end` | `time_end` | End of the time range for which the wind power production is requested. **Kind:** `string` |
| `sampling_farm_id` | `id` | Identifier of the wind farm. **Kind:** `string` **Optional:** the id of the node is used if the field is not provided. |
| `sampling_latitude` | `lat` | Latitude of the location in decimal degrees. **Kind:** `number` **Restrictions:** in the range [-90, 90]. |
| `sampling_longitude` | `lon` | Longitude of the location in decimal degrees. **Kind:** `number` **Restrictions:** in the range [-180, 180]. |
| `sampling_turbine_height` | `turbine_height` | Height of the wind turbines in meters. **Kind:** `number` **Restrictions:** positive. |
| `sampling_orientation` | `orientation` | Orientation of the wind farm in degrees from north. **Kind:** `number` **Restrictions:** in the range [0, 360). **Optional:** no orientation is used if the field is not provided. |
| `sampling_shape` | `shape` | Aspect ratio of the wind farm, that is, the number of columns divided by the number of rows of turbines. **Kind:** `number` **Restrictions:** positive. **Optional:** no shape is used if the field is not provided. |
| `sampling_method` | `method` | Method for the retrieval of the data. **Kind:** `string` **Restrictions:** `Ninja`, `Tradewind_offshore`, `Tradewind_upland`, or `Tradewind_lowland`. **Optional:** `Ninja` if the field is not provided. |
| `sampling_source` | `source` | Source of the wind data. **Kind:** `string` **Restrictions:** `NORA3` or `ERA5`. **Optional:** `NORA3` if the field is not provided. |
| `sampling_turbine_power_curve` | `turbine_power_curve` | Name of the power curve of the turbines, *e.g.*, `VestasV80`. **Kind:** `string` **Optional:** no power curve is passed if the field is not provided. |
| `sampling_sigma` | `sigma` | Smoothing parameter of the method `Ninja`. **Kind:** `number` **Restrictions:** non-negative. **Optional:** no smoothing parameter is used if the field is not provided. |
| `sampling_wake_loss` | `wakeloss` | Wake loss parameter of the method `Ninja`. **Kind:** `number` **Restrictions:** in the range [0, 1]. **Optional:** no wake loss parameter is used if the field is not provided. |
| `sampling_cache_folder` | `data_path` | Folder in which the data of the Python model is stored. **Kind:** `string` **Optional:** the folder named by the id of the node is used if the field is not provided. |

```yaml
wind_farm:
  type: WindPower
  capacity: 50
  OPEX_variable: 0
  OPEX_fixed: 0
  output: {Power: 1}
  sampling: true
  sampling_time_start: 2019-01-01T00:00:00
  sampling_time_end: 2019-12-31T23:00:00
  sampling_latitude: 63.43
  sampling_longitude: 10.39
  sampling_turbine_height: 120
```

### [`CSPandPV`](@id how_to-inp-sampling-CSPandPV)

The process payload of the Python model is read from the JSON file `sampling_payload_file`.
The field `sampling_resource_map` maps the keys of the Python model to the resource ids.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `sampling_payload_file` | `process_pay_load` | Path of the JSON file with the process payload of the Python model. **Kind:** `string` |
| `sampling_time_start` | `time_start` | Start of the time range of the sampling. **Kind:** `string` |
| `sampling_time_end` | `time_end` | End of the time range of the sampling. **Kind:** `string` |
| `sampling_resource_map` | `resources_map` | Map from the keys of the Python model to the ids of the resources. **Kind:** `{string: id(resource)}` **Restrictions:** includes the keys `Ppv` and `Pthermal`. |
| `sampling_cache_folder` | `data_location` | Folder in which the sampled data is cached. **Kind:** `string` **Optional:** the folder named by the id of the node is used if the field is not provided. |
| `sampling_overwrite_cache` | `overwrite_saved_data` | Flag for the overwriting of cached data, in which case the Python model is run again. **Kind:** `bool` **Optional:** `false` if the field is not provided. |

```yaml
csp_pv_plant:
  type: CSPandPV
  sampling: true
  sampling_payload_file: csp_pv/payload.json
  sampling_time_start: 2019-01-01
  sampling_time_end: 2019-12-31
  sampling_resource_map: {Ppv: Power, Pthermal: Heat}
```

### [`MultipleBuildingTypes`](@id how_to-inp-sampling-MultipleBuildingTypes)

The process payload of the Python model is read from the JSON file `sampling_payload_file`.
The field `sampling_building_types` lists the building types of the Python model and the field `sampling_resource_map` maps the energy carriers of the Python model to the resource ids.
The penalties are provided as in the direct creation, as they are not sampled.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `sampling_payload_file` | `process_pay_load` | Path of the JSON file with the process payload of the Python model. **Kind:** `string` |
| `sampling_time_start` | `time_start` | Start of the time range of the sampling. **Kind:** `string` |
| `sampling_time_end` | `time_end` | End of the time range of the sampling. **Kind:** `string` |
| `sampling_building_types` | `buildings` | Building types considered in the sampling. **Kind:** `[string]` **Restrictions:** any combination of `Apartment Block`, `Single family- Terraced houses`, `Hotels and Restaurants`, `Health`, `Education`, `Offices`, `Trade`, `Other non-residential buildings`, and `Sport`. |
| `sampling_resource_map` | `resources_map` | Map from the energy carriers of the Python model to the ids of the resources. **Kind:** `{string: id(resource)}` |
| `sampling_cache_folder` | `data_location` | Folder in which the sampled data is cached. **Kind:** `string` **Optional:** the folder named by the id of the node is used if the field is not provided. |
| `sampling_overwrite_cache` | `overwrite_saved_data` | Flag for the overwriting of cached data, in which case the Python model is run again. **Kind:** `bool` **Optional:** `false` if the field is not provided. |

```yaml
buildings:
  type: MultipleBuildingTypes
  penalty_surplus: {Power: 0, Heat: 0}
  penalty_deficit: {Power: 1000, Heat: 1000}
  sampling: true
  sampling_payload_file: buildings/payload.json
  sampling_time_start: 2019-01-01
  sampling_time_end: 2019-12-31
  sampling_building_types: [Offices]
  sampling_resource_map: {Electricity: Power, Heat: Heat}
```

A `Building` cannot be sampled from input files, as its sampling constructor requires a Julia function for the demand.
A `Building` with `sampling: true` results in an `ArgumentError`.

### [`BioCHP`](@id how_to-inp-sampling-BioCHP)

The fields `capacity` and `resource_electricity` are provided as in the direct creation.
The keys of `sampling_mass_fractions` must be `ResourceBio`s and the keys of `sampling_heat_output_ratios` `ResourceHeat`s of `EnergyModelsHeat`.
The fields `sampling_invest_capacity_initial` and `sampling_invest_capacity_max_installed` select the sampling constructor for investments, which requires that `EnergyModelsInvestments` is loaded.
Either both or none of them must be given.

| Field | Parameter | Description |
| :--- | :--- | :--- |
| `sampling_mass_fractions` | `mass_fractions` | Mass fractions of the input resources. **Kind:** `{id: number}` **Restrictions:** only `ResourceBio`s. |
| `sampling_heat_output_ratios` | `heat_output_ratios` | Output heat resources with the ratio of the installed heat capacity to the installed electric capacity. **Kind:** `{id: number}` **Restrictions:** only `ResourceHeat`s of `EnergyModelsHeat`. |
| `sampling_invest_capacity_initial` | `cap_init` | Initial capacity of the node. **Kind:** `profile` **Restrictions:** requires the field `sampling_invest_capacity_max_installed`. **Optional:** the sampling constructor without investments is used if neither of the two investment fields is provided. |
| `sampling_invest_capacity_max_installed` | `cap_max_installed` | Maximum installed capacity of the node. **Kind:** `profile` **Restrictions:** requires the field `sampling_invest_capacity_initial`. **Optional:** the sampling constructor without investments is used if neither of the two investment fields is provided. |
| `sampling_library_path` | `libpath` | Path of the shared library file of `CHP_modelling`. **Kind:** `string` **Optional:** the default path of the sampling constructor is used if the field is not provided. |

```yaml
bio_chp:
  type: BioCHP
  capacity: 10
  resource_electricity: Power
  sampling: true
  sampling_mass_fractions: {BioStem: 1.0}
  sampling_heat_output_ratios: {HeatDH: 0.5}
```

## [Own node types](@id how_to-inp-ext)

The page *[Extend to work with other packages](@extref EnergyModelsInputs ext-gen)* of `EnergyModelsInputs` describes how other packages add their types to the mappings and implement the methods for reading and writing them.
The extension simplifies this for subtypes of [`AbstractBuildings`](@ref EnergyModelsLanguageInterfaces.AbstractBuildings) with the fields of a `Building`.
Such a type only requires an entry in `NODE_MAP`, *e.g.*, `EnergyModelsInputs.NODE_MAP["MyBuilding"] = MyBuilding`.
It is read and written with the fields of a `Building` and cannot be sampled.
