# F18 — Clarify vulnerability findings and unique CVEs

This is a presentation cleanup and a current-data validation. It requires no new DAX, Power Query, pipeline code, or relationships.

## What the existing measures count

| Label | Meaning |
| --- | --- |
| Vulnerability Findings | Recorded scan + component record + CVE combinations in the current imported vulnerability snapshot, after report filters. |
| Unique CVEs | Distinct CVE identifiers in that same filtered snapshot. A CVE counts once even when it appears in several scans or components. |

Example: the same CVE on two component records in one scan and one component record in another scan represents **3 findings and 1 unique CVE**.

The collector uses scan_key + component_id + cve for finding_key. Component version is descriptive; it is not an additional field in this key. Duplicate component_id + cve combinations within a scan are rejected by the collector.

The existing Vulnerability Occurrences measure counts snapshot rows, and Unique CVEs counts distinct cve values. Their Display measures preserve the distinction between zero findings and unavailable collection. Keep these measures and their existing blank-handling logic.

Counts include records with VEX statuses such as not_affected unless filtered out. A finding count does not by itself mean confirmed exposure, unresolved work, or required remediation.

## 1. Update the visible labels on Page 5

Open **Vulnerability & VEX Review**. Use the same visual-title editing method used for F09. For ordinary visual titles, select the visual, open **Format visual > General > Title**, and change Text. If the visible wording is a field/category label instead, use **Rename for this visual** on that field in Build visual. Do not rename underlying model measures for this cleanup.

| Current meaning | New visible label |
| --- | --- |
| All vulnerability occurrences | Vulnerability Findings |
| Distinct CVE identifiers | Unique CVEs |
| Occurrences with CVSS >= 9.0 | Critical Findings (CVSS ≥ 9.0) |
| Occurrences with CVSS >= 9.0 and no VEX status | Critical Findings — No VEX Status |
| Critical occurrences by scan | Critical Findings by Scan |
| Critical occurrences by VEX status, if this visual is present | Critical Findings by VEX Status |

Use the critical labels only for visuals already filtered/calculated at CVSS >= 9.0. Keep the inclusive >= comparison fixed in F09. Do not change chart contents, severity scope, or measures here; F20 handles the planned severity distribution chart.

## 2. Make the definitions visible

Place the following text in the two cards' subtitle fields where available, or in the existing explanatory text near the KPI row:

- **Vulnerability Findings:** One finding per scan, component record, and CVE. Includes all VEX statuses unless filtered.
- **Unique CVEs:** Each CVE counted once within the current filters.

For a standard title with subtitle support: **Format visual > General > Title > Subtitle**, turn it on, and enter the text. A grouped card may expose different per-card options; reuse the report's existing explanation area rather than creating another KPI card.

## 3. Validate current counts without changing the model

1. Add a temporary report page, named **F18 Check**.
2. Add a **Table** visual.
3. Add these fields in order:
   - VulnerabilitySnapshot[run_id]
   - The existing measure [Vulnerability Occurrences]
   - The existing measure [Unique CVEs]
   - VulnerabilitySnapshot[finding_key]
4. For finding_key, open its field dropdown in the visual and choose **Count (Distinct)**. Rename that visual field to **Distinct Finding Keys** if helpful.
5. With vulnerability data present and no extra filters on this new page, expect:
   - One run_id row: the current snapshot should come from one collection run.
   - Vulnerability Occurrences = Distinct Finding Keys.
   - Unique CVEs <= Vulnerability Occurrences.
6. In **Filters on this visual**, add VulnerabilitySnapshot[cve]. Use basic filtering and select one CVE present in the data.
   - Unique CVEs should be 1.
   - Findings should be at least 1, and may be higher when the CVE appears on several components/scans.
7. If all checks pass, delete the temporary page.

The page still respects report-level filters and any active role. Empty data cannot demonstrate the count checks; repeat with a populated authorized scope. If multiple run IDs or unequal occurrence/key counts appear, keep the temporary page and investigate the import before calling F18 complete. Do not hide duplicates with a new measure.

Do not compare an all-severity KPI to the existing detail table without aligning filters: the detail table was configured for CVSS >= 9.0.

## 4. Finish

Save the PBIX. Confirm that the titles, definitions, and count checks are complete. Only then mark F18 completed in the feedback tracker.

## References checked

- [Collector identity and duplicate checks](https://github.com/MacrocosmicExploration/fossid-executive-dashboard/blob/feature/vulnerability-vex-snapshots/fossid_pipeline/vulnerabilities.py)
- [Current-snapshot import queries](https://github.com/MacrocosmicExploration/fossid-executive-dashboard/blob/feature/vulnerability-vex-snapshots/docs/POWER_BI_VULNERABILITY_QUERIES.md)
- [Microsoft: visual titles and subtitles](https://learn.microsoft.com/en-us/power-bi/visuals/power-bi-visualization-format-pane-overview)
- [Microsoft: COUNTROWS](https://learn.microsoft.com/en-us/dax/countrows-function-dax)
- [Microsoft: DISTINCTCOUNT](https://learn.microsoft.com/en-us/dax/distinctcount-function-dax)

The older import/build guides may still contain pre-F09 wording about scores greater than 9.0. Preserve the corrected inclusive threshold in the current report.
