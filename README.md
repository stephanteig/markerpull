<div align="center">

<img src="assets/readme/hero.gif" alt="MarkerPull: from recording notes to edit-ready markers in DaVinci Resolve" width="100%">

**Turn WAV cue points into clip markers, without recreating them by hand.**

A free, open-source utility for editors working with cue-marked audio recordings, such as podcasts recorded on a RØDECaster Pro.

<a href="https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Lua.lua"><img src="assets/readme/download-lua.svg" alt="Download Lua 3.1.1, recommended, no extra dependencies" width="320"></a>
<a href="https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Python.lua"><img src="assets/readme/download-python.svg" alt="Download Python 2.1.2, requires Python and wavinfo" width="320"></a>

<a href="#compatibility"><img src="assets/readme/badge-resolve.svg" alt="Verified: Resolve Studio 21.2.0.6"></a>
<a href="#verification"><img src="assets/readme/badge-tests.svg" alt="106 automated tests passed"></a>
<a href="LICENSE"><img src="assets/readme/badge-license.svg" alt="MIT license"></a>

[Quick start](#quick-start) · [Watch the demo](#see-it-in-action) · [Installation](#installation) · [Compatibility](#compatibility) · [Troubleshooting](#troubleshooting)

[Releases](https://github.com/stephanteig/markerpull/releases) · [Report an issue](https://github.com/stephanteig/markerpull/issues) · [Norsk dokumentasjon](README.no.md)

</div>

> [!IMPORTANT]
> **Verified on DaVinci Resolve Studio 21.2.0.6, macOS (Apple Silicon).** Marker writing is enabled for this measured Resolve version only. Other versions can display a read-only preview. Windows, Linux, Intel Macs and Resolve Free are not verified. Both editions currently use a Norwegian interface.

<img src="assets/readme/divider.svg" alt="" width="100%">

## See it in action

<p align="center"><img src="assets/readme/demo.gif" alt="Actual MarkerPull Lua window: selects cue-marked WAV files, previews markers, imports and displays results" width="100%"></p>

*Real MarkerPull Lua 3.1.1 in Resolve Studio, using a synthetic podcast test project. The interface is Norwegian.*

[View the full-resolution main window](assets/readme/main-window.png).

## What is MarkerPull?

When recording a podcast or interview, you can mark important moments directly on an audio recorder. Those cue points may remain inside the WAV file even after you bring it into your editing project. MarkerPull reads them and creates named clip markers where they belong, so you can find highlights, retakes and edit points without entering them again.

<img src="assets/readme/workflow.svg" alt="Record a WAV containing cue points, read the cues, select and preview in MarkerPull, then import named markers into Resolve" width="100%">

You do not need a RØDECaster Pro specifically: the utility reads WAV cue metadata without checking the recording device. Other recorder models have not been individually verified.

## Features

| | Feature | What it does |
|---|---|---|
| <img src="assets/readme/wav.svg" width="42" alt=""> | WAV cue points | Automatically finds WAV files on audio tracks in the active timeline and reads embedded cue names. |
| <img src="assets/readme/preview.svg" width="42" alt=""> | Read-only preview | Select files and inspect marker names, time, frame and status before writing. |
| <img src="assets/readme/timeline.svg" width="42" alt=""> | Source and timeline clips | Writes to Media Pool clips by default; optionally also to existing timeline clip instances, including supported trims. |
| <img src="assets/readme/color.svg" width="42" alt=""> | 16 marker colors | Set one color for all new markers or override a single target row (Lua only). |
| <img src="assets/readme/shield.svg" width="42" alt=""> | Protect existing edits | Never deletes, moves, recolors or overwrites an existing marker. Re-imports recognize previously imported cues. |
| <img src="assets/readme/check.svg" width="42" alt=""> | Verified import | Checks the project and preview before writing, reports results per marker and exposes runtime diagnostics. |
| <img src="assets/readme/download.svg" width="42" alt=""> | Simple installer | Drag a setup script into Resolve's Console. Lua needs no extra dependencies; managed upgrades and uninstall protect known files. |

<img src="assets/readme/divider.svg" alt="" width="100%">

## Quick start

1. [Download the Lua installer](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Lua.lua), open Resolve, choose **Workspace → Console**, and drag the downloaded file into the Console. Click **OK**.
2. Place the WAV recordings on audio tracks in the active timeline.
3. Open **Workspace → Scripts → MarkerPull Lua**.
4. Choose which files to include. Review the preview.
5. If the clips are already on the timeline, enable **Også klipp som allerede ligger på tidslinjen** (also mark existing timeline clips).
6. Optionally choose a marker color with **Farge på alle** (color all) or the swatch on a single row.
7. Click **Importer N markører** (import N markers) and review the results.

Use **Oppdater** (refresh) after changing your timeline and before importing again.

<p align="center"><img src="assets/readme/import-result.png" alt="MarkerPull reporting 22 created markers across source and timeline clips" width="100%"></p>

## Which version should I use?

| | Lua 3.1.1 (recommended) | Python 2.1.2 |
|---|---|---|
| Installer | [Download Lua](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Lua.lua) | [Download Python](https://github.com/stephanteig/markerpull/releases/latest/download/MarkerPull_Setup_Python.lua) |
| Menu name | MarkerPull Lua | MarkerPull |
| Extra dependencies | None | Python and `wavinfo` 4.x |
| Marker colors | 16, all or per marker | Blue |
| WAV reader | Built-in Lua parser | `wavinfo` |
| Core marker rules and workflow | Same | Same |
| Verified manual import | Yes | Yes |

Both can be installed together. Their installers manage separate files, and their markers share the same cue identity format. Cross-edition detection is covered by automated tests. Lua runs in Resolve's LuaJIT runtime. Python's actual interpreter is shown in **Detaljer**.

## Installation

### macOS (verified environment)

1. Download the installer for the edition you want from [Releases](https://github.com/stephanteig/markerpull/releases/latest). Both installer files end in `.lua`, including the Python edition.
2. Open a project in DaVinci Resolve, then choose **Workspace → Console**.
3. Drag the installer into the Console. Confirm the installer dialog with **OK**.
4. Open **Workspace → Scripts → MarkerPull Lua** (or **MarkerPull** for Python). Restart Resolve if it is missing.

The files are installed in the Utility directory, but Resolve Studio 21.2.0.6 displays the scripts directly under **Scripts**, not a separate Utility submenu. The Lua drag-and-drop installation has been verified manually. The Python installer has been tested from scripts, but not manually dragged into the Console.

<p align="center"><img src="assets/readme/installer.png" width="620" alt="Lua installer confirms MarkerPull 3.1.1 has been copied; the home folder is shortened to ~"></p>

### Python only: install wavinfo

Open **MarkerPull → Detaljer** to identify the Python interpreter that the Utility menu actually uses and whether it can import `wavinfo`. The installer does not install dependencies. If the runtime is recognized and user site-packages are on its import path, MarkerPull displays an appropriate command.

Example for the verified python.org Python 3.13 environment:

```sh
"/Library/Frameworks/Python.framework/Versions/3.13/bin/python3.13" -m pip install --user "wavinfo>=4,<5"
```

Use the exact interpreter path shown by MarkerPull, not just your Terminal's default Python. Resolve 21.1+ may include `ResolvePython` 3.14 without pip; no verified installation method for wavinfo in that interpreter is provided.

### Update, uninstall and rollback

- **Update:** download the latest installer for your edition and drag it into the Console again. Known, unmodified older scripts are backed up before replacement.
- **Uninstall:** open the appropriate installer, click **Avinstaller…**, then **Bekreft avinstallasjon**. The installer initially installs/updates its own script before offering removal. Markers and backups remain; the other edition is untouched.
- **Rollback:** copy a known previous file from `MarkerPull Backups` into the Utility directory as `MarkerPull Lua.lua` or `MarkerPull.py`. Restart Resolve and check the version in the window. This does not roll back existing markers.

The backup directory is outside the Scripts menu. On macOS its location is `~/Library/Application Support/Blackmagic Design/DaVinci Resolve/MarkerPull Backups/`. There is no automatic update or update notification. Manual upgrades have not been separately verified.

<details>
<summary>Installer directories and safety</summary>

The installer resolves Fusion's `Scripts:Utility` location and checks it against the user's expected directory. Windows and Linux paths are implemented but not verified on those systems.

| OS | Utility directory |
|---|---|
| macOS | `~/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility` |
| Windows | `%APPDATA%\Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts\Utility` |
| Linux | `~/.local/share/DaVinciResolve/Fusion/Scripts/Utility` |

It writes a temporary file, verifies its bytes and swaps it into place. It preserves byte-identical backups of known older builds, refuses unknown or modified scripts, and only removes a known unchanged file after confirmation. File mode 644 is set where supported via LuaJIT FFI; failures are reported. No packages, downloads or shell commands run during installation. The dialog distinguishes copied files, menu visibility and runtime verification.

</details>

<img src="assets/readme/divider.svg" alt="" width="100%">

## Editing workflow

### Media Pool and timeline clips

The default destination is the **Media Pool source clip**. Media Pool markers become visible on clips added to the timeline afterwards.

<p align="center"><img src="assets/readme/media-pool-markers.png" alt="Media Pool source viewer showing blue markers on the WAV recording" width="100%"></p>

If your recording is already cut into the timeline, enable **Også klipp som allerede ligger på tidslinjen**. This adds markers to each eligible visible timeline occurrence **in addition to** the source. It never adds timeline-ruler markers.

| | Media Pool | Existing timeline clips |
|---|---|---|
| Default | On | Off |
| Scope | Entire WAV source | Visible part of each occurrence |
| Timing basis | Source clip FPS | Timeline FPS |
| API | `MediaPoolItem.AddMarker` | `TimelineItem.AddMarker` |

<p align="center"><img src="assets/readme/timeline-mode.gif" alt="Timeline occurrence mode enabled: 11 source cues are planned as 22 markers" width="100%"></p>
<p align="center"><img src="assets/readme/timeline-markers.png" alt="Markers visible on the two audio clips in the test timeline" width="100%"></p>

Trimmed clips are eligible when source start, trim and speed can be verified. Non-100% speed, subframe trim, and inconsistent offsets block the occurrence. Resolve can round source frames down; up to one frame of that known rounding difference is allowed.

### Choose marker colors (Lua)

<p align="center"><img src="assets/readme/colors.gif" alt="MarkerPull selects a shared purple color and changes the color of one cue" width="100%"></p>

Choose from all 16 Resolve marker colors. **Farge på alle** applies to new markers; click the swatch beside a row to override it. Existing markers keep their original colors. Per-row overrides apply to that particular target; they are not copied automatically between source and timeline occurrences of the same cue. Color choices reset when the window closes. Python always uses Blue.

### Import without duplicates

Before importing, MarkerPull rechecks the project, timeline, targets, FPS and file state against the preview. If they have changed, it blocks the import and asks you to refresh. The preview can only be used once.

<p align="center"><img src="assets/readme/duplicate-protection.png" alt="Second import finds cues already imported, so no additional markers are created" width="100%"></p>

| Preview or result | Meaning |
|---|---|
| Klar / Opprettet | Ready / successfully created |
| Allerede importert | Same cue at the expected frame |
| Importert på annen frame | Same cue already exists at a different frame |
| Opptatt | Existing unrelated or untagged marker occupies the frame |
| Kollisjon | Another cue takes the same frame |
| Utenfor klippet | Cue falls outside the visible clip |

No automatic retry is attempted for ambiguous or unsuccessful Resolve API responses. Only a returned `True` counts as created. An import has no built-in undo; remove unwanted markers in Resolve if necessary. Existing markers are never modified by MarkerPull.

## Compatibility

**Verified machine:** Apple M4 Max, macOS 26.6.2, DaVinci Resolve Studio 21.2.0.6.

| Environment | Status |
|---|---|
| Apple Silicon Mac + Studio 21.2.0.6 | Verified on the machine above; import enabled |
| Other Studio versions | Read-only preview; calculated frames are hypotheses until measured |
| Resolve Free | Not verified |
| Intel Mac | Not verified |
| Windows | Implemented, not verified; Lua may have Unicode path issues |
| Linux | Installer path implemented, not verified |

The write gate checks the Resolve version, not the OS: the button may be available on an untested OS if the version matches. That does **not** mean the OS has been verified. No minimum hardware specification has been measured.

| Frame rate | Verification |
|---|---|
| 24, 25 fps | Measured against synthetic clicks in real Resolve |
| 23.976, 29.97 fps | Math tested automatically, not measured in Resolve |
| Other accepted rates | 16, 18, 30, 47.952, 48, 50, 59.94, 60, 72, 90, 96, 100, 119.88, 120; implemented, not measured |

Read the [frame-placement measurement report](docs/fase0-21.2.0.6.md) for the live verification.

## Requirements and limitations

- An active timeline containing WAV files on audio tracks with embedded cue points.
- Verified Resolve Studio version as above.
- Lua: Resolve's built-in LuaJIT and UIManager; no additional packages.
- Python: the Utility menu's actual Python interpreter and `wavinfo` 4.x (verified Python 3.13.14 / wavinfo 4.0.0).
- All cue markers are one frame long. WAV region durations and notes are not imported.
- WAV files must have the `.wav` extension. Missing files and inconsistent or missing FPS are blocked.
- Clip/project FPS must agree for source and occurrence import. Unsupported speed or subframe trims are skipped.
- Two cues cannot occupy the same frame; the lower sample offset wins, followed by lower cue ID.
- No settings file; file selections and colors reset on closing.
- UI labels are currently Norwegian.

<img src="assets/readme/divider.svg" alt="" width="100%">

## Troubleshooting

| Issue | What to do |
|---|---|
| MarkerPull missing from menu | Restart Resolve and check **Workspace → Scripts**. |
| «Skriving sperret» | Your Resolve version is not measured. Use the verified Studio 21.2.0.6 environment. |
| No active timeline or no WAV files | Open the timeline, place WAV files on audio tracks, then **Oppdater**. |
| No cue points | Ensure your recorder or WAV exporter preserved cue metadata. |
| WAV file not found | Reconnect or relink the source disk. |
| FPS mismatch | Resolve clip/project FPS must match; MarkerPull never guesses. |
| Clip speed cannot be verified as 100% | Use a normal-speed clip. |
| Existing marker or cue elsewhere | Inspect the existing marker in Resolve instead of re-importing it. |
| Project, timeline, targets or files changed | Click **Oppdater** to rebuild the preview. |
| Import succeeded but timeline has no markers | The clips were there before the import. Click **Oppdater**, enable **Også klipp som allerede ligger på tidslinjen** and import again. |
| wavinfo missing | Python only: follow the runtime-specific command in **Detaljer**, then reopen from the menu. |

The **Detaljer** panel shows Resolve version, FPS sources, target results and LuaJIT or Python runtime information. Hover file names for paths and preview targets for FPS and existing marker counts. It opens automatically for certain missing dependencies or unverified versions.

[View the actual Details panel](assets/readme/details.png).

### FAQ

**Does MarkerPull change my audio?** No. WAV files are read-only.

**Can I use both versions?** Yes. They install separate scripts and use the same cue identity format.

**Does it import Resolve timeline markers?** No. It creates source clip markers and optionally timeline clip markers, not timeline-ruler markers.

**Does it need an internet connection or an account?** No for importing. Downloads and Python dependency installation are separate. No telemetry or network calls are present in the utility.

**Can I change existing marker colors?** Do that in Resolve. MarkerPull never recolors existing markers.

**Can I use it with a recorder other than RØDECaster?** It reads standard WAV cues rather than detecting a particular device. Individual recorder models have not been verified.

## Technical documentation

<details>
<summary><strong>WAV metadata and frame accuracy</strong></summary>

MarkerPull reads WAV `cue` positions and `labl` labels. Unnamed cues receive names like Marker 1. UTF-8 and Latin-1 labels, including Norwegian characters and emoji, have automated coverage. RIFF and RF64, including files beyond 2 GB, have automated tests. BW64 is implemented in Lua but has no separate test.

Frames are calculated exactly as `sample offset / sample rate × FPS`, rounded to the nearest whole frame with ties to even. Fractional frame rates 23.976 and 29.97 are interpreted as 24000/1001 and 30000/1001. Unknown, missing and conflicting FPS values block writing; no 25 fps fallback is used. Collision ordering uses sample offset then cue ID. The quantization error can be up to half a frame.

Markers have a cue name, the note `MarkerPull cue N`, and `customData` containing source identity, cue ID, sample offset and sample rate. It contains no filename or full path. Tagging is used only when customData round-trip has been measured. In the absence of verified tagging, only free/occupied frame rules apply. Source identity uses audio format, length and cue positions. Same cue at a different frame is reported, not recreated.

Project and timeline identities are checked before each individual marker. A stale preview blocks the initial import, and only a clear success response counts as created.

</details>

<details>
<summary><strong>Privacy and local storage</strong></summary>

The utility runs locally and contains no network calls, telemetry or accounts. Lua reads WAV metadata and skips audio payloads; Python reads through wavinfo. WAV files are never changed. The generated marker name, note and hidden identifier reside in the Resolve project and follow it if shared. Preview, file selection and color choice are not persisted. A temporary Resolve flag indicating an open window is removed on close. The installer stores scripts and backups only, not customer media. Resolve's local console may show Python file paths, but these are not sent anywhere.

</details>

<details>
<summary><strong>Migration from older versions</strong></summary>

The old implementation (`b3cbd6f` / `22c572f`) wrote both source and timeline occurrence markers automatically without preflight. Media Pool is now the default, with occurrence mode opt-in. Markers imported by versions before cue identity tagging remain untouched and may be reported as occupied. Migration or script rollback does not remove existing project markers.

</details>

## Verification

106 of 106 automated tests passed on 31 December 2026 at commit `44296e0`, as recorded in the development handoff. They exercise mocked Resolve APIs as well as WAV parsing, not every platform or Resolve version.

| Automated test area | Tests |
|---|---:|
| Preview, planning and import | 46 |
| UI | 18 |
| WAV parsing | 13 |
| FPS and timing | 11 |
| Installers | 9 |
| Lua/Python parity | 9 |
| **Total** | **106** |

Live tests in Resolve Studio 21.2.0.6 on Apple Silicon include frame-placement measurement at 24/25 fps, manual import in both editions, trimmed clips, all 16 Lua colors written and read back, an 11-cue test with 22 correct source/occurrence markers and a repeat import creating zero new markers. Installer operations and protection against modified files were tested from scripts; manual Lua installer drag-and-drop was also tested. Manual Python setup drag-and-drop and manual upgrades remain unverified.

Release [v3.1.1](https://github.com/stephanteig/markerpull/releases/tag/v3.1.1) contains Lua 3.1.1 and Python 2.1.2. The release assets at `44296e0` correct the old installer menu text; its tag points to `2e0d4ee` with the same utility code. The 3.1.1 / 2.1.2 patch fixes truncated counters and status labels. Python 2.1.1 fixed the known Resolve source-frame rounding discrepancy; Python 2.1.0 introduced the new UI.

## Development

```text
markerpull/
├── MarkerPull_Setup_Lua.lua
├── MarkerPull_Setup_Python.lua
├── src/                 # Lua and Python implementations
├── scripts/             # Installer generation
├── tests/               # Regression tests
├── tools/               # Synthetic test WAVs, probes, UI preview
├── docs/                # Resolve measurement report
└── assets/              # Branding and README graphics
```

```sh
python3 -m unittest discover -s tests -t .
python3 scripts/build_setup.py
python3 tools/ui_preview.py blandet
python3 src/MarkerPull.py --read-wav FILE.wav
python3 src/MarkerPull.py --diagnose
python3 tools/make_test_wav.py ~/MarkerPull-test.wav --demo vert
```

The preview requires running Resolve; the WAV command requires wavinfo. Lua has equivalent read-only diagnostics through Resolve's `fuscript`. Use the supplied scripts and synthetic media in an isolated project. The installer files are generated; edit sources and `scripts/setup_template.lua` instead. Run `python3 scripts/build_setup.py --refresh-known` to refresh known earlier payloads from Git history. Lua tests use LuaJIT or Resolve fuscript when available and write only to temporary folders.

<details>
<summary><strong>Measuring a new Resolve version (Phase 0)</strong></summary>

Use a test duplicate named `MarkerPull_TEST_…`, never a production project or customer audio. Generate synthetic cue audio using `python3 tools/make_test_wav.py ~/MarkerPull-test.wav`. Cover untrimmed and left-trimmed clips, repeated instances, non-zero timeline start and mismatched project/timeline FPS. Copy `tools/phase0_probe.py` manually into Utility in the test environment. Run from the Scripts menu to record interpreter, wavinfo, FPS sources, IDs, trim, starts and speed. In the isolated test project, the probe can write and read back test markers after confirmation. Compare marker positions with waveform clicks before updating the measured profile in `VERIFIED_PROFILES` in `src/MarkerPull.py`; run tests and regenerate installers. See the [measurement report](docs/fase0-21.2.0.6.md).

</details>

<img src="assets/readme/divider.svg" alt="" width="100%">

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/logo/svg/symbol-mork-bakgrunn.svg">
  <img src="assets/logo/svg/symbol-lys-bakgrunn.svg" alt="MarkerPull symbol" width="48">
</picture>

**MarkerPull** · Built for audio-to-edit workflows.

[MIT License](LICENSE) · [GitHub releases](https://github.com/stephanteig/markerpull/releases) · [Issues](https://github.com/stephanteig/markerpull/issues)

</div>
