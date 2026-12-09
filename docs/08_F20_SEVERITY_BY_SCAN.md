# F20 — Severity distribution by scan

Page: **Vulnerability & VEX Review**.
Power BI Desktop version supplied by Shane: **2.160.1151.0 (November 2026)**.

Replace the existing left scan chart with a stacked horizontal bar showing Critical, High, and Medium findings. The current four KPI cards, right VEX chart, and bottom critical detail table remain in place. This step adds three DAX measures using the imported data. It needs no pipeline change or new relationship.

## 1. Create three measures

In the main Power BI window, select **VulnerabilitySnapshot** in the Data pane, then **Modeling > New measure**. Paste one complete block at a time, replacing the default Measure = text. These are measures, not calculated columns and not Power Query expressions.

### Critical

```dax
Findings - Critical =
CALCULATE(
    [Vulnerability Occurrences],
    KEEPFILTERS(
        VulnerabilitySnapshot[base_score] >= 9.0
            && VulnerabilitySnapshot[base_score] <= 10.0
    )
)
```

### High

```dax
Findings - High =
CALCULATE(
    [Vulnerability Occurrences],
    KEEPFILTERS(
        VulnerabilitySnapshot[base_score] >= 7.0
            && VulnerabilitySnapshot[base_score] < 9.0
    )
)
```

### Medium

```dax
Findings - Medium =
CALCULATE(
    [Vulnerability Occurrences],
    KEEPFILTERS(
        VulnerabilitySnapshot[base_score] >= 4.0
            && VulnerabilitySnapshot[base_score] < 7.0
    )
)
```

Format all three as **Whole number** with zero decimal places.

The existing [Vulnerability Occurrences] measure counts one row per current scan/component/CVE finding, validated in F18. KEEPFILTERS intersects each score band with existing report filters. It does not reset BU, scan, project, employee, VEX, or score selections. Missing scores do not qualify for any band; no matches returns blank.

| Dashboard score band | Included scores |
| --- | --- |
| Critical | 9.0 through 10.0 |
| High | At least 7.0, below 9.0 |
| Medium | At least 4.0, below 7.0 |

These boundaries match CVSS v3.x/v4.x qualitative bands and preserve this report's >= 9.0 critical threshold. They apply to the numeric base_score supplied by FossID. They do not convert scores between CVSS versions. If the source includes CVSS v2 or an unknown version, describe these as **dashboard score bands**, not that version's native severity labels. Retain cvss_version for inspection.

The source severity column is not used for this chart, so different source strings/casing do not create extra categories.

## 2. Change the existing left chart

Save the PBIX first.

1. Select the left chart currently titled **Critical Findings by Scan**.
2. In **Build visual**, choose the built-in **Stacked bar chart**. Use the ordinary stacked chart, not the 100% stacked chart: this chart needs absolute counts.
3. Keep **Scans[scan_code]** on the **Y-axis**.
4. Remove the old **[Occurrences CVSS Above 9]** measure from the **X-axis**.
5. Add these measures to **X-axis**, in this order:
   - **[Findings - Critical]**
   - **[Findings - High]**
   - **[Findings - Medium]**
6. Leave the **Legend field well empty**. The three measures supply the series and displayed legend.
7. Optionally use **Rename for this visual** on the three X-axis fields to shorten their displayed series names to **Critical**, **High**, and **Medium**.
8. Keep **Show items with no data** off for scan_code.

Use the existing scan_code field as established in the report. If duplicate scan codes ever span distinct scan keys, the displayed bar groups those records under that code; a temporary validation table can include scan_key to disambiguate.

## 3. Remove the original critical-only chart filter

This is essential: the original build guide added **Occurrences CVSS Above 9 is greater than 0** to this chart.

With the left chart selected, inspect **Filters on this visual**:

1. Remove **Occurrences CVSS Above 9 > 0**, if present.
2. Remove any other *chart-local* critical-only filter, such as base_score >= 9, cvss_gt_9 = true, severity = Critical, or a critical count > 0.
3. Remove any chart-local Top N filter that ranks scans by critical findings.
4. Keep intended BU, scan, project, employee, and VEX selections.

