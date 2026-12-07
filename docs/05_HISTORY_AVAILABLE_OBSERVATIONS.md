# 05 — F07: automatic comparison dates for available history

## 1. What changes

The old endpoint measures use the first/last selected rows in HistoryRuns even when the
selected scan has no observation at those dates. This produces a blank starting value
and "Comparison unavailable" although the chart contains several usable observations.

The revised measures use the first and last **recorded observations for the current
scan/project/BU/employee selection, inside the selected date window**. With the date
slicer cleared, that window is all allowed loaded history. They do not require users
to know when a scan first appeared.

For the reported example, a scan with 12 pending files on 18 November and 0 at its
latest recorded observation displays **Backlog decreased by 12 files** without a
manual date selection.

This is a change in the comparison definition. The comparison period must remain visible.
The date slicer is an outer limit, not a promise that this scan has data at both ends.

- A recorded zero is a valid observation.
- No row is missing history, not zero. Missing dates are not fabricated or filled.
- One observed day cannot establish a change.
- With several scans, each endpoint is the total actually recorded at that date.
  We do not add each scan's personal first/last values across different dates.
- A disappearing scan is not assumed resolved. If the selected scope has no later
  records, its last available observation is used and the displayed period/coverage
  says it ends earlier. "Latest" on this page means latest available for this selection.
- A decrease can also reflect a changed scan population, visibility, or collection
  scope. It is not a count of files proven resolved.
- Project rows can have different available date ranges. Show their dates.
  The matrix total recalculates the overall selection at its own endpoints; it is
  not necessarily the sum of changes calculated over different project periods.
- Filters on historical labels retain their normal meaning. If a scan/project was
  renamed, use its stable scan_key/project_key to compare across the rename.

No Python, Power Query, relationship, BU, or RLS edits are needed for this change.
Keep the single-direction HistoryRuns[run_id] -> ScanHistory[run_id] relationship.
Do not activate the current Scans-to-ScanHistory relationship to solve this.

Prerequisites from the existing Page 4 guide:
- HistoryRuns contains one chosen run per observed UTC day.
- The line charts use HistoryRuns[snapshot_date], plain Date.
- The original History Pending Files, History Scan Records, and History Resolution %
  base measures remain installed. Keep their one-run guards.
- The pipeline validates required pending counts; null is not a valid zero.
- These endpoint measures are for cards, project rows, and comparisons, not the
  per-date Y-axis of the trend charts.

## 2. Save a backup and install the measures in order

1. Save a backup copy of the PBIX.
2. Work in the main Power BI report window, not Transform data.
3. For the two **New** blocks, select Modeling > New measure, paste one complete block,
   and press Enter.
4. For each **Replace** block, select the existing measure in the Data pane and replace
   its entire formula. Keep the exact measure name to preserve existing visual bindings.
   If History Net Backlog Change Display or History Selected Period was not created
   earlier, create that measure now.
5. Copy **one block at a time**. These are measures, not calculated columns or M queries.
6. Store the measures with the existing history measures; the home table does not affect
   the calculations.

A code-only copy is [HistoryAvailableObservationMeasures.dax](../powerbi/dax/HistoryAvailableObservationMeasures.dax).
It contains the same blocks in the same order; do not paste that whole file as one measure.

### 1. New: History Comparison Start Date

```dax
History Comparison Start Date =
VAR AvailableRuns =
    FILTER(
        ALLSELECTED(HistoryRuns),
        NOT ISBLANK(HistoryRuns[snapshot_date])
            && CALCULATE(COUNTROWS(ScanHistory)) > 0
    )
RETURN
    MINX(AvailableRuns, HistoryRuns[snapshot_date])
```

### 2. New: History Comparison End Date

```dax
History Comparison End Date =
VAR AvailableRuns =
    FILTER(
        ALLSELECTED(HistoryRuns),
        NOT ISBLANK(HistoryRuns[snapshot_date])
            && CALCULATE(COUNTROWS(ScanHistory)) > 0
    )
RETURN
    MAXX(AvailableRuns, HistoryRuns[snapshot_date])
```

### 3. Replace: History Pending - Start

```dax
History Pending - Start =
VAR ComparisonDate = [History Comparison Start Date]
RETURN
    IF(
        NOT ISBLANK(ComparisonDate),
        CALCULATE(
            [History Pending Files],
            REMOVEFILTERS(HistoryRuns),
            HistoryRuns[snapshot_date] = ComparisonDate
        )
    )
```

### 4. Replace: History Pending - End

```dax
History Pending - End =
VAR ComparisonDate = [History Comparison End Date]
RETURN
    IF(
        NOT ISBLANK(ComparisonDate),
        CALCULATE(
            [History Pending Files],
            REMOVEFILTERS(HistoryRuns),
            HistoryRuns[snapshot_date] = ComparisonDate
        )
    )
```

### 5. Replace: History Scans - Start

```dax
History Scans - Start =
VAR ComparisonDate = [History Comparison Start Date]
RETURN
    IF(
        NOT ISBLANK(ComparisonDate),
        CALCULATE(
            [History Scan Records],
            REMOVEFILTERS(HistoryRuns),
            HistoryRuns[snapshot_date] = ComparisonDate
        )
    )
```

