-- MarkerPull_Setup_Python.lua  (generert av scripts/build_setup.py; ikke rediger manuelt)
-- Selvstendig installer for MarkerPull 2.1.2, Python-versjonen
--
-- BRUK:
--   1. Åpne DaVinci Resolve og gå til Fusion-siden
--   2. Åpne scripting-konsollen (Workspace > Console)
--   3. Dra denne filen inn i konsollvinduet
--
-- Installereren kopierer én kjent payload til brukerens Utility-mappe, tar
-- byteidentisk backup av en kjent eldre versjon utenfor Scripts-mappene, og
-- nekter å overskrive ukjente eller lokalt endrede filer. Lua- og Python-versjonen
-- har hver sin installer og hver sin fil, og påvirker ikke hverandre. Installereren
-- installerer ingen pakker. Om scriptet faktisk laster bekreftes først når det
-- åpnes fra Workspace > Scripts > Utility.

local M = {}
M.SCRIPT_NAME = "MarkerPull.py"
M.VARIANT = "Python"
M.MENU_NAME = "MarkerPull"
M.OTHER_SCRIPT_NAME = "MarkerPull Lua.lua"
M.OTHER_VARIANT = "Lua"
M.OTHER_MENU_NAME = "MarkerPull Lua"
M.RUNTIME_TEXT = "Python-versjonen trenger Python og wavinfo, som ikke installeres her. Detaljer i MarkerPull-vinduet viser om de er på plass."
M.VERSION = "2.1.2"
M.PAYLOAD_HASH = "769a6b40778f1870"
M.BACKUP_DIR_NAME = "MarkerPull Backups"
M.KNOWN_HASHES = {
    ["017a9022554121ba"] = "MarkerPull fd13ed7 (2026-05-06, installer)",
    ["058dae0f7727a675"] = "MarkerPull fbf21e0 (2026-05-06, installer CRLF)",
    ["07fd30f4544020c6"] = "MarkerPull 44c0cdc (2026-05-06, installer CRLF)",
    ["08c06879637884d4"] = "MarkerPull 221f3c9 (2026-05-06, kildefil CRLF)",
    ["0973a0874b450657"] = "MarkerPull fbf21e0 (2026-05-06, kildefil)",
    ["0a5cdbd7453bc2a5"] = "MarkerPull d9f8b73 (2026-05-06, installer)",
    ["0aee6bc31ed6a61a"] = "MarkerPull 221f3c9 (2026-05-06, kildefil)",
    ["0ee93cf93c415fd5"] = "MarkerPull eccd0ba (2026-05-06, installer)",
    ["0fe922727f476768"] = "MarkerPull 1c85e87 (2026-05-06, installer)",
    ["13835c5a51bce2c1"] = "MarkerPull 44c0cdc (2026-05-06, kildefil)",
    ["14184bc9639a7c69"] = "MarkerPull d9f8b73 (2026-05-06, installer CRLF)",
    ["157080291cf62316"] = "MarkerPull b3cbd6f (2026-05-11, kildefil)",
    ["16d6cc7121ac7596"] = "MarkerPull 370cf9c (2026-12-30, kildefil CRLF)",
    ["189f856051f3fb35"] = "MarkerPull b3cbd6f (2026-05-11, installer)",
    ["18a7e07a500a31c7"] = "MarkerPull b3cbd6f (2026-05-11, installer CRLF)",
    ["1901e9241c48af71"] = "MarkerPull 3e6d6af (2026-05-06, installer)",
    ["1c6f488c66aee80e"] = "MarkerPull bbc3e74 (2026-12-30, kildefil)",
    ["208353b118e57680"] = "MarkerPull 7fbf332 (2026-12-09, kildefil)",
    ["2415156946845d84"] = "MarkerPull 0231006 (2026-05-06, installer CRLF)",
    ["2447650b5bdc21cf"] = "MarkerPull 7f7362b (2026-05-06, installer)",
    ["25007089045250e8"] = "MarkerPull fbf21e0 (2026-05-06, installer)",
    ["2528bd38418024fc"] = "MarkerPull bbc3e74 (2026-12-30, kildefil CRLF)",
    ["25f7cdb160f2dff0"] = "MarkerPull 3e6d6af (2026-05-06, kildefil)",
    ["28aedd221c233645"] = "MarkerPull 7c5448b (2026-05-11, kildefil CRLF)",
    ["296a66ee418ed327"] = "MarkerPull cfa3814 (2026-12-30, kildefil CRLF)",
    ["2bb80add0e963fd9"] = "MarkerPull 7c5448b (2026-05-11, kildefil)",
    ["2e817d8544a61d89"] = "MarkerPull d9f8b73 (2026-05-06, kildefil CRLF)",
    ["3030efdc5cc1d143"] = "MarkerPull 62ce314 (2026-05-06, installer)",
    ["30d215c54d6a3da3"] = "MarkerPull c6adb91 (2026-05-06, installer CRLF)",
    ["3126adcb566e1d49"] = "MarkerPull 370cf9c (2026-12-30, installer)",
    ["338815f6220416e5"] = "MarkerPull 1c85e87 (2026-05-06, kildefil CRLF)",
    ["357447b01eba3e87"] = "MarkerPull 5d8d335 (2026-05-06, installer CRLF)",
    ["362f1c6211cf68fa"] = "MarkerPull 7fbf332 (2026-12-09, kildefil CRLF)",
    ["386c34e2347480ea"] = "MarkerPull 7c5448b (2026-05-11, installer CRLF)",
    ["387989947cf76d4d"] = "MarkerPull 0231006 (2026-05-06, kildefil)",
    ["397782d620d3d3b1"] = "MarkerPull 5d8d335 (2026-05-06, installer)",
    ["3b887f852d3d2e60"] = "MarkerPull 3e6d6af (2026-05-06, kildefil CRLF)",
    ["3c55827f51da9e91"] = "MarkerPull 370cf9c (2026-12-30, installer CRLF)",
    ["3d3513df32b608f9"] = "MarkerPull cfa3814 (2026-12-30, kildefil)",
    ["3e450f50400a3a0a"] = "MarkerPull d9f8b73 (2026-05-06, kildefil)",
    ["3fca0c715e0d576d"] = "MarkerPull 5d8d335 (2026-05-06, kildefil)",
    ["42bc7c034ed89e92"] = "MarkerPull fbf21e0 (2026-05-06, kildefil CRLF)",
    ["463dc28b69334e3b"] = "MarkerPull fd13ed7 (2026-05-06, kildefil)",
    ["47bf839124dc5978"] = "MarkerPull 62ce314 (2026-05-06, kildefil)",
    ["48996fe44b7535d9"] = "MarkerPull 44c0cdc (2026-05-06, kildefil CRLF)",
    ["48c304c6355d3a21"] = "MarkerPull 0231006 (2026-05-06, kildefil CRLF)",
    ["4b49518b76e2af6b"] = "MarkerPull 7c5448b (2026-05-11, installer)",
    ["4bbcdd142a3ce871"] = "MarkerPull eccd0ba (2026-05-06, kildefil CRLF)",
    ["4c1a61b72036c59a"] = "MarkerPull fd13ed7 (2026-05-06, installer CRLF)",
    ["4da5d15d421b00ac"] = "MarkerPull c6adb91 (2026-05-06, kildefil)",
    ["4ffa13d96cff0ad0"] = "MarkerPull eccd0ba (2026-05-06, installer CRLF)",
    ["50135ac21f4968dc"] = "MarkerPull b3cbd6f (2026-05-11, kildefil CRLF)",
    ["514de80d0ef4e5ad"] = "MarkerPull 5d8d335 (2026-05-06, kildefil CRLF)",
    ["52df0ccd47d706bb"] = "MarkerPull 221f3c9 (2026-05-06, installer)",
    ["56b7a9ed729d0cb4"] = "MarkerPull 0231006 (2026-05-06, installer)",
    ["57188d3a1a491eaa"] = "MarkerPull 62ce314 (2026-05-06, kildefil CRLF)",
    ["5a4834a90a0c97dd"] = "MarkerPull 221f3c9 (2026-05-06, installer CRLF)",
    ["5ce82f3c53a81c94"] = "MarkerPull 44c0cdc (2026-05-06, installer)",
    ["608da2746b29e0c2"] = "MarkerPull 370cf9c (2026-12-30, kildefil)",
    ["60a7b70d0d94266c"] = "MarkerPull 7f7362b (2026-05-06, installer CRLF)",
    ["61d811a01688ea90"] = "MarkerPull fd13ed7 (2026-05-06, kildefil CRLF)",
    ["66d9aba168c65e42"] = "MarkerPull 7fbf332 (2026-12-09, installer CRLF)",
    ["67145ba353d16805"] = "MarkerPull c6adb91 (2026-05-06, installer)",
    ["696d69157326a39c"] = "MarkerPull cfa3814 (2026-12-30, installer)",
    ["6c866e8d7bd0d315"] = "MarkerPull 7f7362b (2026-05-06, kildefil)",
    ["6d8968a650ecbb6d"] = "MarkerPull c6adb91 (2026-05-06, kildefil CRLF)",
    ["6fe722fe3d6ba97f"] = "MarkerPull 7fbf332 (2026-12-09, installer)",
    ["7179c9700b80d839"] = "MarkerPull bbc3e74 (2026-12-30, installer)",
    ["71da8eb94427024e"] = "MarkerPull 1c85e87 (2026-05-06, installer CRLF)",
    ["732a58ce0f9be05f"] = "MarkerPull 62ce314 (2026-05-06, installer CRLF)",
    ["769a6b40778f1870"] = "denne versjonen (2.1.2)",
    ["783df9fe1ca0a7cd"] = "MarkerPull 7f7362b (2026-05-06, kildefil CRLF)",
    ["7841539f39a4b284"] = "MarkerPull 1c85e87 (2026-05-06, kildefil)",
    ["786c7c0d2f50d651"] = "MarkerPull cfa3814 (2026-12-30, installer CRLF)",
    ["7b66d4fc1a4f6d3e"] = "MarkerPull 3e6d6af (2026-05-06, installer CRLF)",
    ["7c5a1aab20b448fa"] = "MarkerPull eccd0ba (2026-05-06, kildefil)",
    ["7dee6577573773e6"] = "MarkerPull bbc3e74 (2026-12-30, installer CRLF)",
}

