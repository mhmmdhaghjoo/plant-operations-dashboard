# Generates the synthetic data set for the plant-operations dashboard.
# Every number is made up. The plant is fictional. Output is deterministic (fixed seed).
# Usage:  powershell -ExecutionPolicy Bypass -File data\generate_data.ps1

$ErrorActionPreference = 'Stop'
$root   = Split-Path -Parent $MyInvocation.MyCommand.Path
$rawDir = Join-Path $root 'raw'
$refDir = Join-Path $root 'ref'
New-Item -ItemType Directory -Force $rawDir, $refDir | Out-Null

$rng = New-Object System.Random 42
function Get-Normal([double]$mean, [double]$sd) {
    $u1 = 1.0 - $rng.NextDouble(); $u2 = $rng.NextDouble()
    return $mean + $sd * [Math]::Sqrt(-2.0 * [Math]::Log($u1)) * [Math]::Sin(2.0 * [Math]::PI * $u2)
}
function Limit([double]$v, [double]$lo, [double]$hi) { [Math]::Min($hi, [Math]::Max($lo, $v)) }
$inv = [Globalization.CultureInfo]::InvariantCulture
function F([double]$v, [int]$d = 1) { [Math]::Round($v, $d).ToString($inv) }

# ---------- reference data ----------
$units = @(
    [pscustomobject]@{ code='NH3';  name='Ammonia plant';           product='Ammonia';           cap=1200; gas=900; power=40;  steam=0.00; pUnplanned=0.050; ta=18 }
    [pscustomobject]@{ code='UREA'; name='Urea plant';              product='Urea (granular)';   cap=1800; gas=0;   power=110; steam=0.95; pUnplanned=0.045; ta=18 }
    [pscustomobject]@{ code='HNO3'; name='Nitric acid plant';       product='Nitric acid';       cap=400;  gas=0;   power=8;   steam=0.00; pUnplanned=0.035; ta=10 }
    [pscustomobject]@{ code='AN';   name='Ammonium nitrate plant';  product='Ammonium nitrate';  cap=450;  gas=0;   power=25;  steam=0.25; pUnplanned=0.030; ta=10 }
)
$planRate = 0.90

$pc = New-Object System.Globalization.PersianCalendar
$jMonths = 'Farvardin','Ordibehesht','Khordad','Tir','Mordad','Shahrivar','Mehr','Aban','Azar','Dey','Bahman','Esfand'
$start = [datetime]'2023-03-21'   # 1402/01/01
$end   = [datetime]'2025-03-20'   # 1403/12/30
$days  = @(); for ($d = $start; $d -le $end; $d = $d.AddDays(1)) { $days += $d }

function Get-JDate([datetime]$d) { '{0:0000}/{1:00}/{2:00}' -f $pc.GetYear($d), $pc.GetMonth($d), $pc.GetDayOfMonth($d) }

# calendar
$cal = foreach ($d in $days) {
    [pscustomobject]@{
        date = $d.ToString('yyyy-MM-dd'); jalali_date = (Get-JDate $d)
        jalali_year = $pc.GetYear($d); jalali_month = $pc.GetMonth($d); jalali_day = $pc.GetDayOfMonth($d)
        jalali_month_name = $jMonths[$pc.GetMonth($d) - 1]
        year = $d.Year; month = $d.Month; day_of_week = $d.DayOfWeek.ToString()
        is_weekend = [int]($d.DayOfWeek -eq 'Friday')
    }
}
$cal | Export-Csv (Join-Path $refDir 'calendar.csv') -NoTypeInformation -Encoding UTF8
$units | Select-Object @{n='unit_code';e={$_.code}}, @{n='unit_name';e={$_.name}}, product,
    @{n='design_capacity_tpd';e={$_.cap}}, @{n='gas_norm_nm3_per_t';e={$_.gas}},
    @{n='power_norm_kwh_per_t';e={$_.power}}, @{n='steam_norm_t_per_t';e={$_.steam}} |
    Export-Csv (Join-Path $refDir 'units.csv') -NoTypeInformation -Encoding UTF8

# ---------- downtime events ----------
$events = New-Object System.Collections.ArrayList
function Test-Overlap($code, [datetime]$s, [datetime]$e) {
    foreach ($x in $events) { if ($x.unit -eq $code -and $s -lt $x.end -and $e -gt $x.start) { return $true } }
    return $false
}
function Add-Event($code, [datetime]$s, [datetime]$e, $cat, [int]$planned) {
    [void]$events.Add([pscustomobject]@{ unit=$code; start=$s; end=$e; cat=$cat; planned=$planned })
}

