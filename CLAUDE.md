# MarkerPull: utviklerreferanse

## Miljø (målt 9. desember 2026, skrivefritt)
- DaVinci Resolve Studio 21.2.0.6, macOS 26.6.2 arm64. Tidligere dokumentert utgangspunkt: Studio 20.2.3 Build 6.
- Lokal python.org Python 3.13.14 med wavinfo 4.0.0 (`/Library/Frameworks/Python.framework/Versions/3.13`). Ingen Python 3.10 installert.
- Innebygd `ResolvePython` 3.14.4 (Resolve 21.1+, uten pip) har ikke wavinfo.
- Utility-menyen bruker python.org Python 3.13.14 (bekreftet i MarkerPull-vinduet 30. desember 2026).
- Utility-mappe (bruker): `~/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility/MarkerPull.py`
  (Windows: `%APPDATA%\Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts\Utility`).

## Arkitektur
- Én installert Python-fil `src/MarkerPull.py` med importérbar kjerne og tynne adaptere:
  WAV-lesing (`read_wav_cues`, `CueCache`) → skrivefri skanning (`scan_context`) → skrivefri plan (`build_plan`) → utføring med fersk kontroll (`execute_plan`) → UIManager (`run_ui`).
- Import av modulen gjør ingen Resolve-kall. Utility-menyen kjører filen med `fusion`/`bmd`/`resolve` som globale navn; da åpnes dialogen. `python3 src/MarkerPull.py [--diagnose | --read-wav FIL]` er skrivefri CLI.
- `VERIFIED_PROFILES` er Fase 0-registeret. Versjoner uten oppføring = skriving sperret, forhåndsvisning merket «hypotese». 21.2.0.6 er målt, se `docs/fase0-21.2.0.6.md`.
- Installere: `scripts/build_setup.py` (`VARIANTS`) + `scripts/setup_template.lua` → `MarkerPull_Setup_Lua.lua` og `MarkerPull_Setup_Python.lua`. Rediger aldri de genererte filene. `scripts/known_payloads.json` lister kjente eldre payloads per versjon (oppdateres med `--refresh-known`).
- Installert filnavn er `MarkerPull Lua.lua` og `MarkerPull.py`. Versjonene kan ligge side om side, og en installer rører aldri den andres fil.
- Fase 0-verktøy: `tools/make_test_wav.py` (syntetisk WAV) og `tools/phase0_probe.py` (måling fra Utility-menyen).

## Lua-versjonen (`src/MarkerPull.lua`)
- Full port med samme oppførsel som `src/MarkerPull.py`. Endres regler, tekster eller vindu i den ene, endres begge; `tests/test_lua_parity.py` krever likhet (bortsett fra runtime-linjen og markørfarger, som bare finnes i Lua).
- Kjernen returneres med `MARKERPULL_TEST=1`. `fuscript -l lua` kjører den uten at Resolve er åpen.
- Resolve gir hvert Lua-script eget miljø: slå opp `fusion`, `bmd` og `Resolve` direkte, aldri via `_G`.
- API- og UI-kall bruker kolon, og `UIDispatcher` punktum. `AddChild` brukes fordi `AddChildren` ikke er sett i Lua.
- `bmd.readdir(sti)[1]` gir `Size` og `WriteTime` (hele sekunder). Fingeravtrykket tar også med innholdet i metadata-chunkene.
- Farger: `MARKER_COLORS`, `cand.color` (valgt) og `cand.existing_color` (lest fra Resolve). Farger er utenfor plansignaturen og endrer aldri eksisterende markører.
- Rader kobles til markører med usynlig `WhatsThis[0]`. `ItemClicked` gir `ev.column`. `Geometry` er relativ til gruppen; bruk `MapToGlobal` for skjermposisjon. `min-height` i stilark overstyrer `MinimumSize`.

