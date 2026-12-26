# Expected results

These numbers come from the generated data (`data/generate_data.ps1`, seed 42). They were recalculated outside the database. Your SQL views and Power BI report should match them, apart from rounding.

**Checked on 2026-12-26 with SQL Server 2022 (`sql/test_expected.sql`, run by GitHub Actions): everything matches.** The SQL views round each month before adding them up, so yearly tonnes can differ by up to 2 t, and some loss and hour figures by 1 in the last digit.

## Cleaning (03_transform.sql, 05_quality_checks.sql)
| Check | Expected |
|---|---|
| Shift-log rows in the raw file | 8,822 |
| Dates written with Persian digits (fixed) | 335 |
| Rows with a non-standard unit spelling (fixed) | 527 |
| Duplicate rows removed | 50 |
| Dates not matching the calendar | 0 |
| Unit-days without 3 shift rows | 0 |

## Production vs plan by fiscal year
| FY | Unit | Produced t | Plan t | Attainment | Availability |
|---|---|---|---|---|---|
| 1402 | NH3 | 362,316 | 374,800 | 96.7 % | 90.2 % |
| 1402 | UREA | 543,738 | 562,100 | 96.7 % | 89.0 % |
| 1402 | HNO3 | 128,310 | 127,900 | 100.3 % | 94.8 % |
| 1402 | AN | 144,739 | 144,100 | 100.4 % | 94.5 % |
| 1403 | NH3 | 363,731 | 375,900 | 96.8 % | 90.1 % |
| 1403 | UREA | 552,257 | 563,700 | 98.0 % | 90.4 % |
| 1403 | HNO3 | 128,029 | 128,400 | 99.7 % | 94.2 % |
| 1403 | AN | 145,827 | 144,700 | 100.8 % | 95.5 % |

## Worst months (attainment)
| FY | Month | Unit | Produced t | Plan t | Attainment |
|---|---|---|---|---|---|
| 1402 | Azar | UREA | 37,328 | 48,600 | 76.8 % |
| 1402 | Azar | NH3 | 25,637 | 32,400 | 79.1 % |
| 1403 | Ordibehesht | UREA | 17,209 | 21,100 | 81.6 % |
| 1403 | Dey | NH3 | 26,836 | 32,400 | 82.8 % |

## Unplanned downtime, FY 1403, all units
| Cause | Events | Hours | Est. lost t |
|---|---|---|---|
| Feed gas curtailment | 6 | 380.0 | 22,088 |
| Mechanical | 13 | 396.5 | 13,611 |
| Turnaround overrun | 4 | 234.0 | 8,730 |
| Electrical | 14 | 112.8 | 5,051 |
| Instrumentation | 21 | 100.4 | 4,322 |
| Process upset | 11 | 52.6 | 2,425 |

"Events" counts each event once per unit. Gas curtailment stops both ammonia and urea, so its 3 events appear as 6.

## Energy, ammonia plant (both years)
| Day type | Days | Gas per t |
|---|---|---|
| Full day running | 616 | 905 Nm³/t |
| Stop or restart that day | 65 | 991 Nm³/t |