# planned turnarounds in Ordibehesht; NH3 and UREA together, the others staggered; overruns are unplanned
$scheduledTA = @{}
foreach ($jy in 1402, 1403) {
    $taStartNH3 = $pc.ToDateTime($jy, 2, 5 + $rng.Next(0, 8), 6, 0, 0, 0)
    foreach ($u in $units) {
        $s = if ($u.code -in 'NH3','UREA') { $taStartNH3 } else { $pc.ToDateTime($jy, 2, 20, 6, 0, 0, 0).AddDays($rng.Next(0, 6)) }
        $e = $s.AddDays($u.ta)
        Add-Event $u.code $s $e 'Planned turnaround' 1
        $scheduledTA["$($u.code)|$jy"] = @($s, $e)
        $over = $rng.Next(0, 6)
        if ($over -gt 0) { Add-Event $u.code $e $e.AddDays($over).AddHours($rng.Next(0, 12)) 'Turnaround overrun' 0 }
    }
}
# winter feed-gas curtailment (external): stops ammonia, and urea with it
foreach ($w in @([datetime]'2023-12-10', [datetime]'2024-12-10')) {
    $n = $rng.Next(2, 4); $cursor = $w.AddDays($rng.Next(0, 10))
    for ($i = 0; $i -lt $n; $i++) {
        $s = $cursor.AddHours($rng.Next(0, 24)); $e = $s.AddDays($rng.Next(2, 7)).AddHours($rng.Next(0, 24))
        foreach ($c in 'NH3','UREA') { Add-Event $c $s $e 'Feed gas curtailment' 0 }
        $cursor = $e.AddDays($rng.Next(6, 16))
    }
}
# random unplanned stops
$causes = @(
    @{ cat='Instrumentation';  w=0.40; lo=2; hi=10 }
    @{ cat='Mechanical';       w=0.25; lo=8; hi=72 }
    @{ cat='Electrical';       w=0.20; lo=3; hi=16 }
    @{ cat='Process upset';    w=0.15; lo=2; hi=12 }
)
foreach ($u in $units) {
    foreach ($d in $days) {
        if ($rng.NextDouble() -ge $u.pUnplanned) { continue }
        $r = $rng.NextDouble(); $acc = 0; $c = $causes[-1]
        foreach ($x in $causes) { $acc += $x.w; if ($r -lt $acc) { $c = $x; break } }
        $s = $d.AddHours($rng.Next(0, 24)).AddMinutes(15 * $rng.Next(0, 4))
        $e = $s.AddHours($c.lo + ($c.hi - $c.lo) * [Math]::Pow($rng.NextDouble(), 2))
        if (-not (Test-Overlap $u.code $s $e)) { Add-Event $u.code $s $e $c.cat 0 }
    }
}
$events = @($events | Where-Object { $_.start -le $end.AddDays(1) } | Sort-Object start, unit)
$i = 0
$events | ForEach-Object { $i++; [pscustomobject]@{
    event_id = 'DT-{0:00000}' -f $i; unit_code = $_.unit
    start_time = $_.start.ToString('yyyy-MM-dd HH:mm'); end_time = $_.end.ToString('yyyy-MM-dd HH:mm')
    cause_category = $_.cat; is_planned = $_.planned } } |
    Export-Csv (Join-Path $rawDir 'downtime_events.csv') -NoTypeInformation -Encoding UTF8

# ---------- daily production and energy (the "truth") ----------
function Get-DownHours($code, [datetime]$day) {
    $ds = $day; $de = $day.AddDays(1); $h = 0.0
    foreach ($x in $events) {
        if ($x.unit -ne $code -or $x.end -le $ds -or $x.start -ge $de) { continue }
        $s = if ($x.start -gt $ds) { $x.start } else { $ds }; $e = if ($x.end -lt $de) { $x.end } else { $de }
        $h += ($e - $s).TotalHours
    }
    return (Limit $h 0 24)
}
$daily = New-Object System.Collections.ArrayList
foreach ($u in $units) {
    $prevDown = 0.0
    foreach ($d in $days) {
        $down = Get-DownHours $u.code $d; $oh = 24 - $down
        $summer = $d.Month -in 6, 7, 8
        $rate = Limit (Get-Normal 0.93 0.03) 0.80 1.0
        if ($u.code -eq 'NH3' -and $summer) { $rate -= 0.04 }
        $prod = $u.cap * $rate * $oh / 24
        $restart = ($down -gt 0 -and $down -lt 24) -or ($prevDown -ge 24 -and $down -lt 24)
        $pen = if ($restart) { 0.10 } else { 0.0 }
        $gasF = 1 + (Get-Normal 0 0.015) + $pen + $(if ($summer -and $u.code -eq 'NH3') { 0.02 } else { 0 })
        $gas   = $prod * $u.gas * $gasF / 1000
        $power = $prod * $u.power * (1 + (Get-Normal 0 0.02) + $pen) / 1000 + $(if ($oh -eq 0) { $u.cap * $u.power * 0.03 / 1000 } else { 0 })
        $steam = $prod * $u.steam * (1 + (Get-Normal 0 0.02) + $pen)
        [void]$daily.Add([pscustomobject]@{ date=$d; unit=$u.code; oh=$oh; prod=$prod; gas=$gas; power=$power; steam=$steam; restart=$restart })
        $prevDown = $down
    }
}
$daily | ForEach-Object { [pscustomobject]@{ reading_date=$_.date.ToString('yyyy-MM-dd'); unit_code=$_.unit
    natural_gas_knm3=(F $_.gas 2); power_mwh=(F $_.power 2); steam_t=(F $_.steam 1) } } |
    Export-Csv (Join-Path $rawDir 'energy_daily.csv') -NoTypeInformation -Encoding UTF8

