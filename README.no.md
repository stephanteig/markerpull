<div align="center">
<img src="assets/readme/hero.gif" alt="MarkerPull" width="100%">

**Fra WAV cue points til markører i DaVinci Resolve.**

[Last ned Lua](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Lua.lua) · [Last ned Python](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Python.lua) · [English README](README.md)

</div>

> [!IMPORTANT]
> Import er verifisert i DaVinci Resolve Studio 21.2.0.6 på macOS Apple Silicon (24 og 25 fps). Windows, Linux, Intel-Mac og Resolve Free er ikke verifisert.

<img src="assets/readme/demo.gif" alt="MarkerPull Lua demonstrerer forhåndsvisning og import" width="100%">
<img src="assets/readme/workflow.svg" alt="WAV med cue points til markører i Resolve" width="100%">

Utility-script for DaVinci Resolve Studio som leser WAV cue points (for eksempel fra Røde Caster Pro) og legger dem inn som markører på Media Pool-klippene i aktiv tidslinje.

## Last ned

- **Lua (anbefalt):** [MarkerPull_Setup_Lua.lua](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Lua.lua)
- **Python:** [MarkerPull_Setup_Python.lua](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Python.lua)

Alle utgaver ligger under [Releases](https://github.com/stephanteig/markerpull/releases/latest). Import av markører er foreløpig bare åpen i Resolve Studio 21.2.0.6.

MarkerPull finnes i to versjoner med samme funksjoner og hver sin installer. Lua-versjonen trenger ingen ekstra installasjon og kan i tillegg velge markørfarger. Se [Installasjon](#installasjon).

## Lua-versjonen (3.1.1, anbefalt)

`src/MarkerPull.lua` er hele MarkerPull skrevet i Lua: samme vindu, regler og markørtagger, men uten Python og wavinfo. Markører importert med Python-versjonen gjenkjennes, fordi kilde-ID-en er den samme. 3.1.1 har samme visningsrettelse som Python 2.1.2.

| Område | Status |
|---|---|
| Lesing, plan, import og vindu | Sammenlignet automatisk med Python-versjonen mot mock av Resolve og UIManager, med syntetiske WAV-filer |
| Oppstart, vindu og import i Resolve 21.2.0.6 | Bekreftet manuelt av bruker 31. desember 2026, og kjørt automatisk mot et testprosjekt med syntetisk lyd |
| Markørfarger | Alle 16 farger er skrevet og lest tilbake i Resolve 21.2.0.6 |
| Windows | Ikke testet. Filstier med æøå kan være et problem der |

**Farger (bare i Lua):** Raden «Farge på alle» over kolonnene setter samme farge på alle nye markører. Klikk på fargeruten ved siden av en markør for å gi bare den en egen farge. Valgene gjelder til vinduet lukkes. Markører som allerede finnes i Resolve viser sin egen farge og endres aldri.

Ellers er den eneste synlige forskjellen at **Detaljer** viser LuaJIT i stedet for Python og wavinfo. Skriving er åpen for de samme versjonene; målingen i fase 0 ble gjort fra Python og gjelder Resolves egne frames.

## Python-versjonen (2.1.2)

Python-versjonen har en testet kjerne med skrivefri forhåndsvisning, eksplisitt filvalg, bevaring av eksisterende markører og trygg installer. **Skriving er åpen for Resolve Studio 21.2.0.6 og sperret for versjoner der markørplasseringen ikke er målt** (se [Fase 0](#fase-0-måling-før-skriving-åpnes)). For umålte versjoner viser MarkerPull forhåndsvisning med beregnede frames merket «hypotese», men knappen Importer forblir deaktivert.

2.1.0 har nytt vindu. Lesing, beregning og skriving av markører er uendret fra 2.0.0. 2.1.1 retter at trimmede tidslinjeklipp ble blokkert når Resolve rundet kildeframen ned. 2.1.2 retter at tellere og statusmerket kunne bli kuttet når teksten ble lengre.

| Område | Status |
|---|---|
| WAV-lesing, FPS-regning, plan, preflight, skriveutfall | Enhetstester og mock av Resolve-API bestått lokalt |
| Nytt vindu (2.1.0) | Testet mot mock av UIManager og kjørt i Resolves UIManager med oppdiktede data. Import fra det installerte vinduet i Resolve 21.2.0.6 er bekreftet manuelt av bruker 30. desember 2026 |
| Installere (én per versjon) | Kjørt i Resolves LuaJIT (`fuscript`) mot disponible tempmapper, også hele dialogen i Resolves UIManager. Installasjon, oppgradering og avinstallasjon er i tillegg kjørt fra skript mot den ekte Utility-mappen 31. desember 2026 (3.1.0 og 2.1.1). Lua-installeren er dratt inn i konsollen for hånd i Resolve 21.2.0.6 samme dag (3.1.1). Python-installeren er ikke prøvd slik ennå |
| Markørplassering i Resolve | Målt for 21.2.0.6, se [fase 0-rapporten](docs/fase0-21.2.0.6.md) |
| Hvilken Python Utility-menyen bruker | Bekreftet på utviklingsmaskinen: python.org Python 3.13.14 med wavinfo 4.0.0 |

## Kompatibilitet

| Miljø | Status |
|---|---|
| macOS arm64, Resolve Studio 21.2.0.6 | Utility-runtime og plassering målt ved 24 og 25 fps |
| macOS Studio 20.2.3 Build 6 | Tidligere dokumentert utgangspunkt. Ikke testet med denne versjonen |
| Windows Studio, macOS Free, Windows Free, Linux | Ikke verifisert |

Resolve 21.1 og nyere har en innebygd Python 3.14 (`ResolvePython`) uten pip. På maskinen denne versjonen ble utviklet på bruker Utility-menyen python.org Python 3.13.14 med wavinfo 4.0.0. Andre maskiner kan bruke en annen Python; **Detaljer** i MarkerPull-vinduet viser hvilken.

## Installasjon

Velg versjon:

| | Lua | Python |
|---|---|---|
| Installer | [MarkerPull_Setup_Lua.lua](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Lua.lua) | [MarkerPull_Setup_Python.lua](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Python.lua) |
| Navn i menyen | MarkerPull Lua | MarkerPull |
| Krever i tillegg | Ingenting | Python og `wavinfo` 4.x |
| Markørfarger | Ja | Nei, alltid blå |

Velg Lua hvis du ikke har en grunn til å bruke Python. Begge kan være installert samtidig: hver installer rører bare sin egen fil, og versjonene kjenner igjen hverandres markører.

1. Last ned installeren for versjonen du vil ha.
2. Åpne et prosjekt i DaVinci Resolve og åpne konsollen (Workspace → Console).
3. Dra filen inn i konsollvinduet og trykk OK.
4. Åpne MarkerPull fra Workspace → Scripts. Start Resolve på nytt hvis den mangler i menyen.

Filen ligger i mappen `Utility`, men Resolve 21.2.0.6 viser scriptet rett under **Scripts**, uten en egen Utility-meny.

Begge installerne:

- slår opp `Scripts:Utility` via Fusion og installerer bare hvis stien er brukerens dokumenterte Utility-mappe:
  - macOS: `~/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility`
  - Windows: `%APPDATA%\Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts\Utility`
- skriver til en midlertidig fil, kontrollerer innholdet og bytter deretter inn filen
- lar den andre versjonen være i fred, og sier fra hvis den også er installert
- setter filrettigheter 644 på installert fil og backup uavhengig av umask (via LuaJIT FFI, ingen shell), og varsler i dialogen hvis det ikke lykkes
- tar byteidentisk backup av en kjent eldre MarkerPull-versjon i `…/DaVinci Resolve/MarkerPull Backups/` (utenfor Scripts-menyen) før oppgradering
- nekter å overskrive en `MarkerPull.py` eller `MarkerPull Lua.lua` som ikke er en kjent, uendret MarkerPull-versjon
- avinstallerer bare etter bekreftelse og bare en kjent, uendret fil. Backups beholdes
- installerer **ingen** pakker og kjører ingen shell-kommandoer

Dialogen skiller mellom tre ting: filen er kopiert, scriptet er synlig i menyen (kontroller Workspace → Scripts, start Resolve på nytt ved behov) og runtime er bekreftet (først når MarkerPull åpnes fra menyen).

### wavinfo (bare Python-versjonen)

Python-versjonen trenger `wavinfo` 4.x i den Python-en Utility-menyen faktisk bruker. Åpne MarkerPull fra menyen: **Detaljer** viser Python-versjon, prefix og om wavinfo kan importeres. Mangler den, viser MarkerPull en kommando **bare** når den kjørende Python-en er gjenkjent og brukerens site-packages ligger på importstien, for eksempel for python.org 3.13 på macOS:

```sh
"/Library/Frameworks/Python.framework/Versions/3.13/bin/python3.13" -m pip install --user "wavinfo>=4,<5"
```

På Windows (python.org, PowerShell) brukes tilsvarende `& '<sti til python.exe>' -m pip install --user 'wavinfo>=4,<5'` med stien MarkerPull viser. For innebygd `ResolvePython` uten pip gis ingen kommando før en støttet metode er bekreftet. Åpne MarkerPull fra menyen igjen etterpå; import fra et terminalvindu bekrefter ikke Utility-miljøet.

## Bruk

1. Åpne prosjektet og tidslinjen med WAV-klippene.
2. Start Workspace → Scripts → MarkerPull Lua (Python-versjonen heter MarkerPull).
3. Venstre side viser WAV-filene med antall cues. Kryss av filene du vil bruke. «Velg alle» og «Fjern alle» gjelder hele listen. Hold pekeren over et filnavn for full sti.
4. Høyre side viser forhåndsvisningen med markør, tid, frame og status per mål. Den oppdateres automatisk når utvalget endres, og skriver ingenting. Hold pekeren over et mål for FPS-kilde og antall eksisterende markører.
5. Trykk **Importer**. Knappen viser hvor mange markører som opprettes. MarkerPull henter prosjekt, tidslinje, mål, FPS og filer på nytt og avbryter uten å skrive hvis noe er endret siden forhåndsvisningen. Utfallet vises per markør i samme tabell, og per mål under **Detaljer**.
6. Trykk **Oppdater** etter endringer på tidslinjen og før en ny import. En forhåndsvisning kan bare brukes én gang.

Statusmerket øverst til høyre viser om MarkerPull er klar. **Detaljer** viser Resolve-versjon, FPS, Python og wavinfo, og åpnes automatisk når wavinfo mangler eller versjonen ikke er målt.

### Regler for markører

- Standardmål er Media Pool-klippet (`MediaPoolItem.AddMarker`). `Timeline.AddMarker` brukes aldri.
- Eksisterende markører slettes, flyttes eller overskrives aldri. En frame med en annen markør rapporteres som opptatt.
- Hver markør får `customData` med kildeidentitet, cue-ID, sample offset og sample rate. Samme cue på samme frame rapporteres som allerede importert; samme cue på en annen frame rapporteres og importeres ikke på nytt. Merking brukes bare når customData-round-trip er målt for versjonen; ellers gjelder bare opptatt/ledig.
- Flere cues på samme ledige frame: laveste sample offset vinner, deretter laveste cue-ID. Tapere vises.
- Frame beregnes eksakt som `sample offset / sample rate × FPS`, nærmeste frame med halvveis til partall. 23.976 og 29.97 tolkes som 24000/1001 og 30000/1001. Manglende, ukjent eller motstridende FPS blokkerer; det finnes ingen 25-fallback.
- Bare `True` fra `AddMarker` teller som opprettet. `False`, `None`, unntak og andre svar gir avvist eller usikkert utfall, uten nytt forsøk.

### Forekomstmodus (tidslinjeklipp)

Avkrysningen «Også klipp som allerede ligger på tidslinjen» planlegger i tillegg markører på hver tidslinjeforekomst (`TimelineItem.AddMarker`) for cues innenfor klippets synlige del. Frame regnes fra kildestart i timeline-FPS. Bruk den når klippene allerede ligger på tidslinjen: Media Pool-markører vises bare på klipp som legges inn etterpå. Modusen er av som standard. Annen hastighet enn 100 %, subframe-trim og uenighet mellom `GetLeftOffset` og `GetSourceStartFrame` blokkerer forekomsten. Resolve runder kildeframen ned, så inntil én frame lavere verdi godtas.

## Migrering fra tidligere versjon

Forrige versjon (`b3cbd6f`/`22c572f`) skrev automatisk både til Media Pool-klippet og til alle tidslinjeforekomster, uten preflight. I denne versjonen er Media Pool standard og forekomster et eget valg. Hvis Media Pool-markører alene ikke vises på eksisterende tidslinjeklipp i din Resolve-versjon, mister du den umiddelbare visningen på tidslinjen til forekomstmodus er verifisert og slått på. Migreringsvalget er godkjent 9. desember 2026: forekomstmodus er av som standard i første slipp. Eksisterende markører fra tidligere importer blir liggende urørt; de mangler MarkerPull-customData og rapporteres derfor som opptatt.

## Rollback

1. Finn den nyeste filen for versjonen din i `…/DaVinci Resolve/MarkerPull Backups/`. Kopier den tilbake til Utility-mappen som `MarkerPull.py` (Python) eller `MarkerPull Lua.lua` (Lua).
2. Start Resolve på nytt eller oppdater Scripts-menyen og åpne MarkerPull for å bekrefte versjonen i vindustittelen.

En script-rollback endrer ingen markører i Resolve. Markører lagt inn i testprosjekter fjernes ved å forkaste duplikatprosjektet.

## Fase 0: måling før skriving åpnes

Gjøres manuelt i et **duplikatprosjekt** med navn som starter med `MarkerPull_TEST_`. Bruk aldri aktive produksjonsprosjekter eller kundelyd.

1. `python3 tools/make_test_wav.py ~/MarkerPull-test.wav` lager en syntetisk 48 kHz WAV med klikk nøyaktig på hver cue og skriver forventede frames for 24, 25, 23.976 og 29.97.
2. Lag testprosjektet, importer WAV-en og lag tidslinjer som dekker: utrimmet klipp, venstretrimmet klipp, samme klipp på to spor, ikke-null tidslinjestart (for eksempel 01:00:00:00) og ulik prosjekt- og tidslinje-FPS.
3. Kopier `tools/phase0_probe.py` manuelt til Utility-mappen i testoppsettet og kjør den fra Workspace → Scripts. Den logger Python-runtime (Utility-menyens faktiske interpreter), wavinfo, ID-er, FPS-kilder, start, trim og speed. I et `MarkerPull_TEST_`-prosjekt kan den etter bekreftelse skrive testmarkører etter hver hypotese (Media Pool med prosjekt- og klipp-FPS, forekomst klipprelativ og absolutt) og lese dem tilbake.
4. Kontroller visuelt hvilken farge som treffer klikkene i bølgeformen, både i Media Pool/kildeviser og på tidslinjen, og om Media Pool-markører vises på eksisterende tidslinjeklipp.
5. Legg målt profil inn i `VERIFIED_PROFILES` i `src/MarkerPull.py` med henvisning til rapporten, kjør testene og `python3 scripts/build_setup.py`.

## Utvikling

```sh
python3 -m unittest discover -s tests -t .
python3 scripts/build_setup.py
python3 tools/ui_preview.py blandet              # åpne vinduet med oppdiktede data (Resolve må kjøre)
python3 src/MarkerPull.py --read-wav FIL.wav     # skrivefri lesing av cues
python3 src/MarkerPull.py --diagnose             # skrivefri diagnostikk mot kjørende Resolve
```

`scripts/build_setup.py` og `scripts/setup_template.lua` er kilden til begge installerne; de genererte filene redigeres aldri manuelt. Bygg på nytt etter endringer i `src/MarkerPull.lua` eller `src/MarkerPull.py`. Bygget er deterministisk. `python3 scripts/build_setup.py --refresh-known` oppdaterer listen over kjente tidligere payloads fra git-historikken. Lua-testene bruker `luajit` eller Resolves `fuscript` hvis det finnes, og skriver kun i tempmapper.

## Lisens

MIT. Se [LICENSE](LICENSE).
