# Fase 0-rapport: DaVinci Resolve Studio 21.2.0.6

Målt 30. desember 2026 på macOS arm64 i det isolerte prosjektet `MarkerPull_TEST_fase0`, med syntetisk lyd fra `tools/make_test_wav.py`. Ingen kundelyd og ingen skriving i produksjonsprosjekter.

| Spørsmål | Resultat |
|---|---|
| Media Pool, FPS-kilde | Klippets FPS. Et klipp med FPS 24 (60 s) i et prosjekt endret til 25 godtar frame 1437, men avviser 1440 og 1498 |
| Media Pool, plassering | Markørene treffer klikkene. Første frame er 0, siste gyldige er siste frame i klippet |
| Vises på tidslinjen | Bare på klipp som legges på tidslinjen etter importen. Eksisterende tidslinjeklipp får ingen markører |
| Forekomst (`TimelineItem.AddMarker`) | Frame regnes fra kildestart i timeline-FPS, uten fratrekk av `GetLeftOffset()`. Den tidligere formelen var feil for trimmede klipp |
| `customData` | Leses uendret tilbake på Media Pool-klipp og forekomster. Ny import gir ingen duplikater |
| Opptatt frame | `AddMarker` returnerer `False`, og eksisterende markør beholdes |
| Hastighet | `GetProperty("Speed")` returnerer `False` for lydklipp. `GetSpeed()["Percentage"]` gir riktig verdi (100 og 50 målt) |
| Kildeframes | `GetSourceStartFrame()` bruker klipp-FPS, `GetLeftOffset()` bruker timeline-FPS |
| Avrunding av kildeframe | Lest 30. desember 2026 fra et ekte 25 fps-prosjekt, uten skriving: `GetLeftOffset(True)` 58.0 og `GetSourceStartTime()` 2.32 s, men `GetSourceStartFrame()` 57. Verdien rundes ned etter flyttallsregning (2.32 × 25 = 57.999…) |

## Ende til ende med MarkerPull-kjernen

25 fps prosjekt, tidslinje og klipp, start 01:00:00:00: utrimmet klipp på spor 1 og to trimmede klipp på spor 2. 7 Media Pool-markører og 11 forekomstmarkører ble opprettet og kontrollert visuelt mot klikkene. Gjentatt import opprettet 0. Et klipp med 50 % hastighet ble hoppet over.

## Import fra dialogen

Bekreftet manuelt av bruker 30. desember 2026: import via MarkerPull-vinduet med en testlydfil i et 25 fps-prosjekt fungerte som forventet.

Bekreftet manuelt av bruker 30. desember 2026 med 2.1.1: markører på tidslinjeklipp med 58 frames venstre trim (der Resolve oppgir kildeframe 57) traff riktig sted i et 25 fps-prosjekt.

## Ikke målt

- 23.976 og 29.97 fps (Resolve avviste tidslinjeinnstillingen i testprosjektet)
- Klipp med variabel hastighet (retime-kurver)
- Windows og andre Resolve-versjoner
