# A05 — BU aliases, project fallback and display labels

Use this guide for the December dashboard cleanup. It replaces the scan-prefix-only behavior in guide 01 and updates the BU slicer fields in guide 02. No Python pipeline changes or new model relationships are required.

## What changes

| Naming prefix | Stored ApprovedBU | Displayed BU |
| --- | --- | --- |
| ADS | ADS | TEA ADS |
| TEAADS | ADS | TEA ADS |
| TEA ADS | ADS | TEA ADS |
| TMEA | TMEA | TMEA |
| TEH, when registered | TEH | TEH |
| Neither scan nor project has a recognized prefix | null | Unassigned |

A recognized prefix must appear before the first underscore with nonblank text after it. Matching ignores casing and surrounding whitespace. `TEAADS_Product` works; `TEAADSX_Product`, `TEA_ADS_Product`, and `TEAADS` do not match the ADS alias. No substring or fuzzy matching is used.

Current scans: recognized scan_code wins. Otherwise join project_key to Projects[project_key] and use project_name. If both recognized prefixes disagree, the scan prefix wins and BUConflict is true in ScanOwnership/OwnershipCandidates. Review those exceptions before publishing. A recognized but mistyped prefix can still assign the wrong owner.

The current classification continues to govern all retained history of that scan. Historical-only scans use their stored project_name or project_label when their scan prefix is unusable; all observations must resolve to the same nonblank BU. Incomplete/conflicting histories stay Unassigned. They do not borrow today's project name to fill missing historical evidence. This preserves the original current-ownership access policy; it is not historical ownership reconstruction.

ApprovedBU stays ADS for both ADS and TEAADS. Existing ADS roles keep `[ApprovedBU] = "ADS"`. Do not change them to TEA ADS. The new BUDisplayName column is for slicers and labels. Unassigned is a display value; the underlying key remains null and existing BU roles continue to exclude it.

## 1. Save and check configuration

1. Save a backup PBIX.
2. Home > Transform data. Open BusinessUnits > Advanced Editor.
3. Keep canonical codes already configured. Ensure ADS and TMEA are present. Add TEH if those are scans you intend to recognize, for example `Codes = {"TMEA", "ADS", "TEH"}`. Preserve any additional registered BUs.
4. Do not add TEAADS or TEA ADS as separate canonical codes. If previously added solely as ADS aliases, remove those entries. Aliases are handled by the function.
5. Keep BusinessUnits load disabled. Recognition of a new canonical BU does not create a Power BI access role for it; access remains governed by existing roles.

## 2. Replace three existing queries in order

Open each linked file on this branch, use Raw/Copy raw file, and paste its complete contents into the matching query's Advanced Editor. Do not include Markdown fences. Do not rename the queries or invoke function queries.

| Order | Existing query | Replacement |
| --- | --- | --- |
| 1 | fnBuildScanOwnership | [fnBuildScanOwnership.pq](../powerbi/functions/fnBuildScanOwnership.pq) |
| 2 | fnApplyScanOwnership | [fnApplyScanOwnership.pq](../powerbi/functions/fnApplyScanOwnership.pq) |
| 3 | ScanOwnership | [ScanOwnership.pq](../powerbi/queries/ScanOwnership.pq) |

Keep load disabled for these helpers. fnValidateScanOwnership is unchanged. Scans and ScanHistory already call fnApplyScanOwnership, so both receive BUDisplayName automatically; their own code need not change. OwnershipCandidates already reads ScanOwnership and will include the new diagnostic columns automatically.

Projects must remain a source query independent of Scans/ScanOwnership. The fallback joins on project_key, never on a name; duplicate project keys fail instead of multiplying scan rows. Current project names come from Projects. Historical labels come from ScanHistoryBase. A missing historical project label leaves that row unassigned rather than inventing one.

## 3. Run the Power Query checks

