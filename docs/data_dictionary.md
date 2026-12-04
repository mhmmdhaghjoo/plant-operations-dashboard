# Data dictionary

All data is synthetic, and the plant is fictional. The units, capacities and energy norms are realistic in order of magnitude for a nitrogen-fertilizer plant, but they describe no real site.

## Raw files (`data/raw/`)
| File | Source system it imitates | Grain | Known problems (on purpose) |
|---|---|---|---|
| `production_shift_log.csv` | Shift supervisors' log | unit × day × shift | Jalali dates as text, 4 % in Persian digits; inconsistent unit codes; 0.6 % duplicate rows |
| `energy_daily.csv` | Energy metering | unit × day | ISO dates; none |
| `downtime_events.csv` | Maintenance / shift event log | one stop | Stops cross midnight; the last event may run past the data period |
| `production_plan_monthly.csv` | Planning department | unit × Jalali month | Jalali month grain, not dates |

## Reference files (`data/ref/`)
| File | Content |
|---|---|
| `calendar.csv` | One row per day, 2023-03-21 to 2025-03-20 (FY 1402–1403), with Gregorian and Jalali parts. Friday is the weekend day. |
| `units.csv` | Units, design capacity (t/day), and gas, power and steam norms per tonne |

## Units
| Code | Unit | Capacity t/day | Gas norm Nm³/t | Power norm kWh/t | Steam norm t/t |
|---|---|---|---|---|---|
| NH3 | Ammonia plant | 1,200 | 900 | 40 | 0 |
| UREA | Urea plant | 1,800 | 0 | 110 | 0.95 |
| HNO3 | Nitric acid plant | 400 | 0 | 8 | 0 |
| AN | Ammonium nitrate plant | 450 | 0 | 25 | 0.25 |

## Core tables (`core` schema)
| Table / view | Grain | Notes |
|---|---|---|
| `dim_date` | day | Key `date_key`; `jalali_year` is the fiscal year |
| `dim_unit` | unit | |
| `fact_production_daily` | unit × day | Sum of cleaned shifts; `shift_rows` should be 3 |
| `fact_energy_daily` | unit × day | |
| `fact_downtime_event` | stop | `duration_h` is computed; `is_planned` separates turnarounds |
| `fact_downtime_daily` | stop × day | The hours of each stop that fall on each day |
| `fact_plan_monthly` | unit × Jalali month | |
| `v_unit_day` | unit × day | Production, operating hours, energy and day type in one row; the main Power BI fact table |
| `v_plan_attainment_monthly` | unit × Jalali month | Actual vs plan, availability |
| `v_downtime_pareto` | FY × unit × cause | Hours and estimated lost tonnes |
| `v_energy_restart_effect` | unit × day type | Gas and power per tonne |

## How the generator behaves
- Units run at about 93 % of capacity (±3 %). Ammonia loses about 4 % in June–August.
- A planned turnaround happens every Ordibehesht. Ammonia and urea stop together; the other two units are staggered. Overruns of 0–5 days are logged as unplanned.
- Winter feed-gas curtailment stops ammonia and urea for 2–7 days, 2–3 times a winter.
- Random trips are instrumentation (40 %, short), mechanical (25 %, long), electrical (20 %) and process upset (15 %).
- On days with a stop or restart, energy per tonne is about 10 % higher.
- The monthly plan is 90 % of capacity on all days except scheduled turnaround days.
