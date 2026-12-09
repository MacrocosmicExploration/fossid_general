# F21 — Executive Overview: security, backlog, and next actions

Page: **Executive Overview**.
Target: Power BI Desktop **2.160.1151.0 (November 2026)**.

This guide uses the current five-card strip, project backlog chart, project table, filter popup, and refresh card. It reuses the F19 display measures and F20 score-band measures. **No new DAX, queries, pipeline changes, or relationships are required.**

F21 rebalances the existing page. It advances F02 by adding vulnerability findings but does not complete F02's aging and assessment-coverage work. Data-quality KPI reconciliation remains F11/F13; project-name investigation remains F04.

## 1. Save and make room

1. Save the PBIX.
2. Before removing anything, note the current displayed values with chart selections cleared.
3. Select the existing top five-value Card visual. Copy and paste it **once on this page**.
4. Move the copy into the lower area. This copy will retain the two project counts in step 2.
5. Select the bottom-left project table and delete **that visual from this page only**. Do not delete its model measures or tables. The overview's backlog chart retains the project ranking; detailed work remains on Identification Worklist.
6. Keep the filter popup/button and the existing refresh card.

Suggested layout, using the existing canvas:
- Top: the five priority cards, leaving the filter button accessible.
- Middle left: Critical/High findings by BU.
- Middle right: identification backlog by project.
- Lower strip: two smaller project counts and compact refresh information.
- Footer: short interpretation notes and four navigation buttons.

Use roughly equal widths and aligned tops for the two charts. Keep enough height for readable project labels and scrolling. No page-size change is needed.

## 2. Retain the project counts as supporting context

Select the copied Card visual. In **Build visual > Values** (or Fields):
1. Keep only the existing fields supplying **Projects With Scans** and **Projects With Pending Identification**.
2. Remove its other three fields **from this visual only**.
3. Keep their existing measures and formatting logic.
4. Use a smaller two-card strip, with callout values around 18–22 and readable labels.

These counts describe inventory and identification workload within the report's current scope. They are not an adoption percentage: the report has no approved denominator of all projects expected to use FossID.

## 3. Change the original top strip

Select the original five-card strip.

1. Remove the two project-count fields **from this visual only**; they now exist in the supporting strip.
2. Add **[Above 9 Without Status Display]** and **[Occurrences Above 9 Display]**, the same display measures used by the two priority cards on Vulnerability & VEX Review.
3. Retain the existing fields for pending files and scans with pending identification.
4. Use **[Identification Resolution %]** for the percentage card, not the single-scan wrapper.
5. Drag the five Values into this order. Use **Rename for this visual** for display labels; do not rename or recreate the underlying measures.

| Order | Display label | Field/measure |
| --- | --- | --- |
| 1 | Critical Findings — No VEX Status | [Above 9 Without Status Display] |
| 2 | Critical Findings (CVSS >= 9.0) | [Occurrences Above 9 Display] |
| 3 | Files With Pending Identification | Existing field already supplying this card |
| 4 | Scans With Pending Identification | Existing field already supplying this card |
| 5 | Identification Completion Rate | [Identification Resolution %] |

The first card is a subset of the second. Do not add them together. The critical total includes all VEX statuses unless filtered; it is not a count of confirmed exploitable findings or outstanding fixes. Missing status identifies a review/recording priority; findings in other statuses may also need action.

In **Format visual > Visual > Callout / Callout values**:
- Select each metric individually under **Apply settings to**.
- Counts: **Values > Display units = None**, **Decimal places = 0**.
- Percentage: keep Percentage format with one decimal place.
- Start with values around 28–32 for the first three and 24 for the remaining two; labels around 11–12, wrapped rather than clipped.
- First metric: dark amber **#9A5B00**. Other count values: dark charcoal **#1F2937**. Keep the percentage in the established report theme.

Display units can be hidden when **Apply settings to = All**. Select the individual metric first.

Preserve the display measures' existing blank/zero logic. Do not replace them with bare COUNTROWS, hard-coded zeros, or FORMAT text.

## 4. Add the security chart on the left