1. Refresh the existing OwnershipSelfTests query, if installed. Expect its existing 31 tests to pass. Its three-argument fnBuildScanOwnership calls remain supported.
2. Add a Blank Query named OwnershipFallbackTests.
3. Paste [OwnershipFallbackTests.pq](../powerbi/tests/OwnershipFallbackTests.pq). Keep Enable load off.
4. Refresh its preview: expect **25 tests**, all Passed = true. Filter Passed to false; the result should be empty. These are synthetic tests, not real company data.
5. If a test fails, stop before publishing and inspect its Detail. These tests require Power Query execution on the work computer; they have not been run in Power BI by the assistant.
6. Refresh OwnershipCandidates. Review BUAssignmentSource, BUConflict, ObservedScanCodes and ObservedProjectNames for known examples. This is a validation check, not a manual per-scan assignment process.
7. Refresh Scans and ScanHistory. Verify they have BUDisplayName; compare row counts against the backup. The ownership joins must preserve rows.
8. Close & Apply. If your local pipeline has different historical project-label fields, the tests can still pass while real historical fallback remains unresolved; inspect a known historical-only example.

## 4. Replace BU slicer fields

Clear the old BU selections first. Replace only the field in each existing BU slicer:

| Page | BU slicer field |
| --- | --- |
| 1 — Executive Overview | Scans[BUDisplayName] |
| 2 — Identification Worklist | Scans[BUDisplayName] |
| 3 — Scan Operations & Data Quality | Scans[BUDisplayName] |
| 4 — Progress Over Time | ScanHistory[BUDisplayName] |
| 5 — Vulnerability & VEX Review | Scans[BUDisplayName] |

Keep the slicer title BU and allow multiple selections. Preserve independent page sync groups. Do not sync Page 4's historical field with the current field. If a separate filter page supplies the slicer, update its corresponding synced content-page slicer as well.

Keep Unassigned available to authorized reviewers. Do not blanket-exclude it with a page filter. A selected TEA ADS or TMEA must exclude Unassigned from the scan/finding/history results. Update per-page reset bookmarks to clear the new slicer field; Open/Close bookmarks keep Data off.

## 5. Validate filtering and permissions

Check known examples from FossID:

- TEAADS scan prefix produces ApprovedBU ADS and label TEA ADS.
- No valid scan prefix + TEAADS project prefix produces the same result with fallback noted.
- Valid scan prefix wins over a different valid project prefix; BUConflict is true.
- Neither name usable stays Unassigned.
- Selecting TEA ADS excludes TMEA and Unassigned scan rows; clearing selection restores the authorized population.
- Page 4 selection filters historical facts independently of current Scans.
- Under View as ADS_View, both ADS and TEAADS examples are visible, and TMEA/Unassigned are excluded. Test the published viewer account/group too before rollout. Display labels do not grant access or replace RLS.

Existing project/employee selector lists can still show unused choices because filters do not travel backwards from Scans. To shrink those lists, apply the existing Filter Current Scan Count > 0 as a visual filter on their slicers, or Filter Historical Scan Count > 0 on Page 4. Do not enable Both relationships to make lists shrink.

If a business card still ignores BU, inspect the field supplying it: COUNTROWS(Projects), for example, does not receive a downstream Scans filter through a one-way relationship. Project counts should count selected scan project keys, and historical counts should use ScanHistory. Finding-level filters still do not flow backwards to scan inventory/collection coverage. Verify each visual's intended meaning and Edit interactions before declaring A05 complete.

## Changed files and validation scope

Updated: fnBuildScanOwnership.pq, fnApplyScanOwnership.pq, ScanOwnership.pq.
Added: OwnershipFallbackTests.pq and this guide. Existing OwnershipSelfTests.pq is unchanged.

No credentials, employee records or real scan data are included. M logic has been reviewed, but native M evaluation, joins against actual production data and RLS must be validated in Power BI. A05 stays in progress until Shane confirms those checks. Then resume F07 verification.

References: [Table.NestedJoin](https://learn.microsoft.com/en-us/powerquery-m/table-nestedjoin), [Record.FieldOrDefault](https://learn.microsoft.com/en-us/powerquery-m/record-fieldordefault).
