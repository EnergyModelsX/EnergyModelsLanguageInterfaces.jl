@testset "heat_demand_profile utility function" begin
    for _ ∈ 1:2 # Run the test two times to also test running from stored files (from first run)
        profiles = []
        for source ∈ ["NORA3", "ERA5"]
            df = get_heat_demand_profile(; source)
            push!(profiles, df.heat_demand)
        end

        ref_values = [
            [
                12.37,
                12.26,
                12.09,
                12.08,
                11.92,
                12.74,
                13.71,
                13.81,
                13.91,
                13.77,
                13.79,
                13.75,
                14.29,
                14.65,
                14.98,
                16.54,
                15.52,
                15.87,
                16.14,
                16.16,
                16.18,
                16.17,
                16.07,
                16.53,
            ],
            [
                12.01,
                11.91,
                11.76,
                11.61,
                11.49,
                12.22,
                13.07,
                13.11,
                13.14,
                13.14,
                13.27,
                13.26,
                13.87,
                14.51,
                14.6,
                14.7,
                14.57,
                14.98,
                15.19,
                15.26,
                15.09,
                15.12,
                14.87,
                15.05,
            ],
        ]

        for (ref_value, profile) ∈ zip(ref_values, profiles)
            @test isapprox(
                ref_value,
                profile;
                atol = TEST_ATOL,
            )
        end
    end
end

@testset "parse_pvgis_time" begin
    # PVGIS stamps hourly values with a database-dependent minute offset (SARAH: a few
    # minutes past the hour; ERA5: HH:30). All must map to the start of the hour.
    @test EMLI.parse_pvgis_time("20120101:0010") == DateTime(2012, 1, 1, 0)
    @test EMLI.parse_pvgis_time("20120101:0030") == DateTime(2012, 1, 1, 0)
    @test EMLI.parse_pvgis_time("20231231:2330") == DateTime(2023, 12, 31, 23)
end

@testset "pvgis_profile cache file name" begin
    # A cache file with the versioned name is read without calling the PVGIS API
    data_path = mktempdir()
    file = joinpath(
        data_path,
        "pvgis_v$(EMLI.PVGIS_CACHE_VERSION)_20190101_1_cache_test.csv",
    )
    lines = ["time_utc,pv", "2019-01-01T00:00:00.0,0.0", "2019-01-01T01:00:00.0,0.5"]
    write(file, join(lines, "\n") * "\n")
    params = PVParameters(55.0, 9.0)
    df = EMLI.pvgis_profile(
        DateTime(2019, 1, 1),
        params;
        data_path,
        filename_hint = "cache_test",
    )
    @test df.time_utc == [DateTime(2019, 1, 1, 0), DateTime(2019, 1, 1, 1)]
    @test df.pv == [0.0, 0.5]
end
