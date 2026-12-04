# Walkthrough: the table, the decision, the hard part

This page explains the project in the order I would explain it to someone at a whiteboard.

## 1. What the data looks like
The report rests on one fact table at **one row per unit per day** (`core.v_unit_day`):

| date_key | jalali_year | jalali_month | unit_code | produced_t | operating_h | unplanned_down_h | day_type | natural_gas_knm3 | power_mwh | steam_t |
|---|---|---|---|---|---|---|---|---|---|---|
| 2023-12-14 | 1402 | 9 | NH3 | 0.0 | 0.0 | 24.0 | Stop or restart that day | 0.00 | 1.44 | 0.0 |
| 2024-07-02 | 1403 | 4 | NH3 | 1,068.7 | 24.0 | 0.0 | Full day running | 978.07 | 41.96 | 0.0 |

The first row is a day in a gas curtailment (event DT-00052): no production and no gas, but the plant still draws standby power. The second is a normal summer day, at about 915 Nm³ of gas per tonne, slightly above the 900 norm because hot weather reduces the plant's efficiency.

Around it:
- **dim_date** has both calendars: Gregorian `date_key` and the Jalali year, month and day.
- **dim_unit** holds design capacity and the energy norm per tonne.
- **fact_downtime_event** has one row per stop, with cause and planned/unplanned. **fact_downtime_daily** splits each stop across the days it touches.
- **fact_plan_monthly** has the plan per unit per Jalali month.

The daily table comes from three source systems with different habits:
- The shift log is typed in by shift supervisors, with Jalali dates as text.
- The energy meters export ISO dates.
- The downtime log records start and end timestamps.

## 2. What a manager decides with it
- **Plant manager:** "Are we on plan this month, and if not, why?"
  - In the data, ammonia and urea miss plan by about 2–3 % a year. Most of the gap sits in the winter months, Azar and Dey.
  - The downtime page shows why: **feed gas curtailment**, an external cut in natural-gas supply, is the largest unplanned loss. It cost about 22,000 t in FY 1403, ahead of all mechanical failures together (about 13,600 t).
  - The decision this supports is planning, not maintenance. Build winter curtailment into the monthly plan and into sales commitments, instead of reporting it as a surprise every year.
- **Maintenance manager:** "Which failures should we fix first?"
  - Ranked by tonnes lost rather than by number of events, mechanical failures come first. Instrumentation trips are the most frequent (21 events) but each one is short.
  - Turnaround overruns cost about 8,700 t, which is an argument for better turnaround planning.
- **Energy / technical manager:** "Why is gas per tonne above norm?"
  - On days with a stop or restart, the ammonia plant used about 991 Nm³/t, against 905 on full running days: roughly 9–10 % more gas per tonne.
  - Fewer short trips therefore save both tonnes and gas.

The data is synthetic, so these numbers show what the report can reveal. They are not facts about any real plant.

## 3. The hardest part: two calendars
The plant plans and reports in Jalali months, and its fiscal year starts on 1 Farvardin (around 21 March). The energy system and Power BI think in Gregorian dates.

The problems:
- A Jalali month does not line up with a Gregorian month. For example, Farvardin runs from about 21 March to 20 April.
- Built-in Power BI time intelligence (previous month, year to date) silently uses Gregorian months.
- The shift log stores Jalali dates as **text**, and about 4 % of rows use Persian digits (`۱۴۰۲/۰۱/۳۰`). Those rows didn't match anything until the digits were translated.

What I did:
1. **A calendar table holding both calendars, one row per day.** It is generated once with .NET's `PersianCalendar`. Text dates are joined to the calendar rather than parsed, so every Jalali date maps to exactly one Gregorian date.
2. **The Persian digits are translated in SQL** with `translate()` before the join. A quality check confirms that no row is left unmatched.
3. **The monthly plan stays at its own grain.** The plan has no relationship to the date table; the `[Plan t]` measure uses `TREATAS` to pass the visible Jalali months to it.
4. **Jalali time intelligence uses a month index** (`jalali_year * 12 + jalali_month`), so "previous month" means the previous Jalali month.

Smaller problems along the way:
- **Duplicate shift entries:** 50 rows were removed as exact repeats.
- **Inconsistent unit codes:** `nh3`, ` NH3` and `A.N.` were normalised.
- **Stops that cross midnight:** they are split into daily hours so that daily availability is exact.
