#!/usr/bin/env python3
"""Åpner det ekte MarkerPull-vinduet med oppdiktede data.

Krever at Resolve kjører, men leser og endrer ingen prosjekter: vinduet får en
mock av Resolve-API-et (tests/fakeresolve.py), og «Importer» skriver bare i minnet.

    python3 tools/ui_preview.py [klar | blandet | sperret | wavinfo | tom | mange]
        [--check]   # mål layout, kjør gjennom handlingene og lukk vinduet selv
"""

import os
import shutil
import sys
import tempfile
import time

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, REPO)
from tests import fakeresolve as fr  # noqa: E402
from tests._load import mp  # noqa: E402

MODULES = {
    "darwin": "/Library/Application Support/Blackmagic Design/DaVinci Resolve/Developer/Scripting/Modules",
    "win32": os.path.join(os.environ.get("PROGRAMDATA", ""), "Blackmagic Design", "DaVinci Resolve",
                          "Support", "Developer", "Scripting", "Modules"),
}
SCENARIOS = ("klar", "blandet", "sperret", "wavinfo", "tom", "mange")
VERSION = "21.2.0.6"
RATE = 48000


def cues(seconds, prefix="Kapittel"):
    return [mp.Cue(i + 1, int(s * RATE), RATE, f"{prefix} {i + 1}", "labl", i)
            for i, s in enumerate(seconds)]


def build_world(scenario, tmp):
    data = {}

    def wav(name, points):
        path = os.path.join(tmp, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(b"mock")
        data[path] = points
        return path

    def reader(path):
        if scenario == "wavinfo":
            return mp.WavReadResult("missing_wavinfo", path)
        points = data[path]
        sid = mp.compute_source_id(RATE, 1, 24, RATE * 3600, [(c.cue_id, c.sample_offset) for c in points])
        return mp.WavReadResult("ok" if points else "no_cues", path, points, source_id=sid,
                                frame_count=RATE * 3600)

    items = []

    def clip(name, points, **kw):
        items.append(fr.FakeMediaPoolItem(f"MPI-{len(items)}", wav(name, points), **kw))

    if scenario == "mange":
        for n in range(12):
            clip(f"opptak_{n + 1:02d}.wav", cues([5 + 20 * i for i in range(25)]))
    elif scenario != "tom":
        clip("Intervju vert.wav", cues([4.12, 70, 185.5, 301.2], "Tema"))
        clip("Intervju gjest.wav", cues([12, 95.4, 240]))
        clip("Romtone.wav", [])
    if scenario == "blandet":
        items[0].markers = {103: {"color": "Red", "name": "Egen markør", "customData": ""}}
        clip("kort/Et veldig langt filnavn fra en opptaker som ikke får plass i kolonnen.wav",
             cues([1, 1.001, 5000]))
        clip("ukjent/Intervju vert.wav", cues([3]), fps="")
    clips = [fr.FakeTimelineItem(f"TI-{i}", m, duration=90000) for i, m in enumerate(items)]
    timeline = fr.FakeTimeline("TL-1", name="Episode 1", tracks=[clips])
    project = fr.FakeProject("PRJ-1", name="Eksempelprosjekt", timeline=timeline)
    return fr.FakeResolve(project, "99.0.0.1" if scenario == "sperret" else VERSION), reader


class CheckDispatcher(object):
    """Skyver inn en kontrollrutine i stedet for å vente på brukeren."""

    def __init__(self, disp, routine):
        self._disp = disp
        self._routine = routine
        self._dlg = None

    def AddWindow(self, *args):
        self._dlg = self._disp.AddWindow(*args)
        return self._dlg

    def RunLoop(self):
        self._routine(self._disp, self._dlg)

    def ExitLoop(self):
        self._disp.ExitLoop()


def check(disp, dlg):
    itm = dlg.GetItems()
    print("vindu", dlg.Geometry)
    for key in ("TitleLabel", "ContextLabel", "EnvLabel", "DetailsBtn", "FileList", "SelectAllBtn",
                "RefreshBtn", "PreviewList", "InstancesChk", "InstancesHint", "DetailsText",
                "StatusText", "ImportBtn"):
        print(f"  {key:14} {itm[key].Geometry} synlig={not itm[key].Hidden}")
    tree = itm["FileList"]
    print("filer", [(tree.TopLevelItem(i).CheckState[0], tree.TopLevelItem(i).Text[1])
                    for i in range(tree.TopLevelItemCount())])
    print("status", itm["StatusText"].Text, "| knapp", itm["ImportBtn"].Text, itm["ImportBtn"].Enabled)
    start = time.time()
    dlg.On.SelectAllBtn.Clicked({})
    dlg.On.SelectAllBtn.Clicked({})
    print(f"velg alle av/på: {time.time() - start:.2f} s")
    if tree.TopLevelItemCount():
        start = time.time()
        dlg.On.FileList.ItemClicked({"item": tree.TopLevelItem(0)})
        print(f"én fil av: {time.time() - start:.2f} s", itm["ImportBtn"].Text)
        dlg.On.FileList.ItemClicked({"item": tree.TopLevelItem(0)})
    rows = itm["PreviewList"]
    print("mål", [(rows.TopLevelItem(i).Text[0], rows.TopLevelItem(i).ChildCount(),
                   not rows.TopLevelItem(i).Hidden) for i in range(rows.TopLevelItemCount())])
    dlg.On.DetailsBtn.Clicked({})
    print("detaljer synlig", not itm["DetailsText"].Hidden, "vindu", dlg.Geometry,
          "\n" + itm["DetailsText"].PlainText)
    if itm["ImportBtn"].Enabled:
        dlg.On.ImportBtn.Clicked({})
        print("etter import", itm["StatusText"].Text, itm["ImportBtn"].Enabled)


def main(argv):
    names = [a for a in argv if not a.startswith("--")] or ["klar"]
    if names[0] not in SCENARIOS:
        print(__doc__)
        return 2
    sys.path.insert(0, MODULES.get(sys.platform, ""))
    import DaVinciResolveScript as bmd
    resolve = bmd.scriptapp("Resolve")
    if not resolve:
        print("Start DaVinci Resolve først.")
        return 1

    class Bmd(object):
        @staticmethod
        def UIDispatcher(ui):
            disp = bmd.UIDispatcher(ui)
            return CheckDispatcher(disp, check) if "--check" in argv else disp

    tmp = tempfile.mkdtemp(prefix="markerpull-ui-")
    try:
        fake, reader = build_world(names[0], tmp)
        cache_class = mp.CueCache
        mp.CueCache = lambda: cache_class(reader_fn=reader)
        report = mp.runtime_report()
        report.update({"wavinfo_version": "4.0.0", "wavinfo_path": "mock"} if names[0] != "wavinfo"
                      else {"wavinfo_version": None, "wavinfo_path": None})
        mp.runtime_report = lambda: report
        mp.run_ui(fake, resolve.Fusion(), Bmd)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
