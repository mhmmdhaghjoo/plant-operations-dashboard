# Plant operations dashboard

[English](README.md) · **Deutsch** · [![tests](https://github.com/mhmmdhaghjoo/plant-operations-dashboard/actions/workflows/sql.yml/badge.svg)](https://github.com/mhmmdhaghjoo/plant-operations-dashboard/actions/workflows/sql.yml)

> Fallstudie: [mhmmdhaghjoo.github.io/de/plant-operations](https://mhmmdhaghjoo.github.io/de/plant-operations/) · Autor: [Mohammad Haghjoo](https://www.linkedin.com/in/mhmmdhaghjoo/) auf LinkedIn

Ein Management-Bericht für ein Stickstoffdünger-Werk: Produktion gegen Plan, Stillstände und Energieverbrauch. Erstellt mit SQL Server (T-SQL) und Power BI auf zwei Jahren synthetischer Daten.

Ich habe mehrere Jahre an Datenbanken und Reporting in der Petrochemie gearbeitet. Dieses Projekt baut diese Art von Reporting neu und öffentlich auf, mit erfundenen Daten. **Es werden keine Daten eines Arbeitgebers verwendet, und das Werk ist fiktiv.**

![Übersichtsseite](docs/img/overview.jpg)

| Stillstände | Energie |
|---|---|
| ![Stillstandsseite](docs/img/downtime.jpg) | ![Energieseite](docs/img/energy.jpg) |

## Für wen und welche Fragen
| Leser | Frage | Wo |
|---|---|---|
| Werksleiter | Liegen wir diesen Monat im Plan? Wenn nicht, in welcher Anlage und warum? | Übersichtsseite |
| Instandhaltungsleiter | Welche Ausfälle kosten die meisten Tonnen? | Stillstandsseite (Pareto nach verlorenen Tonnen) |
| Energie- und Technikleitung | Warum liegt der Gasverbrauch pro Tonne über der Norm? | Energieseite |

## Was die Daten zeigen
Diese Zahlen stammen aus dem synthetischen Datensatz:
- Ammoniak und Harnstoff schließen jedes Jahr **2–3 % unter Plan** ab. Die schlechtesten Monate sind Azar und Dey (Dezember bis Januar).
- Der größte ungeplante Verlust ist die **Kürzung des Erdgases im Winter**: etwa 22.000 t im Geschäftsjahr 1403. Das ist mehr als alle mechanischen Ausfälle zusammen (etwa 13.600 t). Es ist also ein Planungsproblem, kein Instandhaltungsproblem.
- **Störungen der MSR-Technik** sind die häufigsten Stillstände (21 im Geschäftsjahr 1403), aber sie sind kurz. **Mechanische** Ausfälle kosten mehr Tonnen.
- An Tagen mit Stillstand oder Wiederanfahren verbraucht die Ammoniakanlage **etwa 10 % mehr Gas pro Tonne** (991 statt 905 Nm³/t).

## Berichtsdesign
- Jede Seite beantwortet die Frage eines Managers und nutzt denselben Aufbau: eine Kopfzeile mit Filtern, eine Reihe KPI-Karten, zwei Hauptdiagramme, darunter die Details und ein kurzes Textfeld mit den Ergebnissen.
- Ein eigenes Theme (`PlantOps.json`) legt Farben und Kartenstil fest. Rot, Gelb und Türkis bedeuten auf jeder Seite dasselbe: unter Plan, knapp am Plan, im Plan.
- Die Farbregeln sind DAX-Measures (`[Attainment color]`, `[Gap color]`), die Schwellenwerte sind also nur an einer Stelle im Modell definiert.
- Visuals über Balkendiagramme hinaus: ein KPI-Visual mit dem Monatstrend gegen das Ziel, ein Pareto-Diagramm mit kumulierter Linie und ein Blasendiagramm, das häufige kurze Stillstände von seltenen teuren trennt.

[docs/walkthrough.md](docs/walkthrough.md) (Englisch) beschreibt die Haupttabelle, die Entscheidungen, die jede Seite unterstützt, und das schwierigste Problem im Projekt: persischer (Dschalali-) und gregorianischer Kalender in einem Modell.

## Wie es funktioniert
```
data/generate_data.ps1        synthetische Quelldateien (Seed 42)
        │
        ▼
data/raw/*.csv  ─BULK INSERT▶  Staging-Schema (Text, wie exportiert)
                                │  03_transform.sql: persische Ziffern → lateinische,
                                │  Anlagencodes vereinheitlicht, Duplikate entfernt,
                                │  Dschalali-Textdaten mit dem Kalender verknüpft,
                                │  Stillstände in Stunden pro Tag aufgeteilt
                                ▼
                           Core-Schema (Sternschema + Views)
                                │
                                ▼
                    Power BI: Modell, DAX-Measures, 3 Seiten
```

## Ausführen
Benötigt werden SQL Server 2022 (die kostenlose Developer-Edition reicht, mit `sqlcmd`) und Power BI Desktop. Die CSV-Dateien liegen bereits im Repository, der Generator muss also nur laufen, wenn die Daten geändert werden sollen.

```powershell
# optional: Daten neu erzeugen
powershell -ExecutionPolicy Bypass -File data\generate_data.ps1

# Datenbank aufbauen (im Hauptverzeichnis des Repositorys ausführen)
sqlcmd -S localhost -E -C -b -i sql/run_all.sql -v DataDir="$PWD\data"
```

Der letzte Schritt gibt die Datenqualitätsprüfungen aus. Vergleiche sie und die Ergebnisse der Views mit [docs/expected_results.md](docs/expected_results.md); `sql/verify_results.sql` gibt alle aus, `sql/test_expected.sql` vergleicht sie. SQL Server liest die CSV-Dateien selbst (`BULK INSERT`), sein Dienstkonto braucht also Leserechte für den Ordner `data`. GitHub Actions baut und vergleicht alles bei jedem Push in einem temporären SQL-Server-2022-Container.

Danach `powerbi/plant-operations-dashboard.pbip` in Power BI Desktop öffnen und auf **Aktualisieren** klicken. Der Bericht ist als Power-BI-Projekt gespeichert, das Modell und jedes Visual sind also lesbare Textdateien. Die Daten liegen nicht in Git; die erste Aktualisierung lädt sie aus SQL Server. [powerbi/BUILD_GUIDE.md](powerbi/BUILD_GUIDE.md) (Englisch) erklärt, wie derselbe Bericht von Grund auf erstellt wird.

## Aufbau des Repositorys
| Pfad | Inhalt |
|---|---|
| `data/` | Generator, Roh-CSVs, Kalender und Anlagenreferenz |
| `sql/` | Schema, Laden, Transformation, Berichts-Views, Qualitätsprüfungen |
| `powerbi/` | Power-BI-Projekt (Modell und drei Berichtsseiten), DAX-Measures, Bauanleitung |
| `docs/` | Walkthrough, Datenwörterbuch, erwartete Ergebnisse, Screenshots |

## Grenzen
- Die Daten sind generiert. Muster wie die Gaskürzungen im Winter und der höhere Energieverbrauch an Anfahrtagen sind im Generator angelegt. Der Bericht findet sie wieder; er entdeckt nichts Neues über echte Werke.
- Verlorene Tonnen sind eine Schätzung: Ausfallstunden × Auslegungskapazität × 93 %.
- Der Plan wird auf Ebene der Dschalali-Monate verglichen. Ein Filter auf einen Teil eines Monats zeigt trotzdem den Plan des ganzen Monats.

## Lizenz
Code und Berichtsdateien: [MIT](LICENSE). Die Daten werden von `data/generate_data.ps1` erzeugt und fallen unter dieselbe Lizenz.
