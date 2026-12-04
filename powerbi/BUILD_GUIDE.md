# Building the Power BI report

**The finished report is already in the repository.** It is saved as a Power BI project (PBIP), so the model and every visual are plain text that Git can track:
- `plant-operations-dashboard.SemanticModel/model.bim`: tables, relationships, calculated columns and measures
- `plant-operations-dashboard.Report/definition/`: three pages (Overview, Downtime, Energy), one JSON file per visual

To open it:
1. Build the database (see the main README).
2. Open `plant-operations-dashboard.pbip` in Power BI Desktop.
3. Click **Refresh**. The data isn't stored in Git, so the first refresh loads it from PostgreSQL. It asks for the `postgres` password.

The steps below show how the same report is built from scratch. Every step is something an interviewer can ask about.

## 1. Get data
1. Run the SQL build first (see the main README). That creates the database `plant_ops`.
2. In Power BI Desktop, choose **Get data → PostgreSQL database**. Server: `localhost`, database: `plant_ops`, mode: **Import**.
3. Load these objects and rename them as shown:

| PostgreSQL object | Name in Power BI |
|---|---|
| `core.dim_date` | dim_date |
| `core.dim_unit` | dim_unit |
| `core.v_unit_day` | fact_unit_day |
| `core.fact_downtime_daily` | fact_downtime_daily |
| `core.fact_downtime_event` | fact_downtime_event |
| `core.fact_plan_monthly` | fact_plan_monthly |

If Power BI asks for an Npgsql driver, current Power BI Desktop versions include it. Older versions need the Npgsql installer.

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
- **Fast:** open **TMDL view**, paste [measures.tmdl](measures.tmdl) and click **Apply**. This adds all 17 measures with formats and display folders.
- **By hand:** add every measure from `measures.dax` with **New measure**.

Then hide the empty column in `_Measures`. Formats:
- Use percent for the `%` measures.
- Use whole numbers with a thousands separator for tonnes.

## 4. Pages
**Page 1: Plant overview** (for the plant manager)
- Slicers: `dim_date[jalali_year]` (fiscal year) and `dim_unit[unit_name]`.
- Cards: Produced t, Plan attainment %, Availability %, Unplanned downtime h, Est. lost t.
- Combo chart: axis `JalaliYearMonth`; columns `[Produced t]`; line `[Plan t]`.
- Matrix: rows `unit_name`; values Produced t, Plan t, Plan attainment %, Availability %. Add conditional formatting on attainment: red below 90 %, amber 90–98 %, green above 98 %.

**Page 2: Downtime** (for the maintenance manager)
- Bar chart, sorted descending: axis `fact_downtime_event[cause_category]`; value `[Est. lost t]`. This is the Pareto.
- Filter the page to `is_planned = False`, or add it as a slicer.
- Matrix: rows `unit_code`, columns `cause_category`, values `[Unplanned downtime h]`.
- Table of the longest events: event_id, unit_code, start_time, cause_category, duration_h.

**Page 3: Energy** (for the energy or technical manager)
- Line chart: axis `JalaliYearMonth`; value `[Gas per t (Nm3/t)]`; filter unit = NH3. Add a constant line at 900 for the design norm.
- Clustered bar: axis `fact_unit_day[day_type]`; value `[Gas per t (Nm3/t)]`. It shows how much more gas a tonne costs on days with a stop or restart.

## 5. Check against SQL
The totals in Power BI must match the SQL views. `docs/expected_results.md` lists the numbers to compare.

## 6. Publish (optional)
**Publish to web** makes a report public. Only do this with synthetic data like this. Otherwise, add screenshots to `docs/img/` and link them from the README.