1. Open **Vulnerability & VEX Review**.
2. Select only the F20 chart **Findings by Scan and CVSS Score Band**; copy it.
3. Return to **Executive Overview** and paste.
4. Position it in the left half of the middle row.
5. In **Build visual**, keep the ordinary **Stacked bar chart** type.
6. Replace the Y-axis **Scans[scan_code]** with **Scans[BUDisplayName]**.
7. Keep these X-axis measures, in order:
   - **[Findings - Critical]**
   - **[Findings - High]**
8. Remove **[Findings - Medium]** from this copied chart only.
9. Leave the Legend field well empty; retain the displayed legend supplied by the measures. Series names may be shortened to Critical and High with Rename for this visual.
10. Keep **Show items with no data** off.
11. Inspect **Filters on this visual**. Remove any inherited scan-specific, Top N, or critical-only restriction. Do not add Critical > 0: that would hide a BU with High findings but no Critical findings.
12. Title: **Critical and High Findings by BU**.
13. Subtitle: **CVSS score bands. All VEX statuses unless filtered.**
14. Keep Critical red **#B42318**, High orange **#D97706**, exact integer labels, and tooltips.
15. Sort through **... > Sort axis > Critical / Findings - Critical > Descending**.

Use **Scans[BUDisplayName]**, not ScanHistory's BU field. This is a current-snapshot page. Keep Unassigned visible when it is in scope; do not conceal unassigned findings.

A bar's total is Critical + High, so it will generally exceed the Critical-only card. Compare the **Critical series** total to the card. Lower scores and unavailable scores are excluded from this chart. The labels are the dashboard's numeric bands, not a conversion between CVSS versions.

Counts show where recorded findings are concentrated. They are not normalized measures of BU security performance; BUs may have very different scan volumes and coverage.

## 5. Resize and simplify the existing backlog chart

1. Select **Identification Backlog by Project** and move it to the right half of the middle row.
2. Keep its existing project-name Y-axis and pending-files X-axis measure.
3. In **Filters on this visual**, add the same pending-files measure from X-axis if not already present.
4. Set that measure to **is greater than 0** and apply.
5. Keep all projects with pending files; do not apply Top N for this pass.
6. Sort by the pending-files measure, Descending.
7. Title: **Files With Pending Identification by Project**.
8. Subtitle: **Projects with pending files; scroll to see all.**
9. Set bar labels to exact integers. Use the existing pending-work orange or a legible dark orange such as **#D97706**.
10. Retain scrolling and sufficient label width.

**Keep the blank project group if it has pending files.** A blank label alone does not establish whether a scan has no project, a missing name, or an unmatched relationship. F04 will diagnose that. Excluding it now would hide backlog.

## 6. Add the interpretation and freshness context

Use a compact, readable text box below the priority cards or above the footer:

> Review critical findings without a recorded VEX status and scans with pending identification. Critical totals include all VEX statuses; they do not equal outstanding fixes.

Add a short note near the percentage/supporting strip:

> Identification completion = identified / (identified + pending), using reconciled counts. No Matches is excluded.

Keep the existing refresh measure and its validated timezone. Use the label **Dashboard Data Last Refreshed (UTC)** only if the rendered value is actually UTC; otherwise retain the already validated timezone label.

Copy the existing **Vulnerability Data Last Refreshed** card from Vulnerability & VEX Review into this lower strip as well. Keep its measure and timezone logic. Collection times can differ; the general extraction timestamp alone must not imply that vulnerability data is equally recent.

Fit both refresh cards compactly without reducing the text below readability. If the popup uses bookmarks for visibility, keep the new visuals outside its selected-visual bookmark set. Verify opening/closing the popup does not hide or reset these visuals.

## 7. Set consistent interactions

Keep the previously validated current-page slicer sources and model relationships.

1. Open the filter popup, select each slicer in turn, and choose **Format > Edit interactions**.
2. Ensure it filters the new priority cards, supporting counts, and both charts, where those metrics are within its intended scope.
3. Leave the report-level extraction timestamp independent of BU/project filters; preserve its existing implementation.
4. Select the BU chart and set its interaction with the two KPI strips and project chart to **Filter**, rather than Highlight.
5. Select the project chart and set its interaction with the two KPI strips and BU chart to **Filter**.
6. Exit Edit interactions.
7. Test a BU and a project selection; clear the selection afterward.