# ---------- shift log, as typed in by shift supervisors (with real-world mess) ----------
$pDigits = [char[]](0x06F0..0x06F9)
function ConvertTo-PersianDigits([string]$s) { -join ($s.ToCharArray() | ForEach-Object { if ($_ -match '\d') { $pDigits[[int][string]$_] } else { $_ } }) }
$unitSpelling = @{ NH3 = @('NH3','nh3',' NH3'); UREA = @('UREA','Urea','UREA '); HNO3 = @('HNO3','hno3'); AN = @('AN','A.N.') }
$shiftRows = New-Object System.Collections.ArrayList
foreach ($r in $daily) {
    $w = 1..3 | ForEach-Object { Limit (Get-Normal 1 0.05) 0.85 1.15 }; $sum = ($w | Measure-Object -Sum).Sum
    $names = 'Morning','Evening','Night'
    for ($k = 0; $k -lt 3; $k++) {
        $jd = Get-JDate $r.date
        if ($rng.NextDouble() -lt 0.04) { $jd = ConvertTo-PersianDigits $jd }
        $sp = $unitSpelling[$r.unit]; $un = if ($rng.NextDouble() -lt 0.10) { $sp[$rng.Next(0, $sp.Count)] } else { $sp[0] }
        $row = [pscustomobject]@{ jalali_date=$jd; shift=$names[$k]; unit=$un; produced_t=(F ($r.prod * $w[$k] / $sum) 1) }
        [void]$shiftRows.Add($row)
        if ($rng.NextDouble() -lt 0.006) { [void]$shiftRows.Add($row) }   # entered twice
    }
}
$shiftRows | Export-Csv (Join-Path $rawDir 'production_shift_log.csv') -NoTypeInformation -Encoding UTF8

# ---------- monthly plan by Jalali month (planning department) ----------
$plan = foreach ($u in $units) { foreach ($g in ($cal | Group-Object jalali_year, jalali_month)) {
    $jy = [int]$g.Group[0].jalali_year; $jm = [int]$g.Group[0].jalali_month
    $ta = $scheduledTA["$($u.code)|$jy"]; $taDays = 0
    foreach ($c in $g.Group) { $dd = [datetime]$c.date; if ($dd -ge $ta[0].Date -and $dd -lt $ta[1].Date) { $taDays++ } }
    [pscustomobject]@{ jalali_year=$jy; jalali_month=$jm; unit_code=$u.code
        plan_t = [Math]::Round($u.cap * $planRate * ($g.Count - $taDays) / 100) * 100 } } }
$plan | Export-Csv (Join-Path $rawDir 'production_plan_monthly.csv') -NoTypeInformation -Encoding UTF8

# Export-Csv in PS 5.1 writes a BOM; strip it and use LF line endings, as sql/02_load_staging.sql expects
Get-ChildItem $rawDir, $refDir -Filter *.csv | ForEach-Object {
    $t = [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8).Replace("`r`n", "`n")
    [IO.File]::WriteAllText($_.FullName, $t, (New-Object Text.UTF8Encoding $false))
}

# ---------- summary for checking ----------
"Days: $($days.Count)  Events: $($events.Count)  Shift rows: $($shiftRows.Count)"
$daily | Group-Object unit | ForEach-Object {
    $p = ($_.Group | Measure-Object prod -Sum).Sum
    "{0,-5} produced {1,12:N0} t   operating hours {2,7:N0}" -f $_.Name, $p, ($_.Group | Measure-Object oh -Sum).Sum
}
