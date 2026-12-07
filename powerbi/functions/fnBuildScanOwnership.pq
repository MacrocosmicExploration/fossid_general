(CurrentScans as table, HistoricalScans as table, AllowedBUs as list,
 optional ProjectRows as nullable table) as table =>
let
    // ADS remains the security key. Aliases never create an extra BU/role.
    Codes = List.Transform(AllowedBUs, each Text.Upper(Text.Trim(_))),
    Aliases = [TEAADS = "ADS", #"TEA ADS" = "ADS"],
    BUFromCode = (Name as any) as nullable text =>
        let
            Clean = if Value.Is(Name, type text) then Text.Upper(Text.Trim(Name)) else "",
            HasDelimiter = Text.Contains(Clean, "_"),
            Prefix = if HasDelimiter then Text.Trim(Text.BeforeDelimiter(Clean, "_")) else "",
            Suffix = if HasDelimiter then Text.Trim(Text.AfterDelimiter(Clean, "_")) else "",
            Canonical = Record.FieldOrDefault(Aliases, Prefix, Prefix)
        in
            if Suffix <> "" and List.Contains(Codes, Canonical) then Canonical else null,
    FirstText = (Values as list) as nullable text =>
        List.First(List.Select(Values, each
            if Value.Is(_, type text) then Text.Trim(_) <> "" else false), null),
    Projects = if ProjectRows = null then
        #table(type table [project_key = text, project_name = nullable text], {})
        else Table.SelectColumns(ProjectRows, {"project_key", "project_name"}),
    ProjectKeys = Projects[project_key],
    ValidProjectKeys = List.AllTrue(List.Transform(ProjectKeys, each
        if Value.Is(_, type text) then Text.Trim(_) <> "" and Text.Trim(_) = _ else false)),
    CheckedProjects =
        if not ValidProjectKeys then error "BU classification: project_key must be nonblank text without surrounding spaces."
        else if List.Count(ProjectKeys) <> List.Count(List.Distinct(List.Transform(ProjectKeys, each Text.Upper(_)))) then
            error "BU classification: duplicate project_key would multiply scan rows."
        else Projects,
    SelectInput = (Rows as table, Current as logical) as table =>
        let
            Required = Table.SelectColumns(Rows, {"scan_key", "scan_code"}),
            KeysValid = List.AllTrue(List.Transform(Required[scan_key], each
                if Value.Is(_, type text) then _ <> "" and Text.Trim(_) = _ else false)),
            Checked = if KeysValid then Rows else
                error "BU classification: scan_key must be nonblank text without surrounding spaces.",
            Selected = Table.SelectColumns(Checked,
                {"scan_key", "scan_code", "project_key", "project_name", "project_label"}, MissingField.UseNull),
            // Current rows join today's projects by stable key. Historical-only rows
            // use project names retained in their own observations.
            WithProject = if Current then
                let
                    Joined = Table.NestedJoin(Selected, {"project_key"}, CheckedProjects,
                        {"project_key"}, "ProjectMatch", JoinKind.LeftOuter),
                    Expanded = Table.ExpandTableColumn(Joined, "ProjectMatch",
                        {"project_name"}, {"ResolvedProjectName"})
                in Expanded
                else Table.AddColumn(Selected, "ResolvedProjectName",
                    each FirstText({[project_name], [project_label]}), type nullable text),
            Tagged = Table.AddColumn(WithProject, "IsCurrent", each Current, type logical),
            ScanBU = Table.AddColumn(Tagged, "ScanBU", each BUFromCode([scan_code]), type nullable text),
            ProjectBU = Table.AddColumn(ScanBU, "ProjectBU", each BUFromCode([ResolvedProjectName]), type nullable text),
            WithBU = Table.AddColumn(ProjectBU, "CandidateBU",
                each if [ScanBU] <> null then [ScanBU] else [ProjectBU], type nullable text),
            WithConflict = Table.AddColumn(WithBU, "PrefixConflict",
                each [ScanBU] <> null and [ProjectBU] <> null and [ScanBU] <> [ProjectBU], type logical)
        in WithConflict,
    CurrentRows = SelectInput(CurrentScans, true),
    HistoryRows = SelectInput(HistoricalScans, false),
    Combined = Table.Combine({CurrentRows, HistoryRows}),
    Resolve = (Rows as table) as record =>
        let
            Current = Table.SelectRows(Rows, each [IsCurrent]),
            CurrentCount = Table.RowCount(Current),
            Choices = List.Distinct(Rows[CandidateBU]),
            Consistent = List.Count(Choices) = 1 and not List.Contains(Choices, null),
            BU = if CurrentCount > 1 then error "BU classification: multiple current rows for one scan_key."
                else if CurrentCount = 1 then Current{0}[CandidateBU]
                else if Consistent then Choices{0} else null,
            Source = if CurrentCount = 1 then
                if Current{0}[ScanBU] <> null then "Current scan_code prefix"
                else if BU <> null then "Current project_name prefix (fallback)"
                else "Unrecognized current scan/project prefixes"
                else if BU <> null then "Consistent historical scan/project prefixes"
                else "Unknown or conflicting historical prefixes",
            Conflict = if CurrentCount = 1 then Current{0}[PrefixConflict]
                else List.Contains(Rows[PrefixConflict], true),
            Labels = List.Sort(List.Distinct(List.Select(Rows[scan_code], each Value.Is(_, type text)))),
            ProjectLabels = List.Sort(List.Distinct(List.Select(Rows[ResolvedProjectName], each Value.Is(_, type text))))
        in [ApprovedBU = BU, BUAssignmentSource = Source, BUConflict = Conflict,
            ObservedScanCodes = Text.Combine(Labels, " | "),
            ObservedProjectNames = Text.Combine(ProjectLabels, " | ")],
    Grouped = Table.Group(Combined, {"scan_key"}, {{"Resolved", each Resolve(_), type record}}),
    Expanded = Table.ExpandRecordColumn(Grouped, "Resolved",
        {"ApprovedBU", "BUAssignmentSource", "BUConflict", "ObservedScanCodes", "ObservedProjectNames"}),
    Validated = fnValidateScanOwnership(Expanded, Codes),
    Checked = if Table.RowCount(Validated) <> Table.RowCount(Expanded) then
        error "BU classification changed the number of distinct scan keys." else Expanded,
    Result = Table.TransformColumnTypes(Checked, {
        {"scan_key", type text}, {"ApprovedBU", type nullable text}, {"BUConflict", type logical},
        {"BUAssignmentSource", type text}, {"ObservedScanCodes", type text}, {"ObservedProjectNames", type text}
    })
in
    Result