### 6. Replace: History Scans - End

```dax
History Scans - End =
VAR ComparisonDate = [History Comparison End Date]
RETURN
    IF(
        NOT ISBLANK(ComparisonDate),
        CALCULATE(
            [History Scan Records],
            REMOVEFILTERS(HistoryRuns),
            HistoryRuns[snapshot_date] = ComparisonDate
        )
    )
```

### 7. Replace: History Resolution - End %

```dax
History Resolution - End % =
VAR ComparisonDate = [History Comparison End Date]
RETURN
    IF(
        NOT ISBLANK(ComparisonDate),
        CALCULATE(
            [History Resolution %],
            REMOVEFILTERS(HistoryRuns),
            HistoryRuns[snapshot_date] = ComparisonDate
        )
    )
```

### 8. Replace: History Net Backlog Change

```dax
History Net Backlog Change =
VAR ComparisonStart = [History Comparison Start Date]
VAR ComparisonEnd = [History Comparison End Date]
VAR StartValue = [History Pending - Start]
VAR EndValue = [History Pending - End]
RETURN
    IF(
        NOT ISBLANK(ComparisonStart)
            && NOT ISBLANK(ComparisonEnd)
            && ComparisonStart < ComparisonEnd
            && NOT ISBLANK(StartValue)
            && NOT ISBLANK(EndValue),
        EndValue - StartValue
    )
```

### 9. Replace: History Net Backlog Change Display

```dax
History Net Backlog Change Display =
VAR ComparisonStart = [History Comparison Start Date]
VAR ComparisonEnd = [History Comparison End Date]
VAR NetChange = [History Net Backlog Change]
RETURN
    SWITCH(
        TRUE(),
        ISBLANK(ComparisonStart) || ISBLANK(ComparisonEnd),
            "No observations for selection",
        ComparisonStart = ComparisonEnd,
            "One observation - change unavailable",
        ISBLANK(NetChange),
            "Pending-file data unavailable",
        NetChange > 0,
            "Backlog increased by " & FORMAT(NetChange, "#,##0") & " files",
        NetChange < 0,
            "Backlog decreased by " & FORMAT(ABS(NetChange), "#,##0") & " files",
        "No net change"
    )
```

### 10. Replace: History Selected Period

```dax
History Selected Period =
VAR AvailableRuns =
    FILTER(
        ALLSELECTED(HistoryRuns),
        NOT ISBLANK(HistoryRuns[snapshot_date])
            && CALCULATE(COUNTROWS(ScanHistory)) > 0
    )
VAR ObservationCount = COUNTROWS(AvailableRuns)
VAR ComparisonStart = MINX(AvailableRuns, HistoryRuns[snapshot_date])
VAR ComparisonEnd = MAXX(AvailableRuns, HistoryRuns[snapshot_date])
VAR WindowStart = MINX(ALLSELECTED(HistoryRuns), HistoryRuns[snapshot_date])
VAR WindowEnd = MAXX(ALLSELECTED(HistoryRuns), HistoryRuns[snapshot_date])
VAR CoverageNote =
    SWITCH(
        TRUE(),
        ComparisonStart > WindowStart && ComparisonEnd < WindowEnd,
            " | History starts later and ends earlier than selected window",
        ComparisonStart > WindowStart,
            " | History starts later than selected window",
        ComparisonEnd < WindowEnd,
            " | History ends earlier than selected window",
        ""
    )
RETURN
    IF(
        ObservationCount > 0,
        "Observed: " & FORMAT(ComparisonStart, "dd MMM yyyy")
            & " to " & FORMAT(ComparisonEnd, "dd MMM yyyy")
            & " | " & FORMAT(ObservationCount, "0")
            & IF(ObservationCount = 1, " observed day (UTC)", " observed days (UTC)")
            & CoverageNote,
        "No observations for selection"
    )
```

### 11. Replace: History Endpoint Coverage

```dax
History Endpoint Coverage =
VAR ComparisonStart = [History Comparison Start Date]
VAR ComparisonEnd = [History Comparison End Date]
VAR WindowStart = MINX(ALLSELECTED(HistoryRuns), HistoryRuns[snapshot_date])
VAR WindowEnd = MAXX(ALLSELECTED(HistoryRuns), HistoryRuns[snapshot_date])
RETURN
    SWITCH(
        TRUE(),
        ISBLANK(ComparisonStart) || ISBLANK(ComparisonEnd), BLANK(),
        ComparisonStart = ComparisonEnd, "One observation",
        ComparisonStart > WindowStart && ComparisonEnd < WindowEnd,
            "Starts later; ends earlier",
        ComparisonStart > WindowStart, "Starts later",
        ComparisonEnd < WindowEnd, "Ends earlier",
        "Reaches selected boundaries"
    )
```

## 3. Set the formats

Select each measure in the Data pane and use Measure tools:

