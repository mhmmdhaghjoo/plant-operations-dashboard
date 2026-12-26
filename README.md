# Plant operations dashboard

**English** · [Deutsch](README.de.md) · [![tests](https://github.com/mhmmdhaghjoo/plant-operations-dashboard/actions/workflows/sql.yml/badge.svg)](https://github.com/mhmmdhaghjoo/plant-operations-dashboard/actions/workflows/sql.yml)

> Case study: [mhmmdhaghjoo.github.io/plant-operations](https://mhmmdhaghjoo.github.io/plant-operations/) · Author: [Mohammad Haghjoo](https://www.linkedin.com/in/mhmmdhaghjoo/) on LinkedIn

A management report for a nitrogen-fertilizer plant: production against plan, downtime and energy use. It is built with SQL Server (T-SQL) and Power BI on two years of synthetic data.

I worked for several years on databases and reporting in the petrochemical industry. This project rebuilds that kind of reporting from scratch, in the open, with made-up data. **No employer data is used, and the plant is fictional.**

![Overview page](docs/img/overview.jpg)

| Downtime | Energy |
|---|---|
| ![Downtime page](docs/img/downtime.jpg) | ![Energy page](docs/img/energy.jpg) |

## Who it is for and what they can answer
| Reader | Question | Where |
|---|---|---|
| Plant manager | Are we on plan this month? If not, which unit and why? | Overview page |
| Maintenance manager | Which failures cost the most tonnes? | Downtime page (Pareto by lost tonnes) |
| Energy / technical manager | Why is gas per tonne above the norm? | Energy page |

## What the data shows
These figures come from the synthetic data set:
- Ammonia and urea finish each year **2–3 % below plan**. The worst months are Azar and Dey (December–January).
- The largest unplanned loss is **winter feed-gas curtailment**: about 22,000 t in FY 1403. That is more than all mechanical failures together (about 13,600 t). This makes it a planning issue, not a maintenance issue.
- **Instrumentation trips** are the most frequent stops (21 in FY 1403), but they are short. **Mechanical** failures cost more tonnes.
- On days with a stop or restart, the ammonia plant uses **about 10 % more gas per tonne** (991 vs 905 Nm³/t).

## Report design
- Each page answers one manager's question and uses the same layout: a header band with slicers, a row of KPI cards, two main charts, then the detail and a short text box with the findings.
- A custom theme (`PlantOps.json`) sets the colours and the card style. Red, amber and teal mean the same thing on every page: below plan, close to plan, on plan.
- Colour rules are DAX measures (`[Attainment color]`, `[Gap color]`), so the thresholds live in one place in the model.
- Visuals beyond bar charts: a KPI visual with the monthly trend against the goal, a Pareto with a cumulative-share line, and a bubble chart that separates frequent short stops from rare costly ones.

[docs/walkthrough.md](docs/walkthrough.md) covers the main table, the decisions each page supports, and the hardest problem in the project: Jalali and Gregorian calendars in one model.

## How it works
```
data/generate_data.ps1        synthetic source files (seed 42)
        │
        ▼
data/raw/*.csv  ─BULK INSERT▶  staging schema (text, as exported)
                                │  03_transform.sql: Persian digits → Latin,
                                │  unit codes normalised, duplicates removed,
                                │  Jalali text dates joined to the calendar,
                                │  stops split into daily hours
                                ▼
                           core schema (star schema + views)
                                │
                                ▼
                    Power BI: model, DAX measures, 3 pages
```

## Run it
You need SQL Server 2022 (the free Developer edition is enough, with `sqlcmd`) and Power BI Desktop. The CSV files are already in the repository, so the generator only has to run if you want to change the data.

```powershell
# optional: regenerate the data
powershell -ExecutionPolicy Bypass -File data\generate_data.ps1

# build the database (run from the repository root)
sqlcmd -S localhost -E -C -b -i sql/run_all.sql -v DataDir="$PWD\data"
```

The last step prints the data-quality checks. Compare them, and the view results, with [docs/expected_results.md](docs/expected_results.md); `sql/verify_results.sql` prints all of them and `sql/test_expected.sql` compares them. SQL Server reads the CSV files itself (`BULK INSERT`), so its service account needs read access to the `data` folder. GitHub Actions builds and compares everything on every push in a temporary SQL Server 2022 container.

Then open `powerbi/plant-operations-dashboard.pbip` in Power BI Desktop and click **Refresh**. The report is stored as a Power BI project, so the model and every visual are readable text files. The data isn't stored in Git, and the first refresh loads it from SQL Server. [powerbi/BUILD_GUIDE.md](powerbi/BUILD_GUIDE.md) explains how the same report is built from scratch.

## Repository layout
| Path | Content |
|---|---|
| `data/` | Generator, raw CSVs, calendar and unit reference |
| `sql/` | Schema, load, transform, reporting views, quality checks |
| `powerbi/` | Power BI project (model and three report pages), DAX measures, build guide |
| `docs/` | Walkthrough, data dictionary, expected results, screenshots |

## Limits
- The data is generated. Patterns such as the winter gas cuts and higher energy use on restart days are built into the generator. The report finds them again; it doesn't discover anything new about real plants.
- Lost tonnes are an estimate: hours down × design capacity × 93 %.
- The plan is compared at Jalali-month level. A part-month filter still shows the whole month's plan.

## Licence
Code and report files: [MIT](LICENSE). The data is generated by `data/generate_data.ps1` and is covered by the same licence.
