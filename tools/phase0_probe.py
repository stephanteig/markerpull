"""MarkerPull Fase 0-probe. Kjøres fra Workspace -> Scripts -> Utility i et ISOLERT testmiljø.

Kopier filen manuelt til Utility-mappen i et testoppsett (ikke via installereren).

* Alltid: skrivefri logg av Resolve-versjon, Python-runtime, wavinfo og målgeometri
  for alle WAV-klipp i aktiv tidslinje (ID-er, FPS-kilder, start, trim, speed, markører).
* Kun når prosjektnavnet starter med «MarkerPull_TEST_» og du bekrefter i dialogen:
  skriver testmarkører etter flere hypoteser og leser dem tilbake (retur, frame,
  customData). Fargekoder:
    Green  = Media Pool, prosjekt-FPS          Yellow = Media Pool, klipp-FPS
    Red    = forekomst, klipprelativ (dagens)  Purple = forekomst, absolutt (d9f8b73)
  Sammenlign deretter visuelt mot klikkene i test-WAV-en (tools/make_test_wav.py).

Rapporten skrives som JSON til systemets tempmappe; stien skrives i konsollen.
Proben sletter aldri markører. Forkast duplikatprosjektet etter måling.
"""

import json
import os
import sys
import tempfile
import time
from fractions import Fraction

TEST_PREFIX = "MarkerPull_TEST_"
PROBE_TAG = "markerpull-probe/1"


def safe(obj, method, *args):
    try:
        fn = getattr(obj, method)
    except Exception as exc:
        return {"error": f"mangler: {exc}"}
    try:
        return fn(*args)
    except Exception as exc:
        return {"error": repr(exc)}


def jsonable(v):
    if isinstance(v, (str, int, float, bool)) or v is None:
        return v
    if isinstance(v, dict):
        return dict((str(k), jsonable(x)) for k, x in v.items())
    if isinstance(v, (list, tuple)):
        return [jsonable(x) for x in v]
    return repr(v)


def runtime():
    info = {"python": sys.version, "executable": sys.executable, "prefix": sys.prefix,
            "base_prefix": getattr(sys, "base_prefix", None), "platform": sys.platform,
            "path": list(sys.path)}
    try:
        import site
        info["user_site"] = site.getusersitepackages()
        info["enable_user_site"] = site.ENABLE_USER_SITE
    except Exception as exc:
        info["user_site"] = repr(exc)
    try:
        import wavinfo
        info["wavinfo_file"] = wavinfo.__file__
        try:
            from importlib import metadata
            info["wavinfo_version"] = metadata.version("wavinfo")
        except Exception as exc:
            info["wavinfo_version"] = repr(exc)
    except Exception as exc:
        info["wavinfo_import_error"] = repr(exc)
    return info


def read_cues(path):
    try:
        from wavinfo import WavInfoReader
        r = WavInfoReader(path)
        sr = r.fmt.sample_rate
        labels = dict((l.name, l.text) for l in (r.cues.labels if r.cues else []))
        return sr, [(c.name, c.sample_offset, labels.get(c.name, "")) for c in (r.cues.cues if r.cues else [])]
    except Exception as exc:
        return None, repr(exc)


def fps_of(raw):
    try:
        v = float(str(raw).replace("DF", "").strip())
    except Exception:
        return None
    for num, den in ((24000, 1001), (30000, 1001), (60000, 1001)):
        if abs(v - num / den) < 5e-4:
            return Fraction(num, den)
    if abs(v - round(v)) < 1e-6 and v > 0:
        return Fraction(int(round(v)))
    return None


def frame(offset, sr, fps):
    return int(round(Fraction(offset) * fps / sr))


