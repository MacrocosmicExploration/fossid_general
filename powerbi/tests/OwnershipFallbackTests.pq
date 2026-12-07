let
    BUs = {"TMEA", "ADS", "TEH"},
    ScanType = type table [scan_key = text, scan_code = nullable text, project_key = nullable text],
    HistoryType = type table [scan_key = text, scan_code = nullable text, project_label = nullable text],
    ProjectType = type table [project_key = text, project_name = nullable text],
    EmptyScans = #table(ScanType, {}),
    EmptyHistory = #table(HistoryType, {}),
    Projects = #table(ProjectType, {{"p:a", "TEAADS_Product"}, {"p:t", "TMEA_Product"}, {"p:h", "TEH_Product"}, {"p:u", "UNKNOWN_Product"}}),
    Current = (Code as nullable text, Project as nullable text) as table =>
        #table(ScanType, {{"s:1", Code, Project}}),
    Resolve = (Code as nullable text, Project as nullable text) as record =>
        fnBuildScanOwnership(Current(Code, Project), EmptyHistory, BUs, Projects){0},
    Check = (Name as text, Action as function) as record =>
        let Attempt = try Action(),
            Passed = if Attempt[HasError] then false else Attempt[Value] = true,
            Detail = if Attempt[HasError] then Attempt[Error][Message]
                else if Passed then "Passed" else "Assertion returned false"
        in [Test = Name, Passed = Passed, Detail = Detail],
    ExpectError = (Action as function) as logical => (try Action())[HasError],
    Cases = {
        Check("TEAADS scan alias maps to ADS", () => Resolve("TEAADS_build", null)[ApprovedBU] = "ADS"),
        Check("TEA ADS spaced alias maps to ADS", () => Resolve("TEA ADS_build", null)[ApprovedBU] = "ADS"),
        Check("Case and whitespace normalized", () => Resolve(" teaads_build ", null)[ApprovedBU] = "ADS"),
        Check("Existing ADS scan code preserved", () => Resolve("ADS_build", null)[ApprovedBU] = "ADS"),
        Check("Unknown scan prefix uses project alias", () => Resolve("release_1", "p:a")[ApprovedBU] = "ADS"),
        Check("Missing scan name uses project", () => Resolve(null, "p:t")[ApprovedBU] = "TMEA"),
        Check("Project lookup joins by key", () => Resolve("release_1", "p:h")[ApprovedBU] = "TEH"),
        Check("Project fallback is explained", () => Text.Contains(Resolve("release_1", "p:a")[BUAssignmentSource], "fallback")),
        Check("Scan prefix wins and conflict flagged", () =>
            let R = Resolve("TMEA_build", "p:a") in R[ApprovedBU] = "TMEA" and R[BUConflict]),
        Check("Alias and ADS project are same BU", () => not Resolve("ADS_build", "p:a")[BUConflict]),
        Check("Neither prefix usable stays null", () => Resolve("release_1", "p:u")[ApprovedBU] = null),
        Check("Missing project key stays null", () => Resolve("release_1", "p:absent")[ApprovedBU] = null),
        Check("Near-match is not an alias", () => Resolve("TEAADSX_build", null)[ApprovedBU] = null),
        Check("Alias still requires underscore and suffix", () => Resolve("TEAADS", null)[ApprovedBU] = null and Resolve("TEAADS_", null)[ApprovedBU] = null),
        Check("Canonical ADS must be registered", () =>
            fnBuildScanOwnership(Current("TEAADS_build", null), EmptyHistory, {"TMEA"}, Projects){0}[ApprovedBU] = null),
        Check("Consistent historical project fallback", () =>
            fnBuildScanOwnership(EmptyScans,
                #table(HistoryType, {{"s:1", "release_1", "TEAADS_Product"}, {"s:1", "release_2", "ADS_Product"}}), BUs, Projects){0}[ApprovedBU] = "ADS"),
        Check("Conflicting historical fallback remains null", () =>
            fnBuildScanOwnership(EmptyScans,
                #table(HistoryType, {{"s:1", "release_1", "TMEA_Product"}, {"s:1", "release_2", "ADS_Product"}}), BUs, Projects){0}[ApprovedBU] = null),
        Check("Incomplete historical fallback remains null", () =>
            fnBuildScanOwnership(EmptyScans,
                #table(HistoryType, {{"s:1", "release_1", "ADS_Product"}, {"s:1", "release_2", null}}), BUs, Projects){0}[ApprovedBU] = null),
        Check("Current project fallback governs retained history", () =>
            fnBuildScanOwnership(Current("release_current", "p:a"),
                #table(HistoryType, {{"s:1", "TMEA_old", "TMEA_Product"}}), BUs, Projects){0}[ApprovedBU] = "ADS"),
        Check("Unknown current ownership does not use stale history", () =>
            fnBuildScanOwnership(Current("release_current", "p:u"),
                #table(HistoryType, {{"s:1", "ADS_old", "ADS_Product"}}), BUs, Projects){0}[ApprovedBU] = null),
        Check("Historical-only scan does not borrow today's project name", () =>
            fnBuildScanOwnership(EmptyScans,
                #table(type table [scan_key = text, scan_code = text, project_key = text], {{"s:1", "release_1", "p:a"}}), BUs, Projects){0}[ApprovedBU] = null),
        Check("Duplicate project keys rejected", () => ExpectError(() =>
            fnBuildScanOwnership(Current("release_1", "p:a"), EmptyHistory, BUs,
                #table(ProjectType, {{"p:a", "ADS_A"}, {"p:a", "TMEA_B"}})){0}[ApprovedBU])),
        Check("Display label does not change security key", () =>
            let M = fnBuildScanOwnership(Current("TEAADS_build", null), EmptyHistory, BUs, Projects),
                R = fnApplyScanOwnership(Current("TEAADS_build", null), M){0}
            in R[ApprovedBU] = "ADS" and R[BUDisplayName] = "TEA ADS" and R[OwnershipStatus] = "Approved"),
        Check("Unassigned display does not create a security BU", () =>
            let M = fnBuildScanOwnership(Current("release_1", null), EmptyHistory, BUs, Projects),
                R = fnApplyScanOwnership(Current("release_1", null), M){0}
            in R[ApprovedBU] = null and R[BUDisplayName] = "Unassigned"),
        Check("Repeated history rows preserved with same label", () =>
            let H = #table(HistoryType, {{"s:1", "release_1", "ADS_Product"}, {"s:1", "release_2", "TEAADS_Product"}}),
                M = fnBuildScanOwnership(EmptyScans, H, BUs, Projects), R = fnApplyScanOwnership(H, M)
            in Table.RowCount(R) = 2 and List.AllTrue(List.Transform(R[BUDisplayName], each _ = "TEA ADS")))
    },
    Result = Table.FromRecords(Cases, type table [Test = text, Passed = logical, Detail = text])
in
    Result