Do not remove the critical score filter from the bottom detail table or the critical measures in the KPI/VEX visuals. Those continue to provide the critical-only review view.

Do not add a greater-than-zero filter on any single new severity measure: that would again hide scans lacking that one severity. With all three measures blank and Show items with no data off, scans without qualifying findings are naturally omitted.

For initial validation, clear any user-selected critical-only score/severity slicer. Because the new measures respect filters, a page/report/slicer filter requiring >=9 will legitimately suppress High and Medium.

## 4. Format the chart

Set the title to:

> Findings by Scan and CVSS Score Band

Use this subtitle or your existing chart-note area:

> Critical, High, and Medium only. Includes all VEX statuses unless filtered. Scores below 4.0 or unavailable are excluded.

In **Format visual > Visual**:

- Turn **Legend** on and place it at the top.
- Under **Bars > Colors** (or the series color controls shown by your pane), assign:
  - Critical: **#B42318** (red)
  - High: **#D97706** (orange)
  - Medium: **#E5B700** (amber)
- Turn **Data labels** on; set **Display units = None** and **Decimal places = 0** where available.
- Keep tooltips on. Small segments may not have room for printed labels, but hover should still show the count.
- Turn **Total labels** on if the numbers fit without crowding; each total means the sum of the three displayed bands.
- Use dark label text where needed for legibility on the amber segment.

Under the chart's **... > Sort axis**, select **Findings - Critical** (or its visual alias **Critical**) and **Descending**. This puts scans with the most critical findings first. High/Medium-only scans remain in the chart, farther down the list. Retain scrolling rather than restricting to a Top N subset during validation.

The counts include Not affected and other VEX statuses unless filtered. Severity describes the source score, not a confirmation of exploitability or outstanding remediation.

## 5. Validate

1. Clear chart selections and use the same page/slicer filters for comparisons.
2. Temporarily add a Table visual containing **Scans[scan_code]** and the three new measures.
3. Its Critical total should match the existing **Critical Findings (CVSS >= 9.0)** card. With the earlier screenshot's unchanged data/scope, that was 135; use current values after a refresh.
4. Select a scan with High or Medium findings in FossID. Verify the chart's corresponding counts against the same component/CVE occurrence grain.
5. If one is available, select a scan with High/Medium findings and no Critical findings. It must still appear. No such scan in the current data is not itself a defect; record that this case cannot yet be demonstrated.
6. Check boundary values if present: **9.0 only Critical**, **7.0 only High**, **4.0 only Medium**. A finding must never appear in two bands.
7. Confirm blank scores are not represented as Medium or zero severity. Below-4 and missing-score findings still belong in the all-findings KPI but not this chart.
8. Check the retained cvss_version values on representative source rows. Do not interpret a dashboard band as a conversion between scoring versions.
9. Change the BU or scan filter and verify the chart responds.
10. Delete the temporary table and save.

The sum of the three bands can be lower than Vulnerability Findings because the all-findings card also includes scores below 4 and missing scores.

The right VEX chart and bottom table remain critical-only. Selecting a High/Medium-only scan can therefore leave those critical visuals empty or at zero according to their existing coverage logic. That is expected. With measures as series, do not assume clicking a colored segment applies that score band as a filter to every other visual; verify the interactions and use the page's score controls when a score filter is intended.

No Power BI execution was performed by the assistant; these acceptance checks are to be completed in Shane's report. Confirm **F20 complete** after they pass.

## References

- [FIRST CVSS v3.1 qualitative severity rating scale](https://www.first.org/cvss/v3.1/specification-document#Qualitative-Severity-Rating-Scale)
- [FIRST CVSS v4.0 specification](https://www.first.org/cvss/specification-document)
- [Microsoft KEEPFILTERS](https://learn.microsoft.com/en-us/dax/keepfilters-function-dax)
- [Microsoft sorting visuals](https://learn.microsoft.com/en-us/power-bi/visuals/power-bi-report-add-visualizations-ii)