M.PAYLOAD = [=[
"""MarkerPull: importerer WAV cue points som markører på Media Pool-klipp i DaVinci Resolve.

Filen er både Utility-scriptet som installeres i Resolve og en importérbar kjerne:

* Import av modulen gjør ingen Resolve-kall og starter ingen CLI.
* Workspace -> Scripts -> Utility kjører filen med `fusion`/`bmd`/`resolve` som globale
  navn; da åpnes dialogen.
* `python3 MarkerPull.py [--diagnose | --read-wav FIL]` er skrivefri diagnostikk.

Skriving skjer kun via `MediaPoolItem.AddMarker` (standard) og, når en verifisert
forekomstmodus er valgt, `TimelineItem.AddMarker`. `Timeline.AddMarker` kalles aldri.
Eksisterende markører slettes, flyttes eller overskrives aldri.
"""

import hashlib
import html
import os
import site
import sys
import time
from fractions import Fraction

MARKERPULL_VERSION = "2.1.2"
MARKER_COLOR = "Blue"
TAG_PREFIX = "markerpull/1"
WAVINFO_REQUIREMENT = "wavinfo>=4,<5"

# ---------------------------------------------------------------------------
# Fase 0-register
# ---------------------------------------------------------------------------
# Skriving tillates bare for Resolve-versjoner der plassering, mål-ID, grenser,
# FPS-kilde og customData er målt i et isolert testprosjekt (se README, «Fase 0»).
# "mediapool.fps_source": "clip" | "project". "instance": None eller mapping
# "source_absolute" (frame fra kildestart i timeline-FPS, uten fratrekk av trim).
VERIFIED_PROFILES = {
    "21.2.0.6": {
        "mediapool": {"fps_source": "clip", "evidence": "docs/fase0-21.2.0.6.md"},
        "custom_data_roundtrip": True,
        "instance": {"mapping": "source_absolute", "evidence": "docs/fase0-21.2.0.6.md"},
    },
}
INSTANCE_MAPPING = "source_absolute"

# Hypotesen som brukes for skrivefri forhåndsvisning når versjonen ikke er målt.
# Den følger målingen i 21.2.0.6: Media Pool bruker klipp-FPS, forekomster bruker
# timeline-FPS regnet fra kildestart.
HYPOTHESIS_MEDIAPOOL_FPS_SOURCE = "clip"

# ---------------------------------------------------------------------------
# Årsakskoder
# ---------------------------------------------------------------------------

REASONS = {
    "no_resolve": "Kunne ikke koble til DaVinci Resolve.",
    "no_project_manager": "Kunne ikke hente ProjectManager.",
    "no_project": "Ingen aktivt prosjekt.",
    "no_timeline": "Ingen aktiv tidslinje.",
    "project_id_unknown": "Prosjektets ID kunne ikke leses.",
    "timeline_id_unknown": "Tidslinjens ID kunne ikke leses.",
    "no_wav": "Ingen WAV-filer i aktiv tidslinje.",
    "no_selection": "Ingen filer er valgt.",
    "missing_wavinfo": "wavinfo mangler i Pythons importsti.",
    "read_failed": "WAV-filen kunne ikke leses.",
    "not_found": "WAV-filen finnes ikke på disk.",
    "unreadable": "WAV-filen kan ikke åpnes (tilgang).",
    "changed_during_read": "WAV-filen endret seg under lesing.",
    "no_cues": "Ingen cue points i filen.",
    "target_id_unknown": "Media Pool-klippets ID kunne ikke leses.",
    "target_ambiguous": "Samme mål-ID peker på ulike filer.",
    "instance_id_unknown": "Tidslinjeklippets ID kunne ikke leses.",
    "fps_missing": "FPS mangler eller er ugyldig.",
    "fps_unsupported": "FPS-verdien er ikke støttet.",
    "fps_conflict": "Klipp-FPS og prosjekt-FPS er ulike; riktig kilde er ikke verifisert.",
    "mapping_unverified": "Markørplassering er ikke verifisert for denne Resolve-versjonen.",
    "instance_mapping_unverified": "Forekomstmodus er ikke verifisert for denne Resolve-versjonen.",
    "speed_unknown": "Klippets hastighet kunne ikke verifiseres som 100 %.",
    "trim_unknown": "Klippets trim kunne ikke leses.",
    "subframe_trim": "Klippet har trim med subframes.",
    "trim_conflict": "GetLeftOffset og GetSourceStartFrame er uenige.",
    "marker_read_failed": "Eksisterende markører kunne ikke leses.",
    "stale_context": "Prosjekt, tidslinje, mål eller filer er endret etter forhåndsvisningen.",
    "preview_used": "Forhåndsvisningen er allerede brukt.",
    "busy": "En handling pågår allerede.",
    "nothing_pending": "Ingen nye markører å opprette.",
}

CANDIDATE_STATES = {
    "pending": "Klar",
    "created": "Opprettet",
    "already_imported": "Allerede importert",
    "tag_elsewhere": "Importert på annen frame",
    "occupied": "Opptatt",
    "collision": "Kollisjon",
    "out_of_bounds": "Utenfor klippet",
    "invalid_cue": "Ugyldig cue",
    "rejected": "Avvist",
    "uncertain": "Usikkert utfall",
    "blocked": "Blokkert",
    "unprocessed": "Ubehandlet",
}

COUNTER_KEYS = ("created", "already_imported", "occupied", "collision", "tag_elsewhere",
                "out_of_bounds", "invalid_cue", "rejected", "uncertain", "blocked", "unprocessed")


def reason_text(code, detail=None):
    base = REASONS.get(code, code)
    return f"{base} ({detail})" if detail else base


# ---------------------------------------------------------------------------
# Små hjelpere for Resolve-objekter (duck typing, aldri unntak ut)
# ---------------------------------------------------------------------------

def _call(obj, method, *args):
    """Kall obj.method(*args). Returnerer (ok, verdi) uten å kaste."""
    if obj is None:
        return False, None
    fn = getattr(obj, method, None)
    if fn is None or not callable(fn):
        return False, None
    try:
        return True, fn(*args)
    except Exception as exc:  # Resolve-broen kan kaste ulike typer
        return False, exc


def _value(obj, method, *args):
    ok, val = _call(obj, method, *args)
    return val if ok else None


def _text_id(val):
    if val is None or val is False:
        return None
    s = str(val).strip()
    return s or None


# ---------------------------------------------------------------------------
# FPS og tidsregning
# ---------------------------------------------------------------------------

_INTEGER_RATES = (16, 18, 24, 25, 30, 48, 50, 60, 72, 90, 96, 100, 120)
_NTSC_RATES = (
    Fraction(24000, 1001),
    Fraction(30000, 1001),
    Fraction(48000, 1001),
    Fraction(60000, 1001),
    Fraction(120000, 1001),
)


def parse_fps(raw):
    """Tolk en FPS-verdi fra Resolve.

    Returnerer (Fraction | None, årsakskode | None, proveniens). Ingen fallback:
    manglende eller ukjent rate gir None med årsak.
    """
    if raw is None or raw is False or raw == "":
        return None, "fps_missing", "ingen verdi"
    text = str(raw).strip()
    note = ""
    upper = text.upper()
    if upper.endswith("DF"):
        # Drop-frame er en tidskodevisning; raten er den samme NTSC-raten.
        text = text[:-2].strip()
        note = " (DF-visning fjernet)"
    try:
        value = float(text)
    except ValueError:
        return None, "fps_missing", f"ikke tall: {raw!r}"
    if not value > 0:
        return None, "fps_missing", f"ikke positiv: {raw!r}"
    for rate in _INTEGER_RATES:
        if abs(value - rate) < 1e-6:
            return Fraction(rate), None, f"{raw!r} -> {rate}{note}"
    for rate in _NTSC_RATES:
        if abs(value - float(rate)) < 5e-4:
            return rate, None, f"{raw!r} -> {rate.numerator}/{rate.denominator}{note}"
    return None, "fps_unsupported", f"{raw!r}"


def exact_frame_position(sample_offset, sample_rate, fps):
    """Eksakt rasjonell frame-posisjon for et sample offset."""
    if isinstance(sample_offset, bool) or not isinstance(sample_offset, int):
        raise ValueError("sample offset må være heltall")
    if isinstance(sample_rate, bool) or not isinstance(sample_rate, int) or sample_rate <= 0:
        raise ValueError("sample rate må være positivt heltall")
    if sample_offset < 0:
        raise ValueError("sample offset kan ikke være negativt")
    if not isinstance(fps, Fraction) or fps <= 0:
        raise ValueError("fps må være positiv Fraction")
    return Fraction(sample_offset) * fps / sample_rate


def nearest_frame(exact):
    """Nærmeste frame, halvveis til partall (Fraction gir eksakt banker's rounding)."""
    return int(round(exact))


def cue_to_frame(sample_offset, sample_rate, fps):
    exact = exact_frame_position(sample_offset, sample_rate, fps)
    return nearest_frame(exact), exact


def format_seconds(sample_offset, sample_rate):
    total = Fraction(sample_offset, sample_rate)
    whole = int(total)
    ms = int((total - whole) * 1000)
    h, rem = divmod(whole, 3600)
    m, s = divmod(rem, 60)
    return f"{h:02d}:{m:02d}:{s:02d}.{ms:03d}"


# ---------------------------------------------------------------------------
# WAV-lesing og cache
# ---------------------------------------------------------------------------

class Cue(object):
    __slots__ = ("cue_id", "sample_offset", "sample_rate", "label", "label_source", "index")

    def __init__(self, cue_id, sample_offset, sample_rate, label, label_source, index):
        self.cue_id = cue_id
        self.sample_offset = sample_offset
        self.sample_rate = sample_rate
        self.label = label
        self.label_source = label_source
        self.index = index

    def key(self, source_id):
        return (source_id, self.cue_id, self.sample_offset, self.sample_rate)

    def __repr__(self):
        return f"Cue(id={self.cue_id}, off={self.sample_offset}, sr={self.sample_rate}, label={self.label!r})"


class WavReadResult(object):
    def __init__(self, status, path, cues=(), detail=None, source_id=None, frame_count=None,
                 fingerprint=None):
        self.status = status  # ok | no_cues | missing_wavinfo | read_failed | not_found | unreadable | changed_during_read
        self.path = path
        self.cues = tuple(cues)
        self.detail = detail
        self.source_id = source_id
        self.frame_count = frame_count
        self.fingerprint = fingerprint

    @property
    def ok(self):
        return self.status == "ok"

    def summary(self):
        if self.status == "ok":
            return str(len(self.cues))
        if self.status == "no_cues":
            return "0"
        if self.status == "missing_wavinfo":
            return "wavinfo?"
        return "feil"


def file_fingerprint(path):
    """Filidentitet for cache og preview-gyldighet. Brukes aldri i markørtaggen."""
    try:
        st = os.stat(path)
    except FileNotFoundError:
        return None, "not_found"
    except OSError:
        return None, "unreadable"
    real = os.path.normcase(os.path.realpath(path))
    mtime_ns = getattr(st, "st_mtime_ns", int(st.st_mtime * 1e9))
    return (real, st.st_dev, st.st_ino, st.st_size, mtime_ns), None


def _decode_label(text):
    """wavinfo dekoder labl som latin-1. Gjenopprett UTF-8 der bytes er gyldig UTF-8."""
    if text is None:
        return ""
    if isinstance(text, bytes):
        raw = text
    else:
        try:
            raw = text.encode("latin-1")
        except UnicodeEncodeError:
            return text.replace("\x00", "").strip()
    try:
        decoded = raw.decode("utf-8")
    except UnicodeDecodeError:
        decoded = raw.decode("latin-1")
    return decoded.replace("\x00", "").strip()


def compute_source_id(sample_rate, channels, bits, frame_count, cue_pairs):
    """Stabil kildeidentitet uavhengig av sti, mtime og labels."""
    h = hashlib.sha256()
    h.update(f"{sample_rate}|{channels}|{bits}|{frame_count}|".encode("ascii"))
    for cue_id, offset in sorted(cue_pairs):
        h.update(f"{cue_id}:{offset};".encode("ascii"))
    return h.hexdigest()[:16]


def _load_wavinfo_reader():
    try:
        from wavinfo import WavInfoReader
    except ImportError:
        return None
    return WavInfoReader


def read_wav_cues(path, reader_class=None):
    """Les cue points fra en WAV-fil. Kaster aldri; returnerer WavReadResult."""
    if reader_class is None:
        reader_class = _load_wavinfo_reader()
        if reader_class is None:
            return WavReadResult("missing_wavinfo", path)
    if not os.path.exists(path):
        return WavReadResult("not_found", path)
    try:
        reader = reader_class(path)
    except FileNotFoundError:
        return WavReadResult("not_found", path)
    except PermissionError as exc:
        return WavReadResult("unreadable", path, detail=str(exc))
    except Exception as exc:
        return WavReadResult("read_failed", path, detail=f"{type(exc).__name__}: {exc}")

    fmt = getattr(reader, "fmt", None)
    sample_rate = getattr(fmt, "sample_rate", None) if fmt else None
    if isinstance(sample_rate, bool) or not isinstance(sample_rate, int) or sample_rate <= 0:
        return WavReadResult("read_failed", path, detail="fmt-chunk mangler eller har ugyldig sample rate")
    data = getattr(reader, "data", None)
    frame_count = getattr(data, "frame_count", None) if data else None
    if not isinstance(frame_count, int) or frame_count < 0:
        frame_count = None

    cues_reader = getattr(reader, "cues", None)
    raw_cues = list(getattr(cues_reader, "cues", None) or []) if cues_reader else []
    if not raw_cues:
        sid = compute_source_id(sample_rate, getattr(fmt, "channel_count", 0),
                                getattr(fmt, "bits_per_sample", 0), frame_count, [])
        return WavReadResult("no_cues", path, source_id=sid, frame_count=frame_count)

    labels = {}
    for entry in (getattr(cues_reader, "labels", None) or []):
        name = getattr(entry, "name", None)
        if name is not None and name not in labels:
            labels[name] = _decode_label(getattr(entry, "text", ""))

    cues = []
    pairs = []
    for i, point in enumerate(raw_cues):
        cue_id = getattr(point, "name", None)
        offset = getattr(point, "sample_offset", None)
        if not isinstance(cue_id, int) or not isinstance(offset, int):
            return WavReadResult("read_failed", path, detail=f"cue {i + 1} har ugyldige felt")
        label = labels.get(cue_id, "")
        source = "labl" if label else "fallback"
        if not label:
            label = f"Marker {i + 1}"
        cues.append(Cue(cue_id, offset, sample_rate, label, source, i))
        pairs.append((cue_id, offset))

    sid = compute_source_id(sample_rate, getattr(fmt, "channel_count", 0),
                            getattr(fmt, "bits_per_sample", 0), frame_count, pairs)
    return WavReadResult("ok", path, cues, source_id=sid, frame_count=frame_count)


class CueCache(object):
    """Leser hver fil én gang per uendret fingerprint."""

    def __init__(self, reader_class=None, reader_fn=None):
        self._entries = {}
        self._reader_class = reader_class
        self._reader_fn = reader_fn or read_wav_cues
        self.reads = 0

    def get(self, path):
        fp, err = file_fingerprint(path)
        if fp is None:
            return WavReadResult(err, path)
        cached = self._entries.get(fp)
        if cached is not None:
            return cached
        self.reads += 1
        if self._reader_class is not None:
            result = self._reader_fn(path, reader_class=self._reader_class)
        else:
            result = self._reader_fn(path)
        after, _ = file_fingerprint(path)
        if after != fp:
            return WavReadResult("changed_during_read", path)
        result.fingerprint = fp
        if result.status != "missing_wavinfo":
            self._entries[fp] = result
        return result


# ---------------------------------------------------------------------------
# Markør-tagger
# ---------------------------------------------------------------------------

def make_tag(source_id, cue):
    return (f"{TAG_PREFIX};src={source_id};cue={cue.cue_id};"
            f"off={cue.sample_offset};sr={cue.sample_rate}")


def parse_tag(custom_data):
    if not isinstance(custom_data, str) or not custom_data.startswith(TAG_PREFIX + ";"):
        return None
    fields = {}
    for part in custom_data.split(";")[1:]:
        if "=" in part:
            k, v = part.split("=", 1)
            fields[k] = v
    try:
        return (fields["src"], int(fields["cue"]), int(fields["off"]), int(fields["sr"]))
    except (KeyError, ValueError):
        return None


def normalize_markers(raw):
    """GetMarkers-resultat -> {frame: info}. None betyr ugyldig/ukjent svar."""
    if not isinstance(raw, dict):
        return None
    out = {}
    for frame, info in raw.items():
        try:
            f = float(frame)
        except (TypeError, ValueError):
            return None
        if f != int(f):
            return None
        out[int(f)] = info if isinstance(info, dict) else {}
    return out


def read_markers(obj):
    ok, raw = _call(obj, "GetMarkers")
    if not ok:
        return None
    return normalize_markers(raw)


def index_tags(markers):
    """{tag_key: [frames]} for MarkerPull-taggede markører."""
    tags = {}
    for frame, info in markers.items():
        key = parse_tag(info.get("customData"))
        if key is not None:
            tags.setdefault(key, []).append(frame)
    return tags


# ---------------------------------------------------------------------------
# Kontekst (skrivefri skanning av Resolve)
# ---------------------------------------------------------------------------

class InstanceInfo(object):
    def __init__(self, item, instance_id, track, start, duration, left_offset,
                 source_start, speed):
        self.item = item
        self.instance_id = instance_id
        self.track = track
        self.start = start
        self.duration = duration
        self.left_offset = left_offset
        self.source_start = source_start
        self.speed = speed


class MediaTarget(object):
    def __init__(self, target_id, mpi, path, clip_fps_raw):
        self.target_id = target_id
        self.mpi = mpi
        self.path = path
        self.clip_fps_raw = clip_fps_raw
        self.instances = []
        self.blocked = None  # årsakskode

    @property
    def name(self):
        return os.path.basename(self.path)


class ContextSnapshot(object):
    def __init__(self):
        self.ok = False
        self.reason = None
        self.product = None
        self.version = None
        self.project = None
        self.project_id = None
        self.project_name = None
        self.project_fps_raw = None
        self.timeline = None
        self.timeline_id = None
        self.timeline_name = None
        self.timeline_fps_raw = None
        self.timeline_start = None
        self.targets = []  # MediaTarget
        self.blocked_items = []  # (beskrivelse, årsak)

    def files(self):
        """Unike filstier i oppdaget rekkefølge."""
        seen = []
        for t in self.targets:
            if t.path not in seen:
                seen.append(t.path)
        return seen

    def targets_for(self, path):
        return [t for t in self.targets if t.path == path]


def path_key(path):
    return os.path.normcase(os.path.normpath(path))


def read_speed(item):
    """Klippets hastighet i prosent, eller None. Målt i 21.2.0.6: GetSpeed() gir
    {"Percentage": 100.0, ...}; GetProperty("Speed") gir False for lydklipp."""
    ok, speed = _call(item, "GetSpeed")
    value = speed.get("Percentage") if ok and isinstance(speed, dict) else None
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    return float(value)


def scan_context(resolve):
    """Les aktivt prosjekt, tidslinje og WAV-mål. Ingen skrivende kall."""
    snap = ContextSnapshot()
    if resolve is None:
        snap.reason = "no_resolve"
        return snap
    snap.product = _value(resolve, "GetProductName")
    snap.version = _value(resolve, "GetVersionString")
    pm = _value(resolve, "GetProjectManager")
    if not pm:
        snap.reason = "no_project_manager"
        return snap
    project = _value(pm, "GetCurrentProject")
    if not project:
        snap.reason = "no_project"
        return snap
    snap.project = project
    snap.project_name = _value(project, "GetName")
    snap.project_id = _text_id(_value(project, "GetUniqueId"))
    snap.project_fps_raw = _value(project, "GetSetting", "timelineFrameRate")
    if not snap.project_id:
        snap.reason = "project_id_unknown"
        return snap
    timeline = _value(project, "GetCurrentTimeline")
    if not timeline:
        snap.reason = "no_timeline"
        return snap
    snap.timeline = timeline
    snap.timeline_name = _value(timeline, "GetName")
    snap.timeline_id = _text_id(_value(timeline, "GetUniqueId"))
    snap.timeline_fps_raw = _value(timeline, "GetSetting", "timelineFrameRate")
    snap.timeline_start = _value(timeline, "GetStartFrame")
    if not snap.timeline_id:
        snap.reason = "timeline_id_unknown"
        return snap

    by_id = {}
    track_count = _value(timeline, "GetTrackCount", "audio")
    if not isinstance(track_count, int):
        track_count = 0
    for track in range(1, track_count + 1):
        items = _value(timeline, "GetItemListInTrack", "audio", track) or []
        for item in items:
            mpi = _value(item, "GetMediaPoolItem")
            if not mpi:
                continue
            path = _value(mpi, "GetClipProperty", "File Path")
            if not isinstance(path, str) or not path:
                continue
            if os.path.splitext(path)[1].lower() != ".wav":
                continue
            target_id = _text_id(_value(mpi, "GetUniqueId"))
            if not target_id:
                snap.blocked_items.append((os.path.basename(path), "target_id_unknown"))
                continue
            target = by_id.get(target_id)
            if target is None:
                target = MediaTarget(target_id, mpi, path, _value(mpi, "GetClipProperty", "FPS"))
                by_id[target_id] = target
                snap.targets.append(target)
            elif path_key(target.path) != path_key(path):
                target.blocked = "target_ambiguous"
            instance_id = _text_id(_value(item, "GetUniqueId"))
            if instance_id and any(i.instance_id == instance_id for i in target.instances):
                continue
            target.instances.append(InstanceInfo(
                item=item,
                instance_id=instance_id,
                track=track,
                start=_value(item, "GetStart"),
                duration=_value(item, "GetDuration"),
                left_offset=_value(item, "GetLeftOffset", True),  # med subframes
                source_start=_value(item, "GetSourceStartFrame"),
                speed=read_speed(item),
            ))
    snap.ok = True
    if not snap.targets:
        snap.reason = "no_wav"
    return snap


def current_ids(resolve):
    """Billig kontekstsjekk før hvert skriv: (prosjekt-ID, tidslinje-ID)."""
    pm = _value(resolve, "GetProjectManager")
    project = _value(pm, "GetCurrentProject")
    timeline = _value(project, "GetCurrentTimeline")
    return _text_id(_value(project, "GetUniqueId")), _text_id(_value(timeline, "GetUniqueId"))


def get_profile(version):
    if not version:
        return None
    return VERIFIED_PROFILES.get(str(version).strip())


# ---------------------------------------------------------------------------
# Plan
# ---------------------------------------------------------------------------

class Candidate(object):
    def __init__(self, cue, frame, exact, tag, status, detail=None):
        self.cue = cue
        self.frame = frame
        self.exact = exact
        self.tag = tag
        self.status = status
        self.detail = detail


class TargetPlan(object):
    def __init__(self, kind, target_id, name, path):
        self.kind = kind  # "mediapool" | "instance"
        self.target_id = target_id
        self.name = name
        self.path = path
        self.parent_id = None
        self.fps = None
        self.fps_provenance = None
        self.blocked = None
        self.blocked_detail = None
        self.write_blocked = None  # årsak til at skriving ikke er tillatt (preview vises likevel)
        self.existing_count = 0
        self.candidates = []

    def label(self):
        if self.kind == "mediapool":
            return f"Media Pool: {self.name}"
        return f"Forekomst: {self.name} ({self.target_id})"

    def counts(self):
        c = dict((k, 0) for k in COUNTER_KEYS)
        c["pending"] = 0
        for cand in self.candidates:
            c[cand.status] = c.get(cand.status, 0) + 1
        return c


class Plan(object):
    def __init__(self):
        self.signature = None
        self.targets = []
        self.file_results = {}
        self.reasons = []  # globale sperrer for skriving
        self.consumed = False
        self.profile_version = None
        self.include_instances = False
        self.trust_tags = False

    @property
    def write_allowed(self):
        return not self.reasons and any(
            c.status == "pending" for t in self.targets if not t.blocked and not t.write_blocked
            for c in t.candidates)

    def pending_count(self):
        return sum(1 for t in self.targets if not t.blocked and not t.write_blocked
                   for c in t.candidates if c.status == "pending")


def context_signature(snap, selected_paths, include_instances, fingerprints):
    targets = []
    for t in snap.targets:
        if t.path not in selected_paths:
            continue
        inst = tuple(sorted(
            (str(i.instance_id), i.track, str(i.start), str(i.duration), str(i.left_offset),
             str(i.source_start), str(i.speed))
            for i in t.instances)) if include_instances else ()
        targets.append((t.target_id, path_key(t.path), str(t.clip_fps_raw), t.blocked, inst))
    return (
        snap.project_id, snap.timeline_id, str(snap.version),
        str(snap.project_fps_raw), str(snap.timeline_fps_raw), str(snap.timeline_start),
        tuple(sorted(targets)),
        tuple(sorted(path_key(p) for p in selected_paths)),
        bool(include_instances),
        tuple(sorted((path_key(p), fp) for p, fp in fingerprints.items())),
    )


def _classify(cands, markers, trust_tags, upper_bound, lower_bound=0):
    """Sett status på kandidater mot eksisterende markører. Muterer cands."""
    tags = index_tags(markers) if trust_tags else {}
    for cand in cands:
        if cand.status != "pending":
            continue
        if cand.frame < lower_bound or (upper_bound is not None and cand.frame >= upper_bound):
            cand.status = "out_of_bounds"
            continue
        key = parse_tag(cand.tag)
        frames = tags.get(key, []) if trust_tags else []
        if cand.frame in frames:
            cand.status = "already_imported"
        elif frames:
            cand.status = "tag_elsewhere"
            cand.detail = f"frame {', '.join(str(f) for f in sorted(frames))}"
        elif cand.frame in markers:
            cand.status = "occupied"
            name = markers[cand.frame].get("name")
            cand.detail = f"eksisterende markør «{name}»" if name else "eksisterende markør"
    # Flere ledige cues på samme frame: laveste sample offset, deretter cue-ID vinner.
    by_frame = {}
    for cand in cands:
        if cand.status == "pending":
            by_frame.setdefault(cand.frame, []).append(cand)
    for frame, group in by_frame.items():
        if len(group) < 2:
            continue
        group.sort(key=lambda c: (c.cue.sample_offset, c.cue.cue_id))
        winner = group[0]
        winner.detail = f"vinner over {len(group) - 1} cue(s) på frame {frame}"
        for loser in group[1:]:
            loser.status = "collision"
            loser.detail = f"tapte mot cue {winner.cue.cue_id} («{winner.cue.label}»)"


def _source_upper_bound(result, fps):
    """Halvåpen øvre grense (eksakt) i frames for kildefilen, eller None."""
    if result.frame_count is None:
        return None
    return Fraction(result.frame_count) * fps / result.cues[0].sample_rate if result.cues else None


def _source_start_matches(source_start, left, tl_fps, clip_fps_raw):
    """Krysskontroll av venstre trim (timeline-FPS) mot GetSourceStartFrame (klipp-FPS).

    Resolve runder kildeframen ned, også når flyttall gir 57,999… for frame 58
    (målt i 21.2.0.6: 2,32 s ved 25 fps gir 57). Inntil én frame lavere godtas derfor,
    aldri høyere. Verdien brukes bare som kontroll, ikke til å beregne markørframes.
    """
    if not isinstance(source_start, (int, float)) or isinstance(source_start, bool):
        return True  # ingen verdi å kontrollere mot
    clip_fps = parse_fps(clip_fps_raw)[0] or tl_fps
    expected = left * clip_fps / tl_fps
    return expected - 1 <= source_start <= expected


def build_plan(snap, cue_cache, selected_paths, include_instances=False, profile=None,
               profile_lookup=get_profile):
    """Bygg en skrivefri plan. Leser markører, skriver ingenting."""
    plan = Plan()
    plan.include_instances = bool(include_instances)
    if not snap.ok:
        plan.reasons.append(snap.reason or "no_resolve")
        return plan
    if profile is None:
        profile = profile_lookup(snap.version)
    plan.profile_version = snap.version if profile else None
    selected = [p for p in snap.files() if p in set(selected_paths)]
    if not snap.targets:
        plan.reasons.append("no_wav")
    elif not selected:
        plan.reasons.append("no_selection")

    fingerprints = {}
    for path in selected:
        result = cue_cache.get(path)
        plan.file_results[path] = result
        fingerprints[path] = result.fingerprint
        if result.status == "missing_wavinfo" and "missing_wavinfo" not in plan.reasons:
            plan.reasons.append("missing_wavinfo")

    mp_profile = (profile or {}).get("mediapool")
    inst_profile = (profile or {}).get("instance")
    if inst_profile and inst_profile.get("mapping") != INSTANCE_MAPPING:
        inst_profile = None  # ukjent mapping skal aldri åpne for skriving
    trust_tags = bool((profile or {}).get("custom_data_roundtrip"))
    plan.trust_tags = trust_tags
    project_fps, project_err, project_prov = parse_fps(snap.project_fps_raw)
    tl_fps, tl_err, tl_prov = parse_fps(snap.timeline_fps_raw)

    for path in selected:
        result = plan.file_results[path]
        for target in snap.targets_for(path):
            tp = TargetPlan("mediapool", target.target_id, target.name, path)
            plan.targets.append(tp)
            if target.blocked:
                tp.blocked = target.blocked
                continue
            if not result.ok:
                tp.blocked = result.status
                tp.blocked_detail = result.detail
                continue
            # FPS for Media Pool-mål
            clip_fps, clip_err, clip_prov = parse_fps(target.clip_fps_raw)
            source = mp_profile["fps_source"] if mp_profile else HYPOTHESIS_MEDIAPOOL_FPS_SOURCE
            if source == "clip":
                fps, err, prov = clip_fps, clip_err, "klipp-FPS " + clip_prov
            else:
                fps, err, prov = project_fps, project_err, "prosjekt-FPS " + project_prov
            if fps is None:
                tp.blocked = err
                tp.blocked_detail = prov
                continue
            if clip_fps is not None and project_fps is not None and clip_fps != project_fps:
                tp.blocked = "fps_conflict"
                tp.blocked_detail = f"klipp {clip_prov}, prosjekt {project_prov}"
                continue
            tp.fps = fps
            tp.fps_provenance = prov + ("" if mp_profile else " [hypotese]")
            if not mp_profile:
                tp.write_blocked = "mapping_unverified"
            markers = read_markers(target.mpi)
            if markers is None:
                tp.blocked = "marker_read_failed"
                continue
            tp.existing_count = len(markers)
            upper = _source_upper_bound(result, fps)
            for cue in result.cues:
                tag = make_tag(result.source_id, cue)
                if result.frame_count is not None and cue.sample_offset >= result.frame_count:
                    tp.candidates.append(Candidate(cue, None, None, tag, "invalid_cue",
                                                   "etter siste sample"))
                    continue
                frame, exact = cue_to_frame(cue.sample_offset, cue.sample_rate, fps)
                tp.candidates.append(Candidate(cue, frame, exact, tag, "pending"))
            _classify(tp.candidates, markers, trust_tags, upper)

            if not include_instances:
                continue
            for inst in target.instances:
                ip = TargetPlan("instance", inst.instance_id or "?", target.name, path)
                ip.parent_id = target.target_id
                plan.targets.append(ip)
                if not inst.instance_id:
                    ip.blocked = "instance_id_unknown"
                    continue
                if tl_fps is None:
                    ip.blocked = tl_err
                    ip.blocked_detail = "timeline-FPS " + tl_prov
                    continue
                left = inst.left_offset
                if not isinstance(left, (int, float)) or isinstance(left, bool):
                    ip.blocked = "trim_unknown"
                    continue
                if abs(left - round(left)) > 1e-3:
                    ip.blocked = "subframe_trim"
                    ip.blocked_detail = f"left={left}"
                    continue
                left = int(round(left))
                if not _source_start_matches(inst.source_start, left, tl_fps, target.clip_fps_raw):
                    ip.blocked = "trim_conflict"
                    ip.blocked_detail = f"left={left}, source_start={inst.source_start}"
                    continue
                try:
                    speed_ok = float(inst.speed) == 100.0
                except (TypeError, ValueError):
                    speed_ok = False
                if not speed_ok:
                    ip.blocked = "speed_unknown"
                    ip.blocked_detail = f"Speed={inst.speed!r}"
                    continue
                dur = inst.duration
                if not isinstance(dur, (int, float)) or isinstance(dur, bool) or dur <= 0:
                    ip.blocked = "trim_unknown"
                    ip.blocked_detail = f"duration={dur!r}"
                    continue
                ip.fps = tl_fps
                ip.fps_provenance = "timeline-FPS " + tl_prov + ("" if inst_profile else " [hypotese]")
                if not inst_profile:
                    ip.write_blocked = "instance_mapping_unverified"
                markers = read_markers(inst.item)
                if markers is None:
                    ip.blocked = "marker_read_failed"
                    continue
                ip.existing_count = len(markers)
                for cue in result.cues:
                    tag = make_tag(result.source_id, cue)
                    if result.frame_count is not None and cue.sample_offset >= result.frame_count:
                        ip.candidates.append(Candidate(cue, None, None, tag, "invalid_cue",
                                                       "etter siste sample"))
                        continue
                    # Målt: TimelineItem.AddMarker regner frame fra kildestart, ikke fra
                    # trimpunktet. Bare cues innenfor den synlige delen tas med.
                    frame, exact = cue_to_frame(cue.sample_offset, cue.sample_rate, tl_fps)
                    ip.candidates.append(Candidate(cue, frame, exact, tag, "pending"))
                _classify(ip.candidates, markers, trust_tags, left + Fraction(dur), left)

    plan.signature = context_signature(snap, set(selected), include_instances, fingerprints)
    return plan


# ---------------------------------------------------------------------------
# Utføring
# ---------------------------------------------------------------------------

class ImportReport(object):
    def __init__(self):
        self.refused = None  # årsakskode hvis ingenting ble forsøkt
        self.aborted = None  # årsakskode hvis kjøringen stoppet underveis
        self.targets = []  # (TargetPlan, counts)
        self.calls = []  # (kind, target_id, frame) for hvert AddMarker-kall

    def totals(self):
        total = dict((k, 0) for k in COUNTER_KEYS)
        for _, counts in self.targets:
            for k in COUNTER_KEYS:
                total[k] += counts.get(k, 0)
        return total


def _fresh_fingerprints(paths):
    return dict((p, file_fingerprint(p)[0]) for p in paths)


def execute_plan(plan, resolve, scan=scan_context, ids=current_ids):
    """Utfør en forhåndsvist plan etter fersk kontekstkontroll.

    Bare `True` fra AddMarker teller som opprettet. Ingen retry, ingen sletting.
    """
    report = ImportReport()
    if plan is None or plan.consumed:
        report.refused = "preview_used"
        return report
    plan.consumed = True  # ugyldiggjør før første arbeid
    if plan.reasons:
        report.refused = plan.reasons[0]
        return report
    if not plan.write_allowed:
        blocked = [t.write_blocked for t in plan.targets if t.write_blocked]
        report.refused = blocked[0] if blocked else "nothing_pending"
        return report

    fresh = scan(resolve)
    selected = set(plan.file_results.keys())
    fresh_sig = context_signature(fresh, selected, plan.include_instances,
                                  _fresh_fingerprints(selected)) if fresh.ok else None
    if fresh_sig != plan.signature:
        report.refused = "stale_context"
        return report
    expected_ids = (fresh.project_id, fresh.timeline_id)

    objects = {}
    for t in fresh.targets:
        objects[("mediapool", t.target_id)] = t.mpi
        for inst in t.instances:
            if inst.instance_id:
                objects[("instance", inst.instance_id)] = inst.item

    trust_tags = plan.trust_tags
    stop_all = False
    for tp in plan.targets:
        counts = dict((k, 0) for k in COUNTER_KEYS)
        report.targets.append((tp, counts))
        if tp.blocked or tp.write_blocked:
            for cand in tp.candidates:
                if cand.status == "pending":
                    cand.status = "blocked"
            for cand in tp.candidates:
                counts[cand.status] = counts.get(cand.status, 0) + 1
            continue
        if stop_all:
            for cand in tp.candidates:
                if cand.status == "pending":
                    cand.status = "unprocessed"
                counts[cand.status] = counts.get(cand.status, 0) + 1
            continue
        obj = objects.get((tp.kind, tp.target_id))
        markers = read_markers(obj) if obj is not None else None
        if markers is None:
            for cand in tp.candidates:
                if cand.status == "pending":
                    cand.status = "blocked"
                    cand.detail = reason_text("marker_read_failed")
                counts[cand.status] = counts.get(cand.status, 0) + 1
            continue
        stop_target = False
        for cand in tp.candidates:
            if cand.status != "pending":
                counts[cand.status] = counts.get(cand.status, 0) + 1
                continue
            if stop_all or stop_target:
                cand.status = "unprocessed"
                counts["unprocessed"] += 1
                continue
            if ids(resolve) != expected_ids:
                report.aborted = "stale_context"
                stop_all = True
                cand.status = "unprocessed"
                counts["unprocessed"] += 1
                continue
            # Revalider rett før skriv
            markers = read_markers(obj)
            if markers is None:
                cand.status = "blocked"
                cand.detail = reason_text("marker_read_failed")
                counts["blocked"] += 1
                stop_target = True
                continue
            tags = index_tags(markers) if trust_tags else {}
            frames = tags.get(parse_tag(cand.tag), [])
            if cand.frame in frames:
                cand.status = "already_imported"
                counts["already_imported"] += 1
                continue
            if frames:
                cand.status = "tag_elsewhere"
                counts["tag_elsewhere"] += 1
                continue
            if cand.frame in markers:
                cand.status = "occupied"
                counts["occupied"] += 1
                continue
            report.calls.append((tp.kind, tp.target_id, cand.frame))
            try:
                result = obj.AddMarker(cand.frame, MARKER_COLOR, cand.cue.label,
                                       f"MarkerPull cue {cand.cue.cue_id}", 1, cand.tag)
            except Exception as exc:
                result = exc
            if result is True:
                cand.status = "created"
                counts["created"] += 1
                continue
            if result is False:
                cand.status = "rejected"
                cand.detail = "AddMarker returnerte False"
                counts["rejected"] += 1
            else:
                after = read_markers(obj)
                present = after is not None and cand.frame in after and \
                    after[cand.frame].get("customData") == cand.tag
                cand.status = "uncertain"
                what = "unntak" if isinstance(result, Exception) else f"retur {result!r}"
                look = "markør funnet ved oppslag" if present else (
                    "oppslag feilet" if after is None else "ingen markør ved oppslag")
                cand.detail = f"{what}; {look}"
                counts["uncertain"] += 1
            stop_target = True  # resten av dette målet behandles ikke
    return report


# ---------------------------------------------------------------------------
# Runtime-miljø
# ---------------------------------------------------------------------------

def wavinfo_status():
    try:
        import wavinfo  # noqa: F401
    except ImportError:
        return None, None
    version = None
    try:
        from importlib import metadata
        version = metadata.version("wavinfo")
    except Exception:
        version = getattr(sys.modules.get("wavinfo"), "__version__", None)
    return version, getattr(sys.modules.get("wavinfo"), "__file__", None)


def runtime_report():
    version, path = wavinfo_status()
    return {
        "python": sys.version.split()[0],
        "implementation": sys.implementation.name,
        "executable": sys.executable,
        "prefix": sys.prefix,
        "base_prefix": getattr(sys, "base_prefix", sys.prefix),
        "platform": sys.platform,
        "wavinfo_version": version,
        "wavinfo_path": path,
    }


def wavinfo_install_hint(env=None, isfile=os.path.isfile, user_site=None, sys_path=None,
                         enable_user_site=None):
    """Manuell installasjonskommando for den interpreteren som faktisk kjører.

    Returnerer (kommando | None, forklaring). Ingen kommando foreslås for innebygd
    ResolvePython (uten pip) eller ukjente miljøer.
    """
    env = env or runtime_report()
    prefix = env["base_prefix"] or ""
    ver = ".".join(env["python"].split(".")[:2])
    if user_site is None:
        try:
            user_site = site.getusersitepackages()
        except Exception:
            user_site = None
    sys_path = sys.path if sys_path is None else sys_path
    if enable_user_site is None:
        enable_user_site = bool(getattr(site, "ENABLE_USER_SITE", False))
    joined = (prefix + " " + (env.get("executable") or "")).lower()
    if "resolvepython" in joined:
        return None, ("Resolve kjører innebygd ResolvePython uten pip. Ingen støttet "
                      "installasjonskommando er bekreftet for dette miljøet (se README).")
    user_ok = bool(user_site) and enable_user_site and user_site in sys_path
    if env["platform"] == "darwin" and prefix.startswith("/Library/Frameworks/Python.framework/Versions/"):
        exe = os.path.join(prefix, "bin", f"python{ver}")
        if not isfile(exe):
            return None, f"Fant ikke {exe}."
        if not user_ok:
            return None, "Brukerens site-packages er ikke på importstien til denne Python-en."
        return (f'"{exe}" -m pip install --user "{WAVINFO_REQUIREMENT}"',
                f"Gjelder Python {env['python']} i {prefix}. Start MarkerPull på nytt etterpå.")
    if env["platform"].startswith("win"):
        exe = os.path.join(prefix, "python.exe")
        if not isfile(exe):
            return None, f"Fant ikke {exe}."
        if not user_ok:
            return None, "Brukerens site-packages er ikke på importstien til denne Python-en."
        return (f"& '{exe}' -m pip install --user '{WAVINFO_REQUIREMENT}'",
                f"PowerShell. Gjelder Python {env['python']} i {prefix}.")
    return None, f"Ukjent Python-miljø ({prefix}). Ingen kommando er bekreftet."


# ---------------------------------------------------------------------------
# Tekstrapporter (brukes av UI og CLI)
# ---------------------------------------------------------------------------

def describe_context(snap):
    if not snap.ok:
        return reason_text(snap.reason or "no_resolve")
    return (f"Prosjekt: {snap.project_name}   Tidslinje: {snap.timeline_name}   "
            f"FPS prosjekt/tidslinje: {snap.project_fps_raw}/{snap.timeline_fps_raw}")


def plan_rows(plan):
    """Rader for forhåndsvisning: (mål, label, tid, frame, status)."""
    rows = []
    for tp in plan.targets:
        if tp.blocked:
            rows.append((tp.label(), "", "", "", "Blokkert: " + reason_text(tp.blocked, tp.blocked_detail)))
            continue
        head = f"{tp.existing_count} eksisterende markør(er); {tp.fps_provenance}"
        if tp.write_blocked:
            head += "; skriving sperret: " + reason_text(tp.write_blocked)
        rows.append((tp.label(), "", "", "", head))
        for cand in tp.candidates:
            status = CANDIDATE_STATES.get(cand.status, cand.status)
            if cand.detail:
                status += f" ({cand.detail})"
            rows.append(("", cand.cue.label,
                         format_seconds(cand.cue.sample_offset, cand.cue.sample_rate),
                         "" if cand.frame is None else str(cand.frame), status))
    return rows


def describe_report(report):
    if report.refused:
        return "Ingen markører skrevet: " + reason_text(report.refused)
    lines = []
    if report.aborted:
        lines.append("Avbrutt underveis: " + reason_text(report.aborted))
    for tp, counts in report.targets:
        parts = [f"{CANDIDATE_STATES[k].lower()} {counts[k]}" for k in COUNTER_KEYS if counts.get(k)]
        lines.append(f"{tp.label()}: " + (", ".join(parts) if parts else "ingen cues"))
    t = report.totals()
    lines.insert(0, f"Opprettet {t['created']}, allerede importert {t['already_imported']}, "
                    f"opptatt/kollisjon {t['occupied'] + t['collision'] + t['tag_elsewhere']}, "
                    f"avvist/usikker {t['rejected'] + t['uncertain']}, "
                    f"blokkert/ubehandlet {t['blocked'] + t['unprocessed'] + t['out_of_bounds'] + t['invalid_cue']}.")
    return "\n".join(lines)


# ---------------------------------------------------------------------------
# Visningsdata for vinduet (rene funksjoner uten UI-kall)
# ---------------------------------------------------------------------------
# Tone velger farge. Statusordet vises alltid i tillegg, så farge er aldri eneste signal.

STATE_TONES = {
    "pending": "ok", "created": "ok",
    "already_imported": "muted", "unprocessed": "muted",
    "occupied": "warn", "collision": "warn", "tag_elsewhere": "warn", "out_of_bounds": "warn",
    "invalid_cue": "error", "rejected": "error", "uncertain": "error", "blocked": "error",
}


class PreviewGroup(object):
    """Ett mål i forhåndsvisningen: overskrift, status og markørrader."""

    def __init__(self, title, status, tone, tooltip, note=None):
        self.title = title
        self.status = status
        self.tone = tone
        self.tooltip = tooltip
        self.note = note  # synlig årsak når målet er sperret
        self.rows = []  # (label, tid, frame, status, tone, detalj)


def count_text(n, one="markør", many="markører"):
    return f"{n} {one if n == 1 else many}"


def preview_groups(plan):
    groups = []
    instance_no = {}
    for tp in plan.targets:
        if tp.kind == "mediapool":
            title = f"Media Pool: {tp.name}"
        else:
            instance_no[tp.path] = instance_no.get(tp.path, 0) + 1
            title = f"Tidslinjeklipp {instance_no[tp.path]}: {tp.name}"
        if tp.blocked:
            empty = tp.blocked == "no_cues"
            groups.append(PreviewGroup(title, "Ingen cues" if empty else "Blokkert",
                                       "muted" if empty else "error", tp.path,
                                       reason_text(tp.blocked, tp.blocked_detail)))
            continue
        tip = f"{tp.path}\nFPS: {tp.fps_provenance}\nEksisterende markører: {tp.existing_count}"
        group = PreviewGroup(title, "Sperret" if tp.write_blocked else count_text(len(tp.candidates)),
                             "warn" if tp.write_blocked else "muted", tip,
                             reason_text(tp.write_blocked) if tp.write_blocked else None)
        for cand in tp.candidates:
            status = CANDIDATE_STATES.get(cand.status, cand.status)
            tone = STATE_TONES.get(cand.status, "error")
            if tp.write_blocked and cand.status == "pending":
                status, tone = "Hypotese", "warn"  # beregnet, men kan ikke skrives
            group.rows.append((cand.cue.label,
                               format_seconds(cand.cue.sample_offset, cand.cue.sample_rate),
                               "" if cand.frame is None else str(cand.frame), status, tone,
                               cand.detail or ""))
        groups.append(group)
    return groups


def status_summary(plan):
    """(tekst, tone) for statuslinjen ved siden av importknappen."""
    if plan.reasons:
        return " ".join(reason_text(r) for r in plan.reasons), \
            "muted" if plan.reasons == ["no_selection"] else "error"
    if plan.write_allowed:
        n = plan.pending_count()
        return f"{count_text(n)} kan opprettes. Ingenting er skrevet ennå.", "ok"
    reasons = sorted(set(t.write_blocked or t.blocked for t in plan.targets
                         if t.write_blocked or t.blocked))
    states = set(c.status for t in plan.targets for c in t.candidates)
    if not reasons and states == {"already_imported"}:
        return "Alle markørene er allerede importert.", "muted"
    text = " ".join(["Ingen nye markører kan opprettes."] + [reason_text(r) for r in reasons])
    return text, "muted" if set(reasons) <= {"no_cues"} else "warn"


def _fps_text(raw):
    try:
        return f"{float(raw):g} fps"
    except (TypeError, ValueError):
        return "ukjent fps"


def environment_badge(snap, env):
    """(tekst, tone, problem) for statusmerket øverst. `problem` er None når alt er klart."""
    if not env["wavinfo_path"]:
        return "wavinfo mangler", "error", "missing_wavinfo"
    if not snap.ok:
        return reason_text(snap.reason or "no_resolve").rstrip("."), "error", snap.reason or "no_resolve"
    if not get_profile(snap.version):
        return f"Skriving sperret · Resolve {snap.version or '?'}", "warn", "mapping_unverified"
    return f"Klar · Resolve {snap.version} · {_fps_text(snap.timeline_fps_raw)}", "ok", None


def environment_details(snap, env):
    prof = "verifisert" if get_profile(snap.version) else "ikke verifisert (skriving sperret)"
    wi = f"wavinfo {env['wavinfo_version']}" if env["wavinfo_path"] else "wavinfo mangler"
    lines = [f"Resolve {snap.version or '?'}: markørplassering {prof}.",
             f"FPS prosjekt/tidslinje: {snap.project_fps_raw}/{snap.timeline_fps_raw}",
             f"Python {env['python']} ({env['base_prefix']}), {wi}."]
    if not env["wavinfo_path"]:
        cmd, why = wavinfo_install_hint(env)
        lines += ["", reason_text("missing_wavinfo"), why]
        if cmd:
            lines += ["Kommando:", cmd]
    return "\n".join(lines)


# ---------------------------------------------------------------------------
# UI (UIManager)
# ---------------------------------------------------------------------------

_DIALOG_LOCK_KEY = "MarkerPull.DialogOpen"

TONE_HEX = {"ok": "#55c79b", "muted": "#8b8f99", "warn": "#e0a84e", "error": "#e8716d",
            "text": "#e4e6eb"}


def _rgba(hex_color):
    r, g, b = (int(hex_color[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
    return {"R": r, "G": g, "B": b, "A": 1}


TONE_RGBA = dict((k, _rgba(v)) for k, v in TONE_HEX.items())

CSS_WINDOW = "background-color: #16171b; color: #e4e6eb;"
CSS_TREE = """
QTreeView { background-color: #1e2025; color: #e4e6eb; border: 1px solid #2e3138;
            border-radius: 8px; padding: 4px; font-size: 13px; }
QTreeView::item { padding: 4px 2px; }
QTreeView::item:hover { background-color: #272a31; }
QTreeView::item:selected { background-color: #2b3a3a; color: #ffffff; }
QHeaderView { background-color: #1e2025; }
QHeaderView::section { background-color: #1e2025; color: #8b8f99; border: 0;
                       border-bottom: 1px solid #2e3138; padding: 5px 4px; }
"""
CSS_BUTTON = """
QPushButton { background-color: #2a2d34; color: #e4e6eb; border: 1px solid #3a3e47;
              border-radius: 8px; padding: 0 14px; min-height: 28px; font-size: 13px; }
QPushButton:hover { background-color: #343842; }
QPushButton:pressed { background-color: #202228; }
QPushButton:disabled { background-color: #1e2025; color: #5d616b; border-color: #2a2d34; }
"""
CSS_PRIMARY = """
QPushButton { background-color: #23806a; color: #ffffff; border: 1px solid #2f9d83;
              border-radius: 8px; padding: 0 20px; min-height: 34px; font-size: 14px; font-weight: 600; }
QPushButton:hover { background-color: #2a947b; }
QPushButton:pressed { background-color: #1b6655; }
QPushButton:disabled { background-color: #1e2025; color: #5d616b; border-color: #2a2d34; }
"""
CSS_DETAILS = ("background-color: #1e2025; color: #c3c6ce; border: 1px solid #2e3138; "
               "border-radius: 8px; padding: 6px; font-size: 12px;")
CSS_HEADING = "color: #ffffff; font-size: 16px; font-weight: 600;"
CSS_MUTED = "color: #8b8f99; font-size: 12px;"

INSTANCES_HINT = "Uten dette valget vises markørene bare på klipp du legger på tidslinjen etterpå."


def _tone_html(text, tone, dot=False):
    """Fargelagt tekst for Label. Navn fra prosjektet må aldri tolkes som HTML."""
    mark = "● " if dot else ""
    body = html.escape(text).replace("\n", "<br>")
    return f'<span style="color:{TONE_HEX[tone]}">{mark}{body}</span>'


def _build_window(ui, disp):
    right = {"AlignRight": True, "AlignVCenter": True}
    header = ui.HGroup({"Weight": 0, "Spacing": 10}, [
        ui.Label({"ID": "TitleLabel", "Text": "MarkerPull", "Weight": 0,
                  "StyleSheet": "color: #ffffff; font-size: 24px; font-weight: 600;"}),
        ui.Label({"ID": "ContextLabel", "Text": "", "Weight": 1, "StyleSheet": CSS_MUTED,
                  "Alignment": {"AlignLeft": True, "AlignVCenter": True}}),
        ui.Label({"ID": "EnvLabel", "Text": "", "Weight": 1, "Alignment": right}),
        ui.Button({"ID": "DetailsBtn", "Text": "Detaljer", "Weight": 0, "StyleSheet": CSS_BUTTON}),
    ])
    files = ui.VGroup({"Weight": 38, "Spacing": 8}, [
        ui.HGroup({"Weight": 0}, [
            ui.Label({"ID": "FilesHeader", "Text": "WAV-filer", "Weight": 1, "StyleSheet": CSS_HEADING}),
            ui.Label({"ID": "FilesCount", "Text": "", "Weight": 1, "StyleSheet": CSS_MUTED,
                      "Alignment": right}),
        ]),
        ui.Tree({"ID": "FileList", "Weight": 1, "RootIsDecorated": False, "UniformRowHeights": True,
                 "SortingEnabled": False, "StyleSheet": CSS_TREE, "MinimumSize": [280, 160],
                 "Events": {"ItemClicked": True}}),
        ui.HGroup({"Weight": 0, "Spacing": 8}, [
            ui.Button({"ID": "SelectAllBtn", "Text": "Fjern alle", "Weight": 1, "StyleSheet": CSS_BUTTON}),
            ui.Button({"ID": "RefreshBtn", "Text": "Oppdater", "Weight": 1, "StyleSheet": CSS_BUTTON,
                       "ToolTip": "Les tidslinjen på nytt og lag ny forhåndsvisning"}),
        ]),
    ])
    preview = ui.VGroup({"Weight": 62, "Spacing": 8}, [
        ui.HGroup({"Weight": 0}, [
            ui.Label({"ID": "PreviewHeader", "Text": "Forhåndsvisning", "Weight": 1,
                      "StyleSheet": CSS_HEADING}),
            ui.Label({"ID": "PreviewCount", "Text": "", "Weight": 1, "StyleSheet": CSS_MUTED,
                      "Alignment": right}),
        ]),
        ui.Tree({"ID": "PreviewList", "Weight": 1, "RootIsDecorated": True, "UniformRowHeights": True,
                 "SortingEnabled": False, "StyleSheet": CSS_TREE, "MinimumSize": [420, 160]}),
        ui.CheckBox({"ID": "InstancesChk", "Weight": 0,
                     "Text": "Også klipp som allerede ligger på tidslinjen"}),
        ui.Label({"ID": "InstancesHint", "Text": INSTANCES_HINT, "Weight": 0, "WordWrap": True,
                  "StyleSheet": CSS_MUTED}),
    ])
    footer = ui.HGroup({"Weight": 0, "Spacing": 12}, [
        ui.Label({"ID": "StatusText", "Text": "", "Weight": 1, "WordWrap": True,
                  "MinimumSize": [200, 40], "Alignment": {"AlignLeft": True, "AlignVCenter": True}}),
        ui.Button({"ID": "ImportBtn", "Text": "Importer", "Weight": 0, "StyleSheet": CSS_PRIMARY,
                   "MinimumSize": [200, 38]}),
    ])
    dlg = disp.AddWindow(
        {"WindowTitle": f"MarkerPull {MARKERPULL_VERSION}", "ID": "MarkerPullWin",
         "Geometry": [100, 100, 1000, 640], "StyleSheet": CSS_WINDOW, "Margin": 14},
        [ui.VGroup({"ID": "root", "Spacing": 12, "Weight": 1}, [
            header,
            ui.HGroup({"Weight": 1, "Spacing": 16}, [files, preview]),
            ui.TextEdit({"ID": "DetailsText", "Weight": 0, "ReadOnly": True, "Hidden": True,
                         "MinimumSize": [200, 130], "MaximumSize": [16777215, 130],
                         "StyleSheet": CSS_DETAILS, "Text": ""}),
            footer,
        ])],
    )
    itm = dlg.GetItems()

    def setup_tree(tree, headers, widths):
        tree.ColumnCount = len(headers)
        hdr = tree.NewItem()
        for i, h in enumerate(headers):
            hdr.Text[i] = h
        tree.SetHeaderItem(hdr)
        for i, w in enumerate(widths):
            tree.ColumnWidth[i] = w

    setup_tree(itm["FileList"], ["Valgt", "Fil", "Cues"], [62, 220, 50])
    setup_tree(itm["PreviewList"], ["Markør", "Tid", "Frame", "Status"], [250, 100, 70, 140])
    return dlg, itm


def run_ui(resolve, fu, bmd_mod):
    ui = fu.UIManager
    disp = bmd_mod.UIDispatcher(ui)
    cache = CueCache()
    env = runtime_report()
    state = {"busy": False, "redraw": False, "snap": None, "selected": set(), "plan": None,
             "files": [], "rows": [], "groups": [], "details": False, "problem": None, "report": ""}
    dlg, itm = _build_window(ui, disp)
    files_tree = itm["FileList"]
    preview_tree = itm["PreviewList"]

    # --- visning ---------------------------------------------------------

    def set_status(text, tone="muted"):
        itm["StatusText"].Text = _tone_html(text, tone)

    def set_actions_enabled(enabled):
        for key in ("RefreshBtn", "SelectAllBtn", "InstancesChk"):
            itm[key].Enabled = enabled
        plan = state["plan"]
        ready = bool(plan and not plan.consumed and plan.write_allowed)
        itm["ImportBtn"].Enabled = enabled and ready
        itm["ImportBtn"].Text = f"Importer {count_text(plan.pending_count())}" if ready else "Importer"

    def show_details(visible):
        if state["details"] != visible:
            state["details"] = visible
            itm["DetailsText"].Hidden = not visible
            itm["DetailsBtn"].Text = "Skjul detaljer" if visible else "Detaljer"
            dlg.RecalcLayout()

    def render_details():
        parts = [state["report"]] if state["report"] else []
        parts.append(environment_details(state["snap"], env))
        itm["DetailsText"].PlainText = "\n\n".join(parts)

    def render_header():
        snap = state["snap"]
        text = f"{snap.project_name}  ›  {snap.timeline_name}" if snap.ok else ""
        itm["ContextLabel"].Text = _tone_html(text, "muted")
        badge, tone, problem = environment_badge(snap, env)
        itm["EnvLabel"].Text = _tone_html(badge, tone, dot=True)
        render_details()
        # Åpnes av seg selv én gang per problem, så brukeren kan lukke panelet igjen.
        if problem != state["problem"]:
            state["problem"] = problem
            if problem in ("missing_wavinfo", "mapping_unverified"):
                show_details(True)

    def render_selection():
        """Tilstanden er fasit; Qt kan ha endret avkrysningen selv ved klikk."""
        for path, row in zip(state["files"], state["rows"]):
            row.CheckState[0] = "Checked" if path in state["selected"] else "Unchecked"
        total = len(state["files"])
        itm["FilesCount"].Text = f"{len(state['selected'])} av {total} valgt" if total else ""
        everything = bool(total) and state["selected"] == set(state["files"])
        itm["SelectAllBtn"].Text = "Fjern alle" if everything else "Velg alle"

    def render_files():
        files_tree.Clear()
        state["rows"] = []
        names = [os.path.basename(p) for p in state["files"]]
        for i, path in enumerate(state["files"]):
            row = files_tree.NewItem()
            row.Text[0] = str(i + 1)
            name = names[i]
            if names.count(name) > 1:
                name += f"  ({os.path.basename(os.path.dirname(path))})"
            row.Text[1] = name
            res = cache.get(path)
            row.Text[2] = res.summary()
            targets = state["snap"].targets_for(path)
            inst = sum(len(t.instances) for t in targets)
            row.ToolTip[1] = f"{path}\n{len(targets)} Media Pool-klipp, {inst} på tidslinjen"
            if not res.ok:
                tone = TONE_RGBA["muted" if res.status == "no_cues" else "error"]
                row.TextColor[1] = tone
                row.TextColor[2] = tone
                row.ToolTip[2] = reason_text(res.status, res.detail)
            files_tree.AddTopLevelItem(row)
            state["rows"].append(row)
        render_selection()

    def clear_preview():
        preview_tree.Clear()
        state["groups"] = []
        itm["PreviewCount"].Text = ""

    def build_group(group):
        """Lag radene for ett mål. Alle oppslag først, så skriving, så ett samlet AddChildren."""
        head = preview_tree.NewItem()
        lines = [(label, when, frame, "● " + status, 3, tone, detail)
                 for label, when, frame, status, tone, detail in group.rows]
        if group.note:
            lines.insert(0, (group.note, "", "", "", 0, group.tone, group.note))
        items = [preview_tree.NewItem() for _ in lines]
        proxies = [(it.Text, it.TextColor) for it in items]
        for item, (text, color), line in zip(items, proxies, lines):
            for i, value in enumerate(line[:4]):
                if value:
                    text[i] = value
            color[line[4]] = TONE_RGBA[line[5]]
            if line[6]:
                item.ToolTip[line[4]] = line[6]
        head.Text[0] = group.title
        head.Text[3] = group.status
        head.TextColor[3] = TONE_RGBA[group.tone]
        head.ToolTip[0] = group.tooltip
        if items:
            head.AddChildren(items)
        return head, items[0] if group.note else None

    def render_preview(plan):
        """Gjenbruk uendrede mål. Hvert UI-kall går til Resolve, så full ombygging er treg."""
        shown = state["groups"]  # [nøkkel, element, synlig] i samme rekkefølge som i treet
        wanted = []
        for group in preview_groups(plan):
            key = (group.title, group.status, group.tone, group.tooltip, group.note, tuple(group.rows))
            copies = sum(1 for k, _ in wanted if k[0] == key)
            wanted.append(((key, copies), group))
        keys = set(k for k, _ in wanted)
        for entry in shown:
            if entry[2] and entry[0] not in keys:
                entry[1].Hidden = True
                entry[2] = False
        position = 0
        for key, group in wanted:
            index = next((i for i, e in enumerate(shown) if e[0] == key), None)
            if index is None:
                head, note = build_group(group)
                preview_tree.InsertTopLevelItem(position, head)
                head.Expanded = True
                if note is not None:
                    note.FirstColumnSpanned = True
                shown.insert(position, [key, head, True])
                index = position
            elif not shown[index][2]:
                shown[index][1].Hidden = False
                shown[index][2] = True
            position = index + 1

    # --- arbeid ----------------------------------------------------------

    def make_preview():
        """Skrivefri. Bygger plan fra den ferske skanningen i state["snap"]."""
        plan = build_plan(state["snap"], cache, state["selected"], bool(itm["InstancesChk"].Checked))
        render_preview(plan)
        state["plan"] = plan
        text, tone = status_summary(plan)
        itm["PreviewCount"].Text = f"{plan.pending_count()} klare" if plan.write_allowed else ""
        set_status(text, tone)

    def busy(fn):
        def handler(ev):
            if state["busy"]:
                state["redraw"] = True
                return
            state["busy"] = True
            set_actions_enabled(False)
            try:
                fn(ev)
            except Exception as exc:
                state["plan"] = None
                clear_preview()
                set_status(f"Uventet feil: {type(exc).__name__}: {exc}", "error")
                print(f"[MarkerPull] Uventet feil: {exc!r}")
            finally:
                if state["redraw"]:
                    state["redraw"] = False
                    render_selection()
                state["busy"] = False
                set_actions_enabled(True)
        return handler

    def do_refresh(_ev=None):
        state["plan"] = None
        clear_preview()
        state["report"] = ""
        state["snap"] = snap = scan_context(resolve)
        old = state["files"]
        state["files"] = snap.files() if snap.ok else []
        if old != state["files"]:
            state["selected"] = set(state["files"])
        render_header()
        render_files()
        make_preview()

    def update_preview(_ev=None):
        """Ny forhåndsvisning etter endret utvalg, alltid fra en fersk skanning."""
        state["plan"] = None
        state["report"] = ""
        state["snap"] = snap = scan_context(resolve)
        render_header()
        if snap.files() != state["files"]:
            clear_preview()
            set_status("Tidslinjen er endret. Trykk Oppdater.", "warn")
            return
        make_preview()

    def on_file_clicked(ev):
        try:
            idx = int(str(ev["item"].Text[0])) - 1
        except (ValueError, KeyError, TypeError):
            idx = -1
        if not 0 <= idx < len(state["files"]):
            render_selection()
            state["plan"] = None
            set_status("Fant ikke filen i listen. Trykk Oppdater.", "warn")
            return
        state["selected"] ^= {state["files"][idx]}
        render_selection()
        update_preview()

    def do_select_all(_ev=None):
        everything = set(state["files"])
        state["selected"] = set() if state["selected"] == everything else everything
        render_selection()
        update_preview()

    def do_import(_ev=None):
        plan = state["plan"]
        state["plan"] = None  # ugyldiggjør før bruk; et køet klikk finner ingen plan
        if plan is None:
            set_status(reason_text("preview_used") + " Trykk Oppdater.", "warn")
            return
        report = execute_plan(plan, resolve)
        state["report"] = describe_report(report)
        render_details()
        if report.refused:
            clear_preview()
            set_status(state["report"] + " Trykk Oppdater.", "warn")
            return
        render_preview(plan)  # viser utfallet per markør
        totals = report.totals()
        trouble = bool(report.aborted or totals["rejected"] or totals["uncertain"] or totals["unprocessed"])
        set_status(state["report"].split("\n")[0] + "\nTrykk Oppdater før en ny import.",
                   "warn" if trouble else "ok")
        itm["PreviewCount"].Text = f"{totals['created']} opprettet"
        if trouble:
            show_details(True)

    dlg.On.MarkerPullWin.Close = lambda ev: disp.ExitLoop()
    dlg.On.RefreshBtn.Clicked = busy(do_refresh)
    dlg.On.SelectAllBtn.Clicked = busy(do_select_all)
    dlg.On.ImportBtn.Clicked = busy(do_import)
    dlg.On.InstancesChk.Clicked = busy(update_preview)
    dlg.On.FileList.ItemClicked = busy(on_file_clicked)
    dlg.On.DetailsBtn.Clicked = lambda ev: show_details(not state["details"])

    busy(do_refresh)(None)
    dlg.RecalcLayout()
    dlg.Show()
    disp.RunLoop()
    dlg.Hide()


def show_message(fu, bmd_mod, message, title="MarkerPull", ask=False):
    ui = fu.UIManager
    disp = bmd_mod.UIDispatcher(ui)
    answer = {"ok": False}
    buttons = [ui.Button({"ID": "OkBtn", "Text": "Åpne likevel" if ask else "OK", "Weight": 0,
                          "StyleSheet": CSS_BUTTON})]
    if ask:
        buttons.insert(0, ui.Button({"ID": "CancelBtn", "Text": "Avbryt", "Weight": 0,
                                      "StyleSheet": CSS_BUTTON}))
    dlg = disp.AddWindow(
        {"WindowTitle": title, "ID": "MsgWin", "Geometry": [120, 120, 440, 140],
         "StyleSheet": CSS_WINDOW, "Margin": 14},
        [ui.VGroup({"Spacing": 8}, [
            ui.Label({"Text": message, "WordWrap": True}),
            ui.HGroup({"Weight": 0}, buttons),
        ])],
    )

    def ok(_ev):
        answer["ok"] = True
        disp.ExitLoop()

    dlg.On.MsgWin.Close = lambda ev: disp.ExitLoop()
    dlg.On.OkBtn.Clicked = ok
    if ask:
        dlg.On.CancelBtn.Clicked = lambda ev: disp.ExitLoop()
    dlg.Show()
    disp.RunLoop()
    dlg.Hide()
    return answer["ok"]


def run_in_resolve(fu, bmd_mod, resolve=None):
    print(f"[MarkerPull] {MARKERPULL_VERSION} runtime: {runtime_report()}")
    if resolve is None:
        try:
            resolve = bmd_mod.scriptapp("Resolve")
        except Exception:
            resolve = None
    if not resolve:
        show_message(fu, bmd_mod, reason_text("no_resolve"), "MarkerPull: feil")
        return
    # Sperre mot samtidige dialoger der verten tillater det (Fusion GetData/SetData).
    lock_ok, existing = _call(fu, "GetData", _DIALOG_LOCK_KEY)
    if lock_ok and existing:
        if not show_message(fu, bmd_mod,
                            "Et annet MarkerPull-vindu ser ut til å være åpent. "
                            "Hvis det ble lukket uventet kan du åpne likevel.",
                            "MarkerPull", ask=True):
            return
    _call(fu, "SetData", _DIALOG_LOCK_KEY, str(time.time()))
    try:
        run_ui(resolve, fu, bmd_mod)
    finally:
        _call(fu, "SetData", _DIALOG_LOCK_KEY, None)


# ---------------------------------------------------------------------------
# CLI (skrivefri diagnostikk)
# ---------------------------------------------------------------------------

def _print_wav(path, cache):
    res = cache.get(path)
    print(f"  - {os.path.basename(path)}  ({path})  status={res.status}"
          + (f"  {res.detail}" if res.detail else ""))
    for c in res.cues:
        print(f"      cue id={c.cue_id} off={c.sample_offset} sr={c.sample_rate} "
              f"t={format_seconds(c.sample_offset, c.sample_rate)} label={c.label!r} ({c.label_source})")


def cli_main(argv):
    print(f"[MarkerPull] {MARKERPULL_VERSION} runtime: {runtime_report()}")
    cache = CueCache()
    if argv and argv[0] == "--read-wav":
        for path in argv[1:]:
            _print_wav(path, cache)
        return 0
    if argv and argv[0] not in ("--diagnose",):
        print("Bruk: MarkerPull.py [--diagnose | --read-wav FIL ...]")
        return 2
    try:
        import DaVinciResolveScript as dvr_script
        resolve = dvr_script.scriptapp("Resolve")
    except ImportError:
        resolve = None
    snap = scan_context(resolve)
    print("[MarkerPull] " + describe_context(snap))
    print(f"[MarkerPull] Resolve {snap.product} {snap.version}; profil: "
          f"{'verifisert' if get_profile(snap.version) else 'ikke verifisert'}")
    if not snap.ok:
        return 1
    for path in snap.files():
        _print_wav(path, cache)
    plan = build_plan(snap, cache, set(snap.files()), include_instances=True)
    for row in plan_rows(plan):
        print("    " + " | ".join(row))
    print("[MarkerPull] Diagnostikk er skrivefri. Ingen markører er endret.")
    return 0


# ---------------------------------------------------------------------------
# Inngangspunkt
# ---------------------------------------------------------------------------
# Utility-menyen kjører filen med injiserte globale navn. Ved import fra tester
# finnes de ikke i modulens globals, og ingenting kjøres.

_g = globals()
if _g.get("fusion") is not None or _g.get("fu") is not None:
    _fu = _g.get("fusion") or _g.get("fu")
    try:
        run_in_resolve(_fu, _g.get("bmd"), _g.get("resolve"))
    except Exception as _exc:
        print(f"[MarkerPull] FEIL: {_exc!r}")
        try:
            show_message(_fu, _g.get("bmd"), f"Uventet feil: {_exc}", "MarkerPull: feil")
        except Exception:
            pass
elif __name__ == "__main__":
    sys.exit(cli_main(sys.argv[1:]))
]=]

-- ---- Plattform ----

local function detect_os()
    if jit and jit.os then return jit.os end
    if package.config:sub(1, 1) == "\\" then return "Windows" end
    return "OSX"
end
M.OS = detect_os()
M.is_windows = (M.OS == "Windows")
M.SEP = M.is_windows and "\\" or "/"

-- ---- Hash (må være identisk med payload_hash i build_setup.py) ----

function M.hash(s)
    local h1, h2 = 0, 0
    local m1, m2 = 2147483629, 2147483587
    local byte = string.byte
    for i = 1, #s do
        local b = byte(s, i)
        h1 = (h1 * 31 + b) % m1
        h2 = (h2 * 131 + b) % m2
    end
    return string.format("%08x%08x", h1, h2)
end

-- ---- Filsystem (kan byttes ut i tester) ----

M.fs = {}

function M.fs.read(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local data = f:read("*a")
    f:close()
    return data
end

function M.fs.write(path, data)
    local f, err = io.open(path, "wb")
    if not f then return false, err end
    local ok, werr = f:write(data)
    local cok, cerr = f:close()
    if not ok then return false, werr end
    if cok == false then return false, cerr end
    return true
end

function M.fs.exists(path)
    local f = io.open(path, "rb")
    if f then f:close(); return true end
    return false
end

function M.fs.dir_exists(path)
    if bmd and bmd.direxists then return bmd.direxists(path) and true or false end
    return M.fs.exists(path .. M.SEP .. ".")
end

function M.fs.create_dir(path)
    if bmd and bmd.createdir then
        bmd.createdir(path)
        return M.fs.dir_exists(path)
    end
    return false
end

-- Sett filmodus 0644 uavhengig av prosessens umask (Resolve/fuscript kan kjøre med
-- umask 0, som ellers gir verdensskrivbare filer i Scripts-menyen). Bruker LuaJIT FFI,
-- ingen shell-kommandoer. Returnerer true ved suksess eller når det ikke er relevant
-- (Windows), false ved feil eller når FFI mangler.
local chmod_fn = nil
function M.fs.set_mode(path)
    if M.is_windows then return true end
    if chmod_fn == nil then
        chmod_fn = false
        local okf, ffi = pcall(require, "ffi")
        if okf and ffi then
            local mode_t = (M.OS == "OSX") and "uint16_t" or "uint32_t"
            pcall(ffi.cdef, "int chmod(const char *path, " .. mode_t .. " mode);")
            local okc, fn = pcall(function() return ffi.C.chmod end)
            if okc and fn then chmod_fn = fn end
        end
    end
    if not chmod_fn then return false end
    local okc, rc = pcall(chmod_fn, path, 420) -- 420 = 0644
    return okc and rc == 0
end

function M.fs.rename(a, b) return os.rename(a, b) end
function M.fs.remove(p) return os.remove(p) end

-- ---- Stier ----

local function strip_trailing(p)
    return (p:gsub("[/\\]+$", ""))
end

function M.normalize(p)
    p = strip_trailing(p)
    if M.is_windows then
        p = p:gsub("/", "\\"):lower()
    end
    return p
end

function M.expected_dir(env)
    env = env or os.getenv
    if M.is_windows then
        local appdata = env("APPDATA")
        if not appdata or appdata == "" then return nil end
        return strip_trailing(appdata) .. "\\Blackmagic Design\\DaVinci Resolve\\Support\\Fusion\\Scripts\\Utility"
    end
    local home = env("HOME")
    if not home or home == "" then return nil end
    home = strip_trailing(home)
    if M.OS == "Linux" then
        return home .. "/.local/share/DaVinciResolve/Fusion/Scripts/Utility"
    end
    return home .. "/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility"
end

-- Løs og valider Utility-mappen. Returnerer (dir, nil) eller (nil, feilmelding).
function M.resolve_install_dir(mapped, expected)
    if not expected then
        return nil, "Fant ikke brukerens hjemmemappe (HOME/APPDATA mangler)."
    end
    if not mapped or mapped == "" then
        return nil, "Fusion kunne ikke slå opp Scripts:Utility.\nForventet mappe:\n" .. expected
    end
    if mapped:find("[%c]") then
        return nil, "Utility-stien inneholder kontrolltegn og avvises."
    end
    if mapped:find(";") then
        return nil, "Scripts:Utility peker på flere mapper:\n" .. mapped
            .. "\n\nInstaller manuelt til:\n" .. expected
    end
    if M.normalize(mapped) ~= M.normalize(expected) then
        return nil, "Scripts:Utility peker ikke på brukerens godkjente plassering.\n\nFusion: "
            .. mapped .. "\nForventet: " .. expected
    end
    return strip_trailing(mapped), nil
end

-- Backup-mappe: tre nivåer over Utility (…/Fusion/Scripts/Utility -> …/MarkerPull Backups).
function M.backup_dir_for(install_dir)
    local parts = {}
    for part in install_dir:gmatch("[^/\\]+") do parts[#parts + 1] = part end
    local n = #parts
    if n < 4 then return nil end
    local tail = (parts[n - 2] .. "/" .. parts[n - 1] .. "/" .. parts[n]):lower()
    if tail ~= "fusion/scripts/utility" then return nil end
    local base = install_dir
    for _ = 1, 3 do base = base:gsub("[/\\][^/\\]+$", "") end
    return base .. M.SEP .. M.BACKUP_DIR_NAME
end

-- ---- Installasjon ----

-- Klassifiser eksisterende fil: "absent" | "current" | "known" | "unknown"
function M.classify(data)
    if data == nil then return "absent", nil end
    local h = M.hash(data)
    if h == M.PAYLOAD_HASH then return "current", h end
    if M.KNOWN_HASHES[h] then return "known", h end
    return "unknown", h
end

local function make_backup(install_dir, data, h)
    local bdir = M.backup_dir_for(install_dir)
    if not bdir then return nil, "Kunne ikke utlede backup-mappe utenfor Scripts." end
    if not M.fs.dir_exists(bdir) and not M.fs.create_dir(bdir) then
        return nil, "Kunne ikke opprette backup-mappe:\n" .. bdir
    end
    local stamp = os.date("%Y%m%d-%H%M%S")
    local base = bdir .. M.SEP .. M.SCRIPT_NAME .. "." .. stamp .. "." .. h
    local path = base .. ".bak"
    local i = 1
    while M.fs.exists(path) do
        i = i + 1
        path = base .. "-" .. i .. ".bak"
    end
    local ok, err = M.fs.write(path, data)
    if not ok then return nil, "Backup kunne ikke skrives:\n" .. path .. "\n" .. tostring(err) end
    if M.fs.read(path) ~= data then
        M.fs.remove(path)
        return nil, "Backup ble ikke byteidentisk:\n" .. path
    end
    local mode_ok = M.fs.set_mode(path)
    return path, nil, mode_ok
end

-- Returnerer resultat-tabell: { status = ..., dest = ..., backup = ..., message = ... }
-- status: installed | upgraded | unchanged | refused | failed
function M.install(install_dir)
    local r = { dest = install_dir .. M.SEP .. M.SCRIPT_NAME }
    if not M.fs.dir_exists(install_dir) and not M.fs.create_dir(install_dir) then
        r.status = "failed"
        r.message = "Kunne ikke opprette Utility-mappen:\n" .. install_dir
        return r
    end
    local existing = M.fs.read(r.dest)
    local kind, h = M.classify(existing)
    r.previous = kind
    if kind == "current" then
        r.status = "unchanged"
        r.message = "Den installerte filen er identisk."
        return r
    end
    if kind == "unknown" then
        r.status = "refused"
        r.message = "Det finnes allerede en " .. M.SCRIPT_NAME .. " som ikke er en kjent, uendret "
            .. "MarkerPull-versjon:\n" .. r.dest .. "\n\nFilen er ikke endret. Flytt den manuelt "
            .. "hvis du vil installere denne versjonen."
        return r
    end
    if kind == "known" then
        local bpath, berr, bmode = make_backup(install_dir, existing, h)
        if not bpath then
            r.status = "failed"
            r.message = berr .. "\n\nForrige installasjon er ikke endret."
            return r
        end
        r.backup = bpath
        if not bmode then
            r.mode_warning = "Kunne ikke sette filrettigheter 644 på backup:\n" .. bpath
        end
    end
    -- Stage og kontroller før erstatning
    local staging = r.dest .. ".markerpull-staging"
    M.fs.remove(staging)
    local ok, err = M.fs.write(staging, M.PAYLOAD)
    if not ok or M.fs.read(staging) ~= M.PAYLOAD then
        M.fs.remove(staging)
        r.status = "failed"
        r.message = "Kunne ikke skrive og kontrollere midlertidig fil:\n" .. staging .. "\n"
            .. tostring(err or "innhold avvek") .. "\n\nForrige installasjon er ikke endret."
        return r
    end
    if not M.fs.set_mode(staging) then
        local w = "Kunne ikke sette filrettigheter 644 på:\n" .. r.dest
            .. "\nKontroller rettighetene manuelt (filen kan være skrivbar for andre brukere)."
        r.mode_warning = r.mode_warning and (r.mode_warning .. "\n" .. w) or w
    end
    local renamed = M.fs.rename(staging, r.dest)
    if not renamed and existing ~= nil and M.is_windows then
        -- Windows erstatter ikke eksisterende fil ved rename. Backup finnes allerede.
        if M.fs.read(r.dest) == existing and M.fs.remove(r.dest) then
            renamed = M.fs.rename(staging, r.dest)
            if not renamed then
                M.fs.write(r.dest, existing)
            end
        end
    end
    if not renamed then
        M.fs.remove(staging)
        r.status = "failed"
        local restored = (existing == nil) or (M.fs.read(r.dest) == existing)
        r.message = "Kunne ikke erstatte " .. r.dest .. "."
            .. (restored and "\nForrige installasjon er uendret." or
                ("\nForrige installasjon må gjenopprettes fra backup:\n" .. tostring(r.backup)))
        return r
    end
    if M.fs.read(r.dest) ~= M.PAYLOAD then
        r.status = "failed"
        r.message = "Installert fil avviker fra payload. Gjenopprett fra backup:\n" .. tostring(r.backup)
        return r
    end
    r.status = (kind == "known") and "upgraded" or "installed"
    return r
end

-- Avinstaller kun en kjent, uendret MarkerPull-fil. Backups beholdes.
function M.uninstall(install_dir)
    local dest = install_dir .. M.SEP .. M.SCRIPT_NAME
    local data = M.fs.read(dest)
    local kind = M.classify(data)
    if kind == "absent" then return false, "Ingen " .. M.SCRIPT_NAME .. " funnet i:\n" .. install_dir end
    if kind == "unknown" then
        return false, M.SCRIPT_NAME .. " er endret eller ukjent og fjernes ikke:\n" .. dest
    end
    local ok, err = M.fs.remove(dest)
    if not ok then return false, "Fjerning feilet:\n" .. dest .. "\n" .. tostring(err) end
    return true, "MarkerPull (" .. M.VARIANT .. ") er fjernet fra Utility-mappen. Backups er beholdt."
end

-- Teksten som vises etter et installasjonsforsøk.
function M.describe(result, install_dir)
    local name = "MarkerPull " .. M.VERSION .. " (" .. M.VARIANT .. ")"
    local status_lines = {
        installed = name .. " er kopiert.",
        upgraded = "MarkerPull (" .. M.VARIANT .. ") er oppgradert til " .. M.VERSION .. ".",
        unchanged = name .. " var allerede installert.",
        refused = "Installasjon avbrutt. Ingenting er endret.",
        failed = "Installasjon feilet.",
    }
    local msg = status_lines[result.status] or result.status
    if result.message then msg = msg .. "\n\n" .. result.message end
    if result.status == "refused" or result.status == "failed" then return msg end
    msg = msg .. "\n\nFil: " .. result.dest
    if result.backup then msg = msg .. "\nBackup av forrige versjon: " .. result.backup end
    if result.mode_warning then msg = msg .. "\n\nAdvarsel: " .. result.mode_warning end
    msg = msg .. "\n\nÅpne: Workspace > Scripts > Utility > " .. M.MENU_NAME
        .. " (start Resolve på nytt om den mangler).\n" .. M.RUNTIME_TEXT
    if M.fs.exists(install_dir .. M.SEP .. M.OTHER_SCRIPT_NAME) then
        msg = msg .. "\n\n" .. M.OTHER_VARIANT .. "-versjonen er også installert og er ikke endret. Den heter "
            .. M.OTHER_MENU_NAME .. " i menyen. De to kjenner igjen hverandres markører."
    end
    return msg
end

-- Testmodus (kun funksjonene returneres, ingen UI/skriving): brukes av tests/lua.
if MARKERPULL_SETUP_TEST or os.getenv("MARKERPULL_SETUP_TEST") == "1" then
    do return M end
end

-- ---- Kjøring i Resolve ----

local fusion_obj = fu or fusion
if not fusion_obj or not bmd then
    print("MarkerPull Setup må kjøres fra Fusion-konsollen i DaVinci Resolve. Ingenting er endret.")
    do return end
end
local mapped = nil
if fusion_obj then
    local okm, val = pcall(function() return fusion_obj:MapPath("Scripts:Utility") end)
    if okm then mapped = val end
end
local install_dir, path_err = M.resolve_install_dir(mapped, M.expected_dir())
local result
if install_dir then
    result = M.install(install_dir)
else
    result = { status = "refused", message = path_err }
end

local msg = M.describe(result, install_dir)

local ui = fusion_obj.UIManager
local disp = bmd.UIDispatcher(ui)
local can_uninstall = install_dir ~= nil and (result.status ~= "refused" and result.status ~= "failed")
local btn_row = {}
if can_uninstall then
    table.insert(btn_row, ui:Button({ ID = "UninstallBtn", Text = "Avinstaller…", Weight = 0 }))
end
table.insert(btn_row, ui:Button({ ID = "OkBtn", Text = "OK", Weight = 0 }))

local dlg = disp:AddWindow(
    { WindowTitle = "MarkerPull Setup (" .. M.VARIANT .. ")", ID = "SetupWin", Geometry = { 200, 200, 640, 420 } },
    {
        ui:VGroup({ Spacing = 10, Weight = 1 }, {
            ui:Label({ ID = "Msg", Text = msg, Weight = 1, WordWrap = true }),
            ui:HGroup({ Spacing = 6, Weight = 0 }, btn_row),
        }),
    }
)
local itm = dlg:GetItems()
local confirm_pending = false

function dlg.On.SetupWin.Close(ev) disp:ExitLoop() end
function dlg.On.OkBtn.Clicked(ev) disp:ExitLoop() end

if can_uninstall then
    function dlg.On.UninstallBtn.Clicked(ev)
        if not confirm_pending then
            confirm_pending = true
            itm.Msg.Text = "Fjerne " .. M.SCRIPT_NAME .. " fra\n" .. install_dir
                .. "?\n\nKlikk «Bekreft avinstallasjon» for å fortsette. Backups og eksisterende "
                .. "markører i Resolve berøres ikke."
            itm.UninstallBtn.Text = "Bekreft avinstallasjon"
            return
        end
        local ok, text = M.uninstall(install_dir)
        itm.Msg.Text = text
        itm.UninstallBtn.Enabled = false
    end
end

dlg:Show()
disp:RunLoop()
dlg:Hide()