With separate measures as chart series, clicking a colored segment must not be presented as a guaranteed score-band filter across the page. Use the BU/project identity for navigation within the overview and the established score/VEX controls on the detail page for those filters.

Do not activate Scans -> ScanHistory or introduce bidirectional filtering for this step.

If Executive Overview includes a scan-completion date control, follow [A04 — Scan completion date filtering](10_A04_SCAN_COMPLETION_DATE_FILTER.md). A filter on ScanSnapshot's completion timestamp cannot flow backward through Scans to the vulnerability tables. Replace its field with the shared **Scans[Scan Completion Date]** helper and validate the date interaction separately from F01 vulnerability aging.

## 8. Add four compact navigation buttons

These give the summary a clear route to operational work without adding another dense detail table.

1. Choose **Insert > Buttons > Blank**.
2. Select the button. In **Format button**, enable **Action**.
3. Set **Type = Page navigation** and choose the destination below.
4. Under **Style > Text**, enable text and enter its label.
5. Duplicate the button three times; change each label and destination.
6. Arrange the four buttons in one footer row, using the existing report theme.

| Button label | Destination |
| --- | --- |
| Review vulnerabilities & VEX | Vulnerability & VEX Review |
| Review identification backlog | Identification Worklist |
| Review trends | Progress Over Time |
| Review data quality | Scan Operations & Data Quality |

Use **Ctrl+click** to test actions while editing in Desktop. Page navigation opens the target page; it does not automatically drill through the selected BU/project or synchronize previously independent page filters. The destination uses its existing report/page/synced slicer state. Keep that distinction visible during testing.

The data-quality button is a route to investigation, not a claim that all quality checks have passed. F11/F13 will reconcile the summary metrics before we promote a data-quality status/count to this page. Historical trends remain on their validated observation-date page.

## 9. Validate before confirming F21 complete

Use identical data and equivalent common filters, with chart selections cleared.

1. The three retained primary identification metrics and two supporting project counts equal their pre-edit values.
2. The two critical cards equal the same cards on Vulnerability & VEX Review. Clear any detail-page-only VEX/score selections when comparing.
3. The BU chart's Critical series total equals the critical card. Its High series total equals [Findings - High] under the same scope. A temporary table of BUDisplayName and both measures can make these totals easy to inspect.
4. A BU with High but no Critical findings remains visible if one exists.
5. Pending-project bars sum to the pending-files card, including the blank project group. Zero-pending projects disappear from this chart.
6. Test BU and project filters; both identification and vulnerability visuals respond. Confirm popups still work.
7. Clear bar selections and confirm totals return. Do not mistake a selected bar's filtered totals for the page's default totals.
8. Both timestamps preserve their existing values/timezone semantics.
9. Test the four buttons and confirm the destination filters are understood.
10. Confirm exact counts, complete labels, readable legends, and no overlap.
11. Remove any temporary validation table and save.

No PBIX was edited or executed by the assistant. Confirm completion after these checks pass in Desktop. Only F21 is eligible to close from this pass; F02, F04, F11/F13, F22/F23/F26, and other overlapping feedback retain their own acceptance checks.

## References

- [Microsoft: Card visuals](https://learn.microsoft.com/en-us/power-bi/visuals/power-bi-visualization-card)
- [Microsoft: Per-card display units](https://learn.microsoft.com/en-us/power-bi/create-reports/power-bi-display-units)
- [Microsoft: Visual interactions](https://learn.microsoft.com/en-us/power-bi/create-reports/service-reports-visual-interactions)
- [Microsoft: Buttons and page navigation](https://learn.microsoft.com/en-us/power-bi/create-reports/desktop-buttons)
- [F19: Existing vulnerability priority measures and formatting](07_F19_VULNERABILITY_VISUAL_PRIORITY.md)
- [F20: Existing score-band measures and meaning](08_F20_SEVERITY_BY_SCAN.md)
