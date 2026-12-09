# A04 — Scan completion date filter across current-state visuals

## Cause and intended meaning

The reported Executive Overview date control uses **ScanSnapshot[finished-server_time]**. In this report, Scans filters ScanSnapshot, VulnerabilitySnapshot, and VulnerabilityCoverage through separate active, single-direction relationships. Filtering the ScanSnapshot child table does not travel backward to Scans and onward to the vulnerability tables.

Add a scan-level completion date to **Scans**, then use it in the date slicer. That lets the existing relationships carry the selected scan population to identification and vulnerability visuals.

This date filter answers:

> Show current results for scans whose recorded completion date is within the selected range.

It does **not** show what vulnerabilities existed on those dates, when a CVE was published, or when a finding was first detected. Those questions need separate history/detection fields. Vulnerability age remains F01.

## 1. Check the source field and create one calculated column

1. Save the PBIX.
2. In the main Power BI window, select the existing completion-time column in ScanSnapshot. Confirm its model data type is **Date/time** or **Date**, as required by the working date slicer. Do not silently parse an ambiguous text date.
3. Select **Scans** in the Data pane.
4. Choose **New column** from Table tools or Modeling.
5. Paste the complete DAX below, replacing the default Column = text.

**Field spelling:** the code follows the reported name **finished-server_time**. The original pipeline schema uses **finished_server_time**. If Desktop shows the underscore version, replace the source-column name in the two references below with that exact existing field. Select it through DAX autocomplete rather than renaming the source column.

```dax
Scan Completion Date =
VAR ThisScanKey = Scans[scan_key]
VAR MatchingValues =
    FILTER(
        ALL(
            ScanSnapshot[scan_key],
            ScanSnapshot[finished-server_time]
        ),
        ScanSnapshot[scan_key] == ThisScanKey
    )
VAR FinishedAt =
    MAXX(
        MatchingValues,
        ScanSnapshot[finished-server_time]
    )
RETURN
    IF(
        COUNTROWS(MatchingValues) > 1,
        ERROR("Conflicting completion timestamps for one scan_key. Check the current ScanSnapshot data."),
        IF(
            ISBLANK(FinishedAt),
            BLANK(),
            DATE(
                YEAR(FinishedAt),
                MONTH(FinishedAt),
                DAY(FinishedAt)
            )
        )
    )
```

6. Select the new **Scans[Scan Completion Date]** column.
7. Set **Column tools > Data type = Date**.
8. Use a date display format such as **yyyy-MM-dd** and **Don't summarize** where available.

This is a DAX calculated **column**, not a measure or a Power Query custom column.

How it works:
- Takes the current Scans row's stable scan_key.
- Finds that key's distinct completion timestamp values in the current ScanSnapshot.
- Returns the date part of its single available value.
- Preserves missing values as blank.
- Raises an error for conflicting timestamp values rather than arbitrarily choosing one.

The two-column ALL expression supplies lookup candidates while FILTER restricts them to the exact scan key. This calculation runs at model refresh; it does not clear readers' slicer selections in the report measures. The explicit lookup avoids introducing a broad CALCULATE/RELATEDTABLE context transition into Scans, where other calculated columns may already exist.

ScanSnapshot remains the **current** snapshot table. Do not append ScanHistory into it for this fix. Identical duplicate key/timestamp pairs would yield the same date; this helper is not a full duplicate-row audit.

If the source column is Text rather than an established date type, stop before accepting the column: normalize using the known source format/culture. Do not replace conversion errors with blank, which would silently exclude affected scans.

## 2. Replace the existing Executive Overview date slicer field

1. Clear the existing date selection.
2. Select the existing date slicer in the Executive Overview filter popup.
3. In **Build visual**, remove **ScanSnapshot[finished-server_time]** (or its underscore equivalent).
4. Add **Scans[Scan Completion Date]**.
5. Open the field dropdown and select the plain **Scan Completion Date**, not **Date Hierarchy**.
6. Use the **Between** slicer style.
7. Rename its visible title to **Scan Completion Date (server time)**.
8. Add a compact note in the filter popup:

> Filters current results by scan completion date. A selected range excludes scans without a completion date.

Keep the server-time meaning of the source. The helper removes the time portion and performs no UTC/local conversion. Do not label this date UTC unless the source timezone has been verified.

If the reported control is a date **chart** rather than a slicer, replace its date axis with the same Scans column and select the plain date. Keep the chart's existing measure, then test its interactions as below. A slicer is preferable when the control's only purpose is choosing a date range.