def measure(resolve, write):
    report = {"time": time.strftime("%Y-%m-%d %H:%M:%S"), "runtime": runtime(),
              "product": safe(resolve, "GetProductName"), "version": safe(resolve, "GetVersionString"),
              "write_mode": write, "targets": []}
    project = resolve.GetProjectManager().GetCurrentProject()
    timeline = project.GetCurrentTimeline() if project else None
    if not project or not timeline:
        report["error"] = "mangler prosjekt eller tidslinje"
        return report
    report["project"] = {"name": safe(project, "GetName"), "id": safe(project, "GetUniqueId"),
                         "timelineFrameRate": safe(project, "GetSetting", "timelineFrameRate")}
    report["timeline"] = {"name": safe(timeline, "GetName"), "id": safe(timeline, "GetUniqueId"),
                          "timelineFrameRate": safe(timeline, "GetSetting", "timelineFrameRate"),
                          "start": safe(timeline, "GetStartFrame"),
                          "startTimecode": safe(timeline, "GetStartTimecode")}
    pfps = fps_of(report["project"]["timelineFrameRate"])
    tfps = fps_of(report["timeline"]["timelineFrameRate"])
    seen_mpi = set()
    for track in range(1, (safe(timeline, "GetTrackCount", "audio") or 0) + 1):
        for item in safe(timeline, "GetItemListInTrack", "audio", track) or []:
            mpi = safe(item, "GetMediaPoolItem")
            path = safe(mpi, "GetClipProperty", "File Path") if mpi else None
            if not isinstance(path, str) or not path.lower().endswith(".wav"):
                continue
            sr, cues = read_cues(path)
            entry = {"track": track, "path": path,
                     "mpi_id": safe(mpi, "GetUniqueId"), "mpi_media_id": safe(mpi, "GetMediaId"),
                     "clip_fps": safe(mpi, "GetClipProperty", "FPS"),
                     "clip_frames": safe(mpi, "GetClipProperty", "Frames"),
                     "clip_duration": safe(mpi, "GetClipProperty", "Duration"),
                     "item_id": safe(item, "GetUniqueId"),
                     "start": safe(item, "GetStart"), "end": safe(item, "GetEnd"),
                     "start_sub": safe(item, "GetStart", True),
                     "duration": safe(item, "GetDuration"),
                     "left_offset": safe(item, "GetLeftOffset"),
                     "left_offset_sub": safe(item, "GetLeftOffset", True),
                     "right_offset": safe(item, "GetRightOffset"),
                     "source_start_frame": safe(item, "GetSourceStartFrame"),
                     "source_end_frame": safe(item, "GetSourceEndFrame"),
                     "source_start_time": safe(item, "GetSourceStartTime"),
                     "speed": safe(item, "GetProperty", "Speed"),
                     "sample_rate": sr, "cues": cues,
                     "mpi_markers_before": safe(mpi, "GetMarkers"),
                     "item_markers_before": safe(item, "GetMarkers"),
                     "writes": []}
            if write and sr and isinstance(cues, list):
                cfps = fps_of(entry["clip_fps"])
                first_mpi = entry["mpi_id"] not in seen_mpi
                seen_mpi.add(entry["mpi_id"])
                for cid, off, label in cues:
                    plans = []
                    if first_mpi and pfps:
                        plans.append((mpi, "mpi", "project", frame(off, sr, pfps), "Green"))
                    if first_mpi and cfps and cfps != pfps:
                        plans.append((mpi, "mpi", "clip", frame(off, sr, cfps), "Yellow"))
                    left = entry["left_offset"] if isinstance(entry["left_offset"], (int, float)) else None
                    if tfps and left is not None:
                        rel = frame(off, sr, tfps) - int(left)
                        plans.append((item, "item", "clip_relative", rel, "Red"))
                        start = entry["start"] if isinstance(entry["start"], (int, float)) else None
                        if start is not None:
                            plans.append((item, "item", "absolute", int(start) + rel, "Purple"))
                    for obj, kind, hyp, fr, color in plans:
                        tag = f"{PROBE_TAG};cue={cid};off={off};hyp={hyp}"
                        ret = safe(obj, "AddMarker", fr, color, f"{hyp}:{label or cid}",
                                   "MarkerPull probe", 1, tag)
                        entry["writes"].append({"kind": kind, "hyp": hyp, "cue": cid, "offset": off,
                                                "frame": fr, "return": ret,
                                                "custom_back": safe(obj, "GetMarkerCustomData", fr),
                                                "by_custom": safe(obj, "GetMarkerByCustomData", tag)})
                entry["mpi_markers_after"] = safe(mpi, "GetMarkers")
                entry["item_markers_after"] = safe(item, "GetMarkers")
            report["targets"].append(entry)
    return report


def confirm(fu_obj, bmd_obj, text):
    ui = fu_obj.UIManager
    disp = bmd_obj.UIDispatcher(ui)
    ans = {"ok": False}
    dlg = disp.AddWindow({"WindowTitle": "MarkerPull Fase 0", "ID": "ProbeWin",
                          "Geometry": [150, 150, 460, 160]},
                         [ui.VGroup([ui.Label({"Text": text, "WordWrap": True}),
                                     ui.HGroup({"Weight": 0}, [
                                         ui.Button({"ID": "No", "Text": "Bare les"}),
                                         ui.Button({"ID": "Yes", "Text": "Skriv testmarkører"})])])])

    def yes(ev):
        ans["ok"] = True
        disp.ExitLoop()

    dlg.On.ProbeWin.Close = lambda ev: disp.ExitLoop()
    dlg.On.No.Clicked = lambda ev: disp.ExitLoop()
    dlg.On.Yes.Clicked = yes
    dlg.Show()
    disp.RunLoop()
    dlg.Hide()
    return ans["ok"]


def main():
    g = globals()
    fu_obj = g.get("fusion") or g.get("fu")
    bmd_obj = g.get("bmd")
    resolve = g.get("resolve") or (bmd_obj.scriptapp("Resolve") if bmd_obj else None)
    if resolve is None:
        import DaVinciResolveScript as dvr
        resolve = dvr.scriptapp("Resolve")
    project = resolve.GetProjectManager().GetCurrentProject()
    name = project.GetName() if project else ""
    write = False
    if name.startswith(TEST_PREFIX) and fu_obj and bmd_obj:
        write = confirm(fu_obj, bmd_obj,
                        f"Prosjektet «{name}» er merket som testprosjekt. Skrive testmarkører "
                        "etter alle hypoteser på WAV-klippene i aktiv tidslinje?")
    report = measure(resolve, write)
    out = os.path.join(tempfile.gettempdir(), f"MarkerPull-phase0-{int(time.time())}.json")
    with open(out, "w", encoding="utf-8") as f:
        json.dump(jsonable(report), f, ensure_ascii=False, indent=1)
    print(json.dumps(jsonable({k: report.get(k) for k in ("product", "version", "runtime")}),
                     ensure_ascii=False, indent=1))
    print(f"[MarkerPull Fase 0] Rapport: {out}  (skrivemodus: {write})")


main()