## Resolve API-fakta brukt
- `MediaPoolItem`/`TimelineItem.AddMarker(frameId, color, name, note, duration, customData)` returnerer bool. Bare `True` teller som suksess.
- `GetMarkers()` → `{frame: {color, duration, note, name, customData}}`. Ugyldig svar blokkerer målet.
- `MediaPoolItem.GetUniqueId()` er målidentitet. `TimelineItem.GetUniqueId()` for forekomster. Samme mål på flere spor dedupliseres; ulike Media Pool-ID-er med samme sti får hvert sitt sett.
- `GetLeftOffset(True)` er venstre trim i tidslinjeframes med subframes. `GetSourceStartFrame()` (klipp-FPS) er bare krysskontroll og rundes ned av Resolve: 2,32 s ved 25 fps gir 57, ikke 58. Se `_source_start_matches`.
- Historikk for forekomstplassering: `3e6d6af` (lagt til), `5d8d335` (minus venstre offset), `d9f8b73` (absolutt), `7c5448b` (tilbake til klipprelativ), `b3cbd6f` (separate FPS-kilder). Målt i 21.2.0.6: frame regnes fra kildestart i timeline-FPS, uten fratrekk av venstre trim. Media Pool bruker klipp-FPS.
- `GetProperty("Speed")` gir `False` for lydklipp; bruk `GetSpeed()["Percentage"]`.

## UIManager-mønstre
```python
ui = fusion.UIManager
disp = bmd.UIDispatcher(ui)
dlg = disp.AddWindow({...}, [...])
itm = dlg.GetItems()
dlg.On.MyWindow.Close = lambda ev: disp.ExitLoop()
dlg.Show()
disp.RunLoop()
dlg.Hide()
```
- Tree-avkrysning: sett `CheckState[0]` til strengene `"Checked"`/`"Unchecked"`. Heltall (`eccd0ba`) virket ikke. `state["selected"]` er fasit, og avkrysningene tegnes på nytt fra den etter `ItemClicked`.
- Hvert UI-kall går til Resolve-prosessen og kan koste rundt 15 ms per rad. Gjenbruk rader (`render_preview`), hent egenskaper før du skriver, og bruk `AddChildren`.
- En `Label` med `Weight = 0` måles ikke på nytt når teksten endres, og lengre tekst kuttes. Gi etiketter med skiftende tekst `Weight = 1`.
- Ren visningslogikk (`preview_groups`, `status_summary`, `environment_badge`) holdes utenfor `run_ui`. Escape prosjekt- og filnavn i `Label` med `_tone_html`.
- Se vinduet uten prosjekt: `python3 tools/ui_preview.py [klar|blandet|sperret|wavinfo|tom|mange] [--check]`.
- Alle handlinger går gjennom `busy()`: sperre mot reentrans, knapper deaktivert, frigjøring i `finally`. Import tar preview ut av tilstanden før bruk. Forhåndsvisning er automatisk; import er alltid et eget klikk, og låses til Oppdater eller endret utvalg.

## Navnekonvensjoner
- Funksjoner: `snake_case`. UI element IDs: `PascalCase`. Konstanter: `UPPER_SNAKE_CASE`.

## Tester
- `python3 -m unittest discover -s tests -t .` (ingen eksterne avhengigheter; wavinfo-tester hoppes over uten wavinfo, Lua-tester uten LuaJIT/fuscript).
- Skill alltid mellom enhet, mock, kopiert installasjon og live Resolve i rapporter.

## Ting Claude aldri skal gjøre
- Kall ALDRI `Timeline.AddMarker`. Standardmål er `MediaPoolItem`; `TimelineItem` kun i eksplisitt, verifisert forekomstmodus. Forekomstmodus er av som standard (migreringsvalg godkjent 9. desember 2026); ikke endre standarden uten ny godkjenning.
- Slett, flytt eller overskriv ALDRI eksisterende markører, og ta aldri automatisk retry.
- Legg ALDRI til en Resolve-versjon i `VERIFIED_PROFILES` uten målt bevis fra duplikatprosjekt.
- Bruk ALDRI 25-fallback eller implisitt prosjekt-FPS når FPS mangler eller er motstridende.
- Installer ALDRI wavinfo eller andre pakker automatisk, og kjør ikke pip fra installereren.
- Test ALDRI på aktive produksjonsprosjekter eller med kundelyd. Installer ikke i produksjonsmiljø uten eksplisitt godkjenning.