## 3. Check interactions and old filters

With the new date control selected:

1. Choose **Format > Edit interactions**.
2. Set its interaction to **Filter** for:
   - The priority KPI strip, including both vulnerability cards.
   - The supporting project-count strip.
   - **Critical and High Findings by BU**.
   - **Files With Pending Identification by Project**.
3. Leave report-level extraction/collection timestamps independent of scan-date selection.
4. Exit Edit interactions.
5. Inspect **Filters on this page** and **Filters on all pages** for the old ScanSnapshot completion-time field. Remove obsolete date restrictions for this current-page control; retain intentional filters elsewhere.
6. Check **View > Sync slicers** for an old hidden completion-time slicer still affecting Executive Overview. Remove its sync to this page or migrate the intended current-state group consistently.
7. Keep **HistoryRuns[snapshot_date]** and its Page 4 filter group separate. Do not synchronize scan completion dates with history observation dates.

Do not change any relationship directions, activate Scans -> ScanHistory, or join the fact tables directly.

## 4. Update the popup and reset behavior

For the same-page popup:
- Preserve the existing Open/Close bookmarks with **Data off** and the established selected visuals.
- Reusing the existing slicer preserves its membership in the popup group. If a new slicer was created instead, add it to that group and the appropriate selected-visual bookmarks.
- With the date selection **cleared**, update the page's Reset Filters bookmark so it includes the new date slicer, using **Data on** and the existing selected-slicers scope.
- Test Open, Close, and Reset.

Leave the date slicer cleared by default. Dragging its handles to the full visible date range is not a reliable substitute for clearing the filter: an actual bounded range still excludes blanks.

Current-state Pages 2, 3, or 5 may use this Scans column if they intentionally offer the same **scan completion** question. Do not add a new date control to those pages just for consistency. Keep **Progress Over Time** on **HistoryRuns[snapshot_date]**.

## 5. Validate in Desktop

Use data from one consistent refresh. Clear other temporary filters and chart selections.

1. With the date filter cleared, all KPI values and both charts should match their pre-change totals.
2. Add a temporary Table visual with:
   - **Scans[scan_code]**
   - **Scans[Scan Completion Date]**, plain date, Don't summarize
   - **[Findings - Critical]**
   - **[Findings - High]**
3. Find a scan with a nonblank completion date and a nonzero Critical or High count.
4. Choose a range that includes that scan's completion date. It should appear in the table and contribute to its BU bar.
5. Change the range to exclude that date. The scan should disappear from the temporary table, and its findings should no longer contribute to the BU chart.
6. Compare the sum of the table's Critical values with the critical card. High values should agree with the chart's High series under the same filters.
7. Confirm the identification cards and project bars reflect the same selected scan population.
8. If available, inspect a scan with no completion timestamp. With no date filter it remains eligible under other filters; with an explicit date range it is excluded. Clearing the filter restores it.
9. Test a single-day range and a scan that finished late that day. The date-only helper includes the full day.
10. Confirm the extraction/collection timestamp cards do not change as a result of scan-date filtering.
11. Test BU/project filters together with the date range.
12. Clear the date range, remove the temporary table, and save.

A chart's totals may happen to stay the same between two ranges when the added/removed scans have no Critical/High findings. The known nonzero scan in steps 3–5 makes this a meaningful test.

## Completion and later history work

A04 remains **In progress** until these checks pass. F21's overview redesign is already complete.

F01 will derive a first-observed date from retained vulnerability observations, or use an authoritative source detection timestamp if available. Current scan completion dates are not a substitute for vulnerability detection dates. Future rescan completion dates may change for a scan; this helper reflects the currently imported value.

The assistant has reviewed the DAX and documented the filter paths, but has not executed the expression in the user's PBIX.

## References

- [Microsoft: Relationship filter direction](https://learn.microsoft.com/en-us/power-bi/transform-model/desktop-relationships-understand)
- [Microsoft: ALL](https://learn.microsoft.com/en-us/dax/all-function-dax)
- [Microsoft: FILTER](https://learn.microsoft.com/en-us/dax/filter-function-dax)
- [Microsoft: MAXX](https://learn.microsoft.com/en-us/dax/maxx-function-dax)
- [Microsoft: DATE](https://learn.microsoft.com/en-us/dax/date-function-dax)
- [Microsoft: Visual interactions](https://learn.microsoft.com/en-us/power-bi/create-reports/service-reports-visual-interactions)