| Measures | Format |
| --- | --- |
| History Comparison Start Date; History Comparison End Date | Date, preferably dd MMM yyyy |
| History Pending - Start / End; History Scans - Start / End; History Net Backlog Change | Whole number |
| History Resolution - End % | Percentage, one decimal |
| History Net Backlog Change Display; History Selected Period; History Endpoint Coverage | Text result; no numeric format needed |

## 4. Update the existing cards and period label

Keep the existing four KPI cards:

| Card title | Value |
| --- | --- |
| Pending Files — Latest Available Observation | History Pending - End |
| Net Backlog Change | History Net Backlog Change Display |
| Identification Completion Rate — Latest Available Observation | History Resolution - End % |
| Scans in Scope — Latest Available Observation | History Scans - End |

The last card title also addresses F17, but do not mark F17 complete until the user
confirms the title has actually been changed.

Use the small Comparison Period card added during diagnosis with **History Selected Period**.
If it is not present, insert one small Card and add that existing measure.
Give the text enough width/wrapping so both dates and any coverage note are visible.
This is a supporting label, not another large KPI.

Use this page note:
> Net change = last available pending count minus first available pending count within the selected date window. Changes can reflect identification work or changes in scan scope.

Keep the chart Y-axis measures unchanged:
- Pending trend: History Pending Files.
- Resolution trend: History Resolution %.

## 5. Make the Project Comparison table show its actual dates

Select the existing Project Comparison matrix/table.
Keep the existing project field and numeric values.

Add these measures to Values, immediately before Start Pending:
1. History Comparison Start Date — rename for this visual to **Observed From**.
2. History Comparison End Date — rename for this visual to **Observed Through**.

Rename the existing History Endpoint Coverage header to **Observation Coverage**.
Its new wording refers to whether this row's available observations reach the first
and last loaded snapshot dates inside the date selection. It does not guarantee that
every scan is present or that every intermediate day was collected.

The final order is:
Project | Observed From | Observed Through | Start Pending | End Pending |
Net Change | Start Scans | End Scans | Observation Coverage.

Keep Show items with no data OFF. Format the two date measures as dates.
A project's automatic range is evaluated for that row; the total row recomputes its
own range. This is intentional and is why the date columns must be visible.

## 6. Keep filter interactions and defaults consistent

1. Clear the historical date slicer selection so the report opens with all available
   history. Keep it using HistoryRuns[snapshot_date], plain Date, Between.
2. Retain the existing Page 4 BU/project/scan/employee filters and their interactions
   with the cards, charts, period label, and matrix.
3. Select each trend chart > Format > Edit interactions. Set its interaction with
   the four endpoint KPI cards, Comparison Period card, and Project Comparison
   matrix to **None**. Use the date slicer to control the comparison interval.
   This avoids an accidental click on one point becoming a one-day comparison.
   Leave slicer-to-visual filtering enabled.
4. If Page 4 has a Reset Filters bookmark, update it with the date and other slicers
   cleared, following its existing Selected visuals/Data ON setup.
   Keep Open/Close filter-panel bookmarks Data OFF.
5. Save with the date slicer cleared. Existing reader personal/persistent filters may
   still need Reset to default in the published report.

## 7. Validate before marking F07 complete

| Check | Expected result |
| --- | --- |
| The reported 12-to-0 scan, date slicer cleared | -12 numeric change; Backlog decreased by 12 files; actual first/last dates visible |
| Date window begins before that scan appeared | Same available-date comparison; period/coverage reports that history starts later |
| Window starts after the 12-file observation and includes two later zero observations | No net change |
| Exactly one recorded day within the window | One observation - change unavailable; latest count still shows the recorded value |
| No selected scan records inside the window | No observations for selection; numeric endpoints remain blank |
| Scan disappears before the final loaded date | Last available date is shown; Ends earlier warning; disappearance is not converted to zero |
| Several scans or projects selected | Card equals the latest available aggregate minus earliest available aggregate; compare to chart points for that scope |
| A matrix project starts later than other projects | That row shows its own Observed From/Through dates; its net change uses those dates |
| BU/employee filters and View as role tests | Dates and counts reflect only allowed, selected ScanHistory rows |
| Click a chart point after setting interactions to None | Endpoint cards and comparison period remain unchanged |
| Clear all filters | Full-history aggregate returns, using its actual observation dates |

Status: code prepared and reviewed against the existing schema and Microsoft DAX
semantics. Power BI Desktop execution, report interactions, and role validation must
be completed in the work report. No claim of a local DAX-engine test is made.
Keep F07 **In progress** until the user confirms these checks.

## References

- [Original Page 4 model and base measures](https://github.com/MacrocosmicExploration/fossid-executive-dashboard/blob/feature/vulnerability-vex-snapshots/docs/POWER_BI_PAGE_4_BUILD_GUIDE.md)
- [Microsoft ALLSELECTED](https://learn.microsoft.com/en-us/dax/allselected-function-dax)
- [Microsoft CALCULATE](https://learn.microsoft.com/en-us/dax/calculate-function-dax)
- [Microsoft REMOVEFILTERS](https://learn.microsoft.com/en-us/dax/removefilters-function-dax)
