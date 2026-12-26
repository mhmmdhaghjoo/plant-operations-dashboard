# Building the Power BI report

**The finished report is already in the repository.** It is saved as a Power BI project (PBIP), so the model and every visual are plain text that Git can track:
- `plant-operations-dashboard.SemanticModel/model.bim`: tables, relationships, calculated columns and measures
- `plant-operations-dashboard.Report/definition/`: three pages (Overview, Downtime, Energy), one JSON file per visual

To open it:
1. Build the database (see the main README).
2. Open `plant-operations-dashboard.pbip` in Power BI Desktop.
3. Click **Refresh**. The data isn't stored in Git, so the first refresh loads it from SQL Server. Sign in with your Windows account.

The steps below show how the same report is built from scratch. Every step is something an interviewer can ask about.

## 1. Get data
1. Run the SQL build first (see the main README). That creates the database `plant_ops`.
2. In Power BI Desktop, choose **Get data → SQL Server database**. Server: `localhost`, database: `plant_ops`, mode: **Import**.
3. Load these objects and rename them as shown:

| SQL Server object | Name in Power BI |
|---|---|
| `core.dim_date` | dim_date |
| `core.dim_unit` | dim_unit |
| `core.v_unit_day` | fact_unit_day |
| `core.fact_downtime_daily` | fact_downtime_daily |
| `core.fact_downtime_event` | fact_downtime_event |
| `core.fact_plan_monthly` | fact_plan_monthly |

If Power BI warns that the connection is not encrypted, a local test server without a certificate is the reason; accept it only for `localhost`.

## 2. Model
Create these relationships (single direction, one-to-many):

| From (one) | To (many) | Column |
|---|---|---|
| dim_date | fact_unit_day | date_key |
| dim_date | fact_downtime_daily | date_key |
| dim_unit | fact_unit_day | unit_code |
| dim_unit | fact_downtime_daily | unit_code |
| dim_unit | fact_plan_monthly | unit_code |
| fact_downtime_event | fact_downtime_daily | event_id |

- **Don't** relate `fact_plan_monthly` to `dim_date`. The plan is per Jalali month, and the `[Plan t]` measure handles it with TREATAS.
- **Don't** relate `fact_downtime_event` to `dim_unit` or `dim_date`. That would create a second filter path to `fact_downtime_daily`.
- Mark `dim_date` as a date table (`date_key`).
- Add the two calculated columns from the top of `measures.dax`. Then sort `JalaliYearMonth` by `JalaliMonthIndex`, and sort `jalali_month_name` by `jalali_month`.
- Hide the key columns in the fact tables.

## 3. Measures
Create a table called `_Measures` (Enter data, one empty column). Then either:
- **Fast:** open **TMDL view**, paste [measures.tmdl](measures.tmdl) and click **Apply**. This adds all 24 measures with formats and display folders.
- **By hand:** add every measure from `measures.dax` with **New measure**.

Then hide the empty column in `_Measures`. Formats:
- Use percent for the `%` measures.
- Use whole numbers with a thousands separator for tonnes.

The two measures in the `Formatting` folder return hex colours. They drive conditional formatting ("Format style: Field value"), so the colour rules live in the model, not in each visual.

## 4. Theme and pages
**Theme:** View > Themes > Browse for themes, and pick `plant-operations-dashboard.Report/StaticResources/RegisteredResources/PlantOps.json`. It sets the colours (navy, blue, amber, teal, red), a light grey page, white rounded cards with a soft shadow, and the fonts.

Every page uses the same frame: a navy header band (title, one-line subtitle, slicers on the right), a row of KPI cards, two large charts, then a detail visual and a short text box that says what the page shows.

**Page 1: Plant overview** (for the plant manager)
- Slicers in the header: `dim_date[jalali_year]` as tiles, `dim_unit[unit_name]` as a dropdown.
- KPI visual "Latest month vs plan": value `[Produced t]`, trend axis `JalaliYearMonth`, target `[Plan t]`.
- Cards: Plan attainment %, Availability %, Unplanned downtime h, Est. lost t.
- Combo chart: axis `JalaliYearMonth`; columns `[Produced t]`; line `[Plan t]`.
- Bar chart "Gap to plan by unit": `[Gap to plan t]` by `unit_name`, bar colour from `[Gap color]`.
- Matrix: rows `unit_name`; values Produced t, Plan t, Gap to plan t, Plan attainment %, Availability %, Unplanned downtime h. Background of the attainment column from `[Attainment color]`.

**Page 2: Downtime** (for the maintenance manager; page filter `is_planned = False`)
- Cards: Unplanned events, Unplanned downtime h, Est. lost t, Lost t per event.
- Pareto (line and clustered column chart): axis `cause_category`, sorted by `[Est. lost t]` descending; columns `[Est. lost t]`; line `[Pareto cumulative %]` on the secondary axis.
- Scatter "Frequency vs severity": details `cause_category`; X `[Unplanned events]`; Y `[Lost t per event]`; size `[Est. lost t]`.
- Stacked column chart: axis `JalaliYearMonth`; legend `cause_category`; value `[Unplanned downtime h]`.
- Table of the longest stops: event_id, unit_code, start_time, cause_category, duration_h (sorted descending).

**Page 3: Energy** (for the energy or technical manager; page filter unit = NH3)
- Cards: Gas per t, Gas vs norm %, Restart gas penalty %, Power per t.
- Line chart: axis `JalaliYearMonth`; values `[Gas per t (Nm3/t)]` and `[Gas norm (Nm3/t)]`.
- Column chart: axis `fact_unit_day[day_type]`; value `[Gas per t (Nm3/t)]`; Y axis starting at 850 so the gap is visible (the subtitle says so).
- Scatter: details `JalaliYearMonth`; X `[Restart days]`; Y `[Gas per t (Nm3/t)]`.
## 5. Check against SQL
The totals in Power BI must match the SQL views. `docs/expected_results.md` lists the numbers to compare.

## 6. Publish (optional)
**Publish to web** makes a report public. Only do this with synthetic data like this. Otherwise, add screenshots to `docs/img/` and link them from the README.
