"""Kjører de samme scenariene gjennom Python- og Lua-versjonen og krever lik oppførsel.

Begge sider bruker mock av Resolve og UIManager, men ekte syntetiske WAV-filer. Etter hver
handling sammenlignes hele vinduet (tekst, farger, avkrysning, tooltips), hvert AddMarker-kall
og markørene som finnes til slutt. Dette er ikke en test av Resolves eget GUI.

Krever wavinfo og LuaJIT (fuscript følger med Resolve; Resolve trenger ikke være åpen).
"""

import os
import random
import re
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests._load import REPO, mp, wavinfo_available
from tests.test_build_setup import find_lua, lua_cmd
from tests.test_ui_mock import FakeTreeItem, Handlers
from tests.wavgen import _chunk, make_wav

LUA = find_lua()
LUA_SRC = os.path.join(REPO, "src", "MarkerPull.lua")
RUNNER = os.path.join(REPO, "tests", "lua", "scenario_runner.lua")
RANDOM_SCENARIOS = 600

PROFILE = {"mediapool": {"fps_source": "clip"}, "custom_data_roundtrip": True,
           "instance": {"mapping": "source_absolute"}}


# ---- felles loggformat ----

def esc(s):
    return s.replace("\\", "\\\\").replace("\n", "\\n").replace("\r", "\\r")


def text(v):
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float) and v == int(v):
        return str(int(v))
    return str(v)


def lua_literal(v):
    if v is None:
        return "nil"
    if isinstance(v, (bool, int, float)):
        return text(v) if isinstance(v, bool) else repr(v)
    if isinstance(v, str):
        return '"' + "".join("\\%03d" % b for b in v.encode("utf-8")) + '"'
    if isinstance(v, (list, tuple)):
        return "{" + ",".join(lua_literal(x) for x in v) + "}"
    return "{" + ",".join(f"[{lua_literal(k)}]={lua_literal(x)}" for k, x in v.items() if x is not None) + "}"


# ---- Python-siden av mocken ----

class _MarkerHost(object):
    tag = kind = None

    def __init__(self, state, run):
        self.s, self.run = state, run

    def GetUniqueId(self):
        return self.s["uid"]

    def GetMarkers(self):
        if self.s["bad_markers"] == "error":
            raise RuntimeError("GetMarkers feilet")
        if self.s["bad_markers"]:
            return "ikke en tabell"
        return dict((f, dict(i)) for f, i in self.s["markers"].items())

    def AddMarker(self, frame, color, name, note, duration, custom):
        self.run.log("ADD", self.tag, self.s["uid"], frame, color, name, note, duration, custom)
        r = self.s["add"]
        if r == "reenter":
            self.run.reenter()
            r = "true"
        if r == "error":
            raise RuntimeError("bro brutt")
        if r in ("true", "silent"):
            self.s["markers"][frame] = {"color": color, "name": name, "note": note,
                                        "duration": duration, "customData": custom}
        return {"true": True, "false": False, "one": 1}.get(r)


class _Mpi(_MarkerHost):
    tag = "mpi"

    def GetClipProperty(self, name):
        return {"File Path": self.s["path"], "FPS": self.s["fps"]}.get(name)


class _Item(_MarkerHost):
    tag = "ti"

    def GetMediaPoolItem(self):
        return self.run.mpis[self.s["mpi"] - 1] if self.s["mpi"] else None

    def GetStart(self):
        return self.s["start"]

    def GetDuration(self):
        return self.s["duration"]

    def GetLeftOffset(self, subframe=False):
        return self.s["left"]

    def GetSourceStartFrame(self):
        return self.s["source_start"]

    def GetSpeed(self):
        return None if self.s["speed"] is None else {"Percentage": self.s["speed"]}


class _Widget(object):
    def __init__(self, kind, props, children):
        self.kind, self.props, self.children = kind, props, children or []
        self.ID = props.get("ID")
        self.Text = self.PlainText = props.get("Text", "")
        self.Enabled, self.Checked, self.Hidden = True, False, props.get("Hidden", False)
        self.ColumnCount, self.ColumnWidth, self.rows = 0, {}, []

    def NewItem(self):
        item = FakeTreeItem()
        item.FirstColumnSpanned = False
        return item

    def SetHeaderItem(self, item):
        self.header = item

    def Clear(self):
        self.rows = []

    def AddTopLevelItem(self, item):
        self.rows.append(item)

    def InsertTopLevelItem(self, index, item):
        self.rows.insert(index, item)

    def describe(self):
        def txt(v):
            if isinstance(v, dict):
                return "{" + ",".join(f"{k}={text(v[k])}" for k in sorted(v)) + "}"
            if isinstance(v, list):
                return "{" + ",".join(text(x) for x in v) + "}"
            return text(v)
        props = ";".join(f"{k}=" + ("MarkerPull" if k == "WindowTitle" else txt(self.props[k]))
                         for k in sorted(self.props))
        return f"{self.kind}({props})[" + "".join(c.describe() for c in self.children) + "]"


class _UI(object):
    def __getattr__(self, kind):
        return lambda props, children=None: _Widget(kind, props, children)


class PythonRun(object):
    """Resolve, prosjekt, tidslinje, dispatcher og dialog i ett objekt."""

    def __init__(self, sc):
        self.sc, self.lines = sc, []
        self.mpis = [_Mpi(s, self) for s in sc["mpis"]]
        self.tis = [_Item(s, self) for s in sc["tis"]]
        self.On, self.items = Handlers(), {}

    def log(self, *args):
        self.lines.append("\t".join(esc(text(a)) for a in args))

    # -- UIManager --
    def UIDispatcher(self, _ui):
        return self

    def AddWindow(self, props, children):
        window = _Widget("Window", props, children)
        stack = [window]
        while stack:
            w = stack.pop()
            if w.ID and w is not window:
                self.items[w.ID] = w
            stack.extend(w.children)
        if self.sc.get("layout"):
            self.log("LAYOUT", window.describe())
        return self

    def GetItems(self):
        return self.items

    def Show(self):
        pass

    Hide = RecalcLayout = ExitLoop = Show

    def click(self, wid):
        getattr(self.On, wid).Clicked({})

    def click_file(self, index):
        rows = self.items["FileList"].rows
        if not 1 <= index <= len(rows):
            return
        cs = rows[index - 1].CheckState
        cs[0] = "Unchecked" if cs[0] == "Checked" else "Checked"
        self.On.FileList.ItemClicked({"item": rows[index - 1]})

    def reenter(self):
        self.click("ImportBtn")
        self.click("RefreshBtn")
        self.click_file(1)

    def cells(self, it):
        tone = dict((id(v), k) for k, v in mp.TONE_RGBA.items())
        return ([it.Text.get(c, "") for c in range(4)]
                + [tone.get(id(it.TextColor.get(c)), "-") for c in range(4)]
                + [it.ToolTip.get(c, "") for c in range(4)] + [it.CheckState.get(0, "-")])

    def snapshot(self, what):
        i = self.items
        self.log("STATE", what)
        for wid in ("ContextLabel", "EnvLabel", "FilesCount", "SelectAllBtn", "PreviewCount",
                    "StatusText", "ImportBtn", "DetailsBtn"):
            self.log(wid, i[wid].Text, i[wid].Enabled)
        for wid in ("RefreshBtn", "InstancesChk"):
            self.log(wid, i[wid].Enabled)
        self.log("Details", i["DetailsText"].Hidden, i["DetailsText"].PlainText)
        for row in i["FileList"].rows:
            self.log("FILE", *self.cells(row))
        for g in i["PreviewList"].rows:
            if not g.Hidden:
                self.log("GROUP", g.Expanded, *self.cells(g))
                for c in g.children:
                    self.log("ROW", c.FirstColumnSpanned, *self.cells(c))

    def RunLoop(self):
        sc = self.sc
        self.snapshot("open")
        for a in sc["actions"]:
            op = a["op"]
            if op == "click":
                self.click(a["id"])
            elif op == "file":
                self.click_file(a["index"])
            elif op == "instances":
                self.items["InstancesChk"].Checked = not self.items["InstancesChk"].Checked
                self.click("InstancesChk")
            elif op == "set":
                sc[a["key"]] = a.get("value")
            elif op in ("mpi", "ti"):
                sc[op + "s"][a["index"] - 1][a["key"]] = a.get("value")
            elif op == "drop":
                if sc["tracks"][0]:
                    sc["tracks"][0].pop()
            elif op == "append":
                with open(a["path"], "ab") as f:
                    f.write(b"endret")
            self.snapshot(f"{op} {a.get('id') or a.get('index') or a.get('key') or ''}")

    # -- Resolve --
    def GetProductName(self):
        return "Mock"

    def GetVersionString(self):
        return self.sc["version"]

    def GetProjectManager(self):
        return self

    def GetCurrentProject(self):
        return _Project(self) if self.sc["has_project"] else None

    def execute(self):
        self.log("SCENARIO", self.sc["name"])
        saved = dict(mp.VERIFIED_PROFILES)
        mp.VERIFIED_PROFILES.clear()
        mp.VERIFIED_PROFILES["99.1"] = self.sc["profile"]
        try:
            fu = type("Fu", (), {"UIManager": _UI()})()
            mp.run_ui(self, fu, self)
        finally:
            mp.VERIFIED_PROFILES.clear()
            mp.VERIFIED_PROFILES.update(saved)
        for kind in ("mpis", "tis"):
            for s in self.sc[kind]:
                for f in sorted(s["markers"]):
                    self.log("MARKER", kind, s["uid"] or "", f, s["markers"][f].get("name"),
                             s["markers"][f].get("customData"))
        return self.lines


class _Project(object):
    def __init__(self, run):
        self.run, self.sc = run, run.sc

    def GetUniqueId(self):
        return self.sc["project_id"]

    def GetName(self):
        return self.sc["project_name"]

    def GetSetting(self, key):
        return self.sc["project_fps"] if key == "timelineFrameRate" else None

    def GetCurrentTimeline(self):
        return _Timeline(self.run) if self.sc["has_timeline"] else None


class _Timeline(_Project):
    def GetUniqueId(self):
        return self.sc["timeline_id"]

    def GetName(self):
        return self.sc["timeline_name"]

    def GetSetting(self, key):
        return self.sc["timeline_fps"] if key == "timelineFrameRate" else None

    def GetStartFrame(self):
        return 86400

    def GetTrackCount(self, kind):
        return len(self.sc["tracks"]) if kind == "audio" else 0

    def GetItemListInTrack(self, kind, index):
        return [self.run.tis[i - 1] for i in self.sc["tracks"][index - 1]]

    def AddMarker(self, *args):
        self.run.log("FORBUDT", "Timeline.AddMarker")
        return True


def lay_out(node):
    """Lua har egen klikkhendelse på forhåndsvisningen; ellers er oppsettet likt."""
    return node.replace("Tree(Events={ItemClicked=true};ID=PreviewList", "Tree(ID=PreviewList")


# ---- scenarier ----

RATE = 8000


def read(path):
    with open(path, "rb") as f:
        return f.read()


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)
    return path


def wav(cues, labels=None, seconds=40, **kw):
    return make_wav(RATE * seconds, sample_rate=RATE, bits=8, cues=cues, labels=labels, **kw)


def build_files(root):
    p = lambda *parts: os.path.join(root, *parts)  # noqa: E731
    ok = [
        write(p("kort1", "a.wav"), wav([(1, 0), (2, 2 * RATE), (3, 160), (4, 5 * RATE + 160)],
                                       {1: "Intro", 2: "Kapittel æøå 🎙", 3: "<b>A & B</b>"})),
        write(p("kort2", "a.wav"), wav([(9, 10 * RATE), (3, 10 * RATE), (2, 10 * RATE + 1), (7, 39 * RATE)],
                                       {9: "Ni", 7: 'Sitat "x"'})),
        write(p("Latin.WAV"), wav([(1, 12345)], {1: "Ærlig Ñ"}, label_encoding="latin-1")),
        write(p("sent.wav"), wav([(1, 40 * RATE - 1), (2, 40 * RATE), (3, 2 ** 32 - 1), (4, 4 * RATE)])),
        write(p("mange.wav"), wav([(i, i * 3000) for i in range(1, 60)], {i: f"Nr {i}" for i in range(1, 60, 2)})),
    ]
    odd = [
        write(p("tom.wav"), wav([])),
        write(p("kuttet.wav"), wav([(1, 0), (2, 10)])[:-10]),
        write(p("kuttet lyd.wav"), wav([(1, 0)])[:5000]),
        write(p("søppel.wav"), b"dette er ikke en wav"),
        p("finnes ikke.wav"),
        write(p("musikk.mp3"), b"x"),
    ]
    return ok, odd


def base(name, mpis, tis, tracks, actions, **kw):
    sc = {"name": name, "mpis": mpis, "tis": tis, "tracks": tracks, "actions": actions,
          "project_id": "PRJ-1", "project_name": "Prosjekt <x> & 'y'", "project_fps": "25",
          "timeline_id": "TL-1", "timeline_name": "Tidslinje 1", "timeline_fps": "25",
          "has_project": True, "has_timeline": True, "version": "99.1", "profile": PROFILE}
    sc.update(kw)
    return sc


def mpi(path, uid="M1", fps="25", **kw):
    return dict({"path": path, "uid": uid, "fps": fps, "markers": {}, "add": "true", "bad_markers": None}, **kw)


def item(index, uid="T1", **kw):
    s = {"mpi": index, "uid": uid, "start": 86400, "duration": 1000, "left": 0, "source_start": 0,
         "speed": 100.0, "markers": {}, "add": "true", "bad_markers": None}
    s.update(kw)
    return s


def click(wid):
    return {"op": "click", "id": wid}


IMPORT, REFRESH, ALL, DETAILS = (click(x + "Btn") for x in ("Import", "Refresh", "SelectAll", "Details"))
INSTANCES = {"op": "instances"}


def fixed_scenarios(ok, odd):
    a, b = ok[0], ok[1]
    two = lambda **kw: ([mpi(a, "M1", **kw), mpi(b, "M2")], [item(1, "T1"), item(2, "T2")], [[1, 2]])  # noqa: E731
    out = [
        base("import og ny import", *two(), [IMPORT, IMPORT, REFRESH, IMPORT], layout=True),
        base("forekomster", *two(), [INSTANCES, IMPORT, REFRESH, INSTANCES]),
        base("utvalg", *two(), [ALL, IMPORT, {"op": "file", "index": 2}, {"op": "file", "index": 1}, ALL, ALL,
                                {"op": "file", "index": 1}, IMPORT, DETAILS, DETAILS]),
        base("uten innsetting i treet", *two(), [ALL, {"op": "file", "index": 2}, {"op": "file", "index": 1},
                                                 REFRESH, {"op": "file", "index": 1},
                                                 {"op": "mpi", "index": 1, "key": "markers", "value": {0: {"name": "x"}}},
                                                 {"op": "file", "index": 1}, IMPORT], no_insert=True),
        base("reentrans", *two(add="reenter"), [IMPORT, REFRESH]),
        base("ikke målt versjon", *two(), [IMPORT, INSTANCES, DETAILS, REFRESH, IMPORT], version="98.0"),
        base("uten versjon", *two(), [IMPORT], version=None),
        base("ingen tidslinje", *two(), [IMPORT, {"op": "set", "key": "has_timeline", "value": True}, REFRESH, IMPORT],
             has_timeline=False),
        base("ingen prosjekt", *two(), [IMPORT, ALL], has_project=False),
        base("tom prosjekt-ID", *two(), [REFRESH], project_id=" "),
        base("tom tidslinje", [], [], [[]], [IMPORT, ALL, REFRESH]),
        base("prosjektbytte", *two(), [{"op": "set", "key": "project_id", "value": "PRJ-2"}, IMPORT, REFRESH, IMPORT]),
        base("tidslinjebytte", *two(), [{"op": "set", "key": "timeline_id", "value": "TL-2"}, IMPORT]),
        base("fps endret", *two(), [{"op": "set", "key": "project_fps", "value": "24"}, IMPORT, REFRESH]),
        base("trim endret", *two(), [INSTANCES, {"op": "ti", "index": 1, "key": "left", "value": 5}, IMPORT]),
        base("klipp fjernet", *two(), [{"op": "drop"}, {"op": "file", "index": 1}, IMPORT, REFRESH, IMPORT]),
        base("mapping ukjent", *two(), [INSTANCES, IMPORT],
             profile=dict(PROFILE, instance={"mapping": "noe annet"})),
        base("prosjekt-FPS som kilde", *two(), [INSTANCES, IMPORT], profile=dict(PROFILE, mediapool={"fps_source": "project"})),
        base("uten tagg-verifisering", *two(), [IMPORT, REFRESH, IMPORT], profile=dict(PROFILE, custom_data_roundtrip=False)),
        base("tvetydig mål", [mpi(a, "M1"), mpi(b, "M1")], [item(1, "T1"), item(2, "T2")], [[1], [2]], [INSTANCES, IMPORT]),
        base("rare filer", [mpi(p, f"M{i}") for i, p in enumerate(odd)] + [mpi(a, "")],
             [item(i + 1, f"T{i}") for i in range(len(odd) + 1)], [list(range(1, len(odd) + 2))], [INSTANCES, IMPORT, REFRESH]),
        base("bare tom fil", [mpi(odd[0])], [item(1)], [[1]], [IMPORT]),
        base("trim", [mpi(ok[4], "M1", fps="24")],
             [item(1, f"T{i}", left=l, source_start=s, duration=d, speed=v) for i, (l, s, d, v) in enumerate([
                 (58.0, 57, 300, 100.0), (58, 56, 300, 100.0), (58, 59, 300, 100.0), (50, 48, 300, 100.0),
                 (50, 46, 300, 100.0), (10.5, 10, 300, 100.0), (50.0005, 50, 299.5, 100.0), (None, 0, 300, 100.0),
                 (0, None, 300, None), (0, 0, 0, 100.0), (0, 0, 300, 50.0), (0, 0, None, 100.0)])] + [item(1, None)],
             [list(range(1, 14))], [INSTANCES, IMPORT, REFRESH], project_fps="24"),
        base("uten klipp", [mpi(a)], [item(None, "T0"), item(1, "T1"), item(1, "T1")], [[1, 2, 3]], [INSTANCES, IMPORT]),
    ]
    res = mp.read_wav_cues(a)
    tag = {"name": "x", "customData": mp.make_tag(res.source_id, res.cues[1])}
    moved = {30: tag, 11: dict(tag)}
    out.append(base("importert på annen frame", [mpi(a, markers=moved)], [item(1, markers={49: tag})], [[1]],
                    [INSTANCES, IMPORT, REFRESH]))
    out.append(base("nær slutt og latin-1", [mpi(ok[3], "M1"), mpi(ok[2], "M2")], [item(1, "T1"), item(2, "T2")], [[1, 2]],
                    [INSTANCES, IMPORT, REFRESH]))
    out.append(base("dukker opp før skriving", *two(), [
        {"op": "mpi", "index": 1, "key": "markers", "value": moved},
        {"op": "mpi", "index": 2, "key": "markers", "value": {250: {"name": "Manuell"}}}, IMPORT, REFRESH]))
    for add in ("false", "none", "one", "error", "silent"):
        out.append(base("AddMarker " + add, *two(add=add), [INSTANCES, IMPORT, REFRESH, IMPORT]))
    for bad in ("error", "text"):
        out.append(base("GetMarkers " + bad, *two(bad_markers=bad), [INSTANCES, IMPORT]))
        out.append(base("GetMarkers etterpå " + bad, *two(),
                        [{"op": "mpi", "index": 1, "key": "bad_markers", "value": bad}, IMPORT]))
    for fps in ("24", "23.976", 23.976, 29.97, "29.97 DF", 25.0, 50.0, 59.94, "27.5", "", None, "abc", "0", "-25", "0x19"):
        out.append(base(f"fps {fps!r}", [mpi(a, fps=fps)], [item(1)], [[1]], [INSTANCES, IMPORT, REFRESH],
                        project_fps=fps, timeline_fps=fps))
    return out


def random_scenarios(ok, odd, count):
    rnd = random.Random(20261230)
    cues = dict((p, mp.read_wav_cues(p)) for p in ok)
    rates = ["25", "25", "25", "24", 25.0, "29.97", "23.976"]
    out = []

    def markers(path, fps):
        found = {}
        res = cues.get(path)
        for _ in range(rnd.choice((0, 0, 1, 3))):
            c = rnd.choice(res.cues) if res else None
            f = mp.parse_fps(fps)[0]
            frame = mp.cue_to_frame(c.sample_offset, RATE, f)[0] if c and f else 0
            tag = rnd.choice(["", "noe annet", "markerpull/1;src=x",
                              mp.make_tag(res.source_id, c) if c else ""])
            found[frame + rnd.choice((0, 0, 0, 7))] = {"name": rnd.choice(["", "Manuell", "Æ"]), "customData": tag}
        return found

    for n in range(count):
        rate = rnd.choice(rates)
        some_rate = lambda: rate if rnd.random() < .85 else rnd.choice(rates + [None])  # noqa: E731
        mpis = []
        for i in range(rnd.randint(1, 4)):
            path, fps = rnd.choice(ok if rnd.random() < .85 else odd), some_rate()
            mpis.append(mpi(path, f"M{i}", fps, markers=markers(path, fps),
                            add=rnd.choice(["true"] * 8 + ["false", "none", "one", "error", "silent", "reenter"])))
        tis = []
        for i in range(rnd.randint(1, 6)):
            left = rnd.choice((0, 0, 50, 58.0, 125, 10.5))
            m = rnd.randint(1, len(mpis))
            tis.append(item(m, f"T{i}", left=left, source_start=int(left) - rnd.choice((0, 0, 1, 2)),
                            duration=rnd.choice((100, 300, 1000)), speed=rnd.choice((100.0, 100.0, 100.0, 50.0, None)),
                            markers=markers(mpis[m - 1]["path"], rate), add=rnd.choice(["true"] * 6 + ["false", "error"])))
        order = list(range(1, len(tis) + 1))
        rnd.shuffle(order)
        cut = rnd.randint(0, len(order))
        choices = [IMPORT, IMPORT, REFRESH, ALL, INSTANCES, DETAILS, {"op": "file", "index": 1}, {"op": "file", "index": 2},
                   {"op": "drop"}, {"op": "mpi", "index": 1, "key": "markers", "value": {0: {"name": "Ny"}}},
                   {"op": "mpi", "index": 1, "key": "fps", "value": "24"},
                   {"op": "set", "key": "timeline_id", "value": "TL-9"}]
        actions = [rnd.choice(choices) for _ in range(rnd.randint(2, 8))]
        out.append(base(f"tilfeldig {n}", mpis, tis, [order[:cut], order[cut:]], actions,
                        project_fps=some_rate(), timeline_fps=some_rate(),
                        version="99.1" if rnd.random() < .93 else "98.0"))
    return out


def normalize(line):
    """Fjern det som med vilje er ulikt: runtime-linjen og teknisk årsak til lesefeil."""
    line = re.sub(r"(Python \d|LuaJIT )[^\t]*?(wavinfo [\d.]+\.|kreves\.)", "<runtime>", line)
    return re.sub(r"(WAV-filen kunne ikke leses\.) \([^\t]*", r"\1", line)


@unittest.skipUnless(wavinfo_available(), "wavinfo ikke installert i denne Python-en")
@unittest.skipUnless(LUA, "LuaJIT/fuscript ikke funnet")
class LuaParityTests(unittest.TestCase):
    maxDiff = None

    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="markerpull paritet æøå ")
        self.addCleanup(shutil.rmtree, self.tmp, True)

    def run_lua(self, *args):
        res = subprocess.run(lua_cmd(LUA, args[0]) + list(args[1:]), capture_output=True, text=True,
                             timeout=110, env=dict(os.environ, MARKERPULL_TEST="1"))
        return res.stdout + res.stderr

    def lua_log(self, scenarios):
        script, out = os.path.join(self.tmp, "sc.lua"), os.path.join(self.tmp, "ut.txt")
        with open(script, "w", encoding="ascii") as f:
            f.write("local t = {}\n")
            f.writelines(f"t[{i}] = {lua_literal(sc)}\n" for i, sc in enumerate(scenarios, 1))
            f.write("return t\n")
        printed = self.run_lua(RUNNER, LUA_SRC, script, out)
        self.assertIn(f"FERDIG {len(scenarios)}", printed)
        with open(out, encoding="utf-8", newline="\n") as f:
            got = f.read().split("\n")[:-1]
        self.assertFalse([l for l in got if l.startswith(("FORBUDT", "CRASH"))])
        return got

    def compare(self, scenarios):
        """Lik logg fra begge versjonene. Linjer merket LUA gjelder farger, som Python ikke har."""
        expected = []
        for sc in scenarios:
            touched = dict((a["path"], read(a["path"])) for a in sc["actions"] if a["op"] == "append")
            # Lua får scenariet fra filen over, så Python kan endre sitt eget eksemplar fritt.
            fresh = eval(repr(sc))  # noqa: S307 (egne literaler)
            expected += PythonRun(fresh).execute()
            for path, data in touched.items():
                write(path, data)
        got = [l for l in self.lua_log(scenarios) if not l.startswith("LUA")]
        name = state = ""
        for i, (e, g) in enumerate(zip(expected, got)):
            if e.startswith("SCENARIO"):
                name = e
            if e.startswith("STATE"):
                state = e
            if normalize(e) != lay_out(normalize(g)):
                self.fail(f"{name} / {state}, linje {i}\nPython: {e}\nLua:    {g}")
        self.assertEqual(len(expected), len(got))
        return got

    def test_fixed_scenarios(self):
        ok, odd = build_files(self.tmp)
        scenarios = fixed_scenarios(ok, odd)
        for i in (0, 1):
            copy = write(os.path.join(self.tmp, f"endres{i}.wav"), read(ok[i]))
            scenarios.append(base(f"fil endret {i}", [mpi(copy)], [item(1)], [[1]],
                                  [{"op": "append", "path": copy}, IMPORT, REFRESH, IMPORT]))
        got = self.compare(scenarios)
        # Kontroll av at scenariene faktisk dekker utfallene, ikke bare er like.
        joined = "\n".join(got)
        for state in mp.CANDIDATE_STATES.values():
            if state != "Blokkert":
                self.assertIn("● " + state, joined, state)
        self.assertGreater(sum(l.startswith("ADD") for l in got), 100)

    def test_random_scenarios(self):
        ok, odd = build_files(self.tmp)
        self.compare(random_scenarios(ok, odd, RANDOM_SCENARIOS))

    def test_wav_reader_on_varied_files(self):
        """Cues, labels, kilde-ID og frames for mange ulike WAV-oppsett, også RF64 og filer over 2 GB."""
        rnd = random.Random(7)
        files = list(build_files(self.tmp)[0]) + build_files(self.tmp)[1]
        fmt = lambda ch, sr, bits, extra=b"": _chunk(b"fmt ", struct.pack(  # noqa: E731
            "<HHIIHH", 1, ch, sr, sr * ch * bits // 8, ch * bits // 8, bits) + extra)
        cue = lambda cs: _chunk(b"cue ", struct.pack("<I", len(cs)) + b"".join(  # noqa: E731
            struct.pack("<II4sIII", i, 0, b"data", 0, 0, o) for i, o in cs))
        adtl = lambda ls: _chunk(b"LIST", b"adtl" + b"".join(  # noqa: E731
            _chunk(b"labl", struct.pack("<I", i) + t) for i, t in ls))
        for n in range(250):
            cs = [(rnd.choice((i, rnd.randrange(2 ** 32))), rnd.randrange(2 ** 32)) for i in range(rnd.randint(0, 30))]
            ls = [(i, rnd.choice(("Gjest æøå 🎧\0".encode(), b"  \0", b"", "Ærlig".encode("latin-1"),
                                  bytes(rnd.randrange(1, 256) for _ in range(8))))) for i, _ in cs if rnd.random() < .8]
            parts = [fmt(rnd.randint(1, 8), rnd.choice((44100, 48000, 96000)), rnd.choice((16, 24, 32)),
                         rnd.choice((b"", b"\0" * 24))), _chunk(b"data", b"\0" * 600), cue(cs), adtl(ls),
                     _chunk(b"JUNK", b"\0" * rnd.randint(0, 9)), _chunk(b"LIST", b"INFO" + _chunk(b"INAM", b"x\0"))]
            if rnd.random() < .5:
                rnd.shuffle(parts)
            body = b"WAVE" + b"".join(parts)
            data = b"RIFF" + struct.pack("<I", len(body)) + body
            files.append(write(os.path.join(self.tmp, "r", f"{n}.wav"),
                               data if rnd.random() < .85 else data[:rnd.randrange(len(data))]))
        head, tail = fmt(2, 48000, 24), cue([(1, 48000), (2, 9_999_999)]) + adtl([(1, b"Stor\0")])
        for name, size in (("stor.wav", 3_000_000_000), ("rf64.wav", 6_000_000_000)):
            path, total = os.path.join(self.tmp, name), 4 + len(head) + 8 + size + len(tail)
            with open(path, "wb") as f:  # lyddata er et hull i filen og tar ikke diskplass
                if size < 2 ** 32:
                    f.write(b"RIFF" + struct.pack("<I", total) + b"WAVE" + head + b"data" + struct.pack("<I", size))
                else:
                    f.write(b"RF64" + b"\xff" * 4 + b"WAVE" + _chunk(b"ds64", struct.pack("<QQQI", total + 36, size, size // 6, 0))
                            + head + b"data" + b"\xff" * 4)
                f.seek(size, 1)
                f.write(tail)
            files.append(path)
        script, out = os.path.join(self.tmp, "les.lua"), os.path.join(self.tmp, "ut.txt")
        with open(script, "w", encoding="ascii") as f:
            f.write("""local M = assert(loadfile(arg[1]))()
local o = assert(io.open(arg[2], "wb"))
for _, p in ipairs(""" + lua_literal(files) + """) do
    local r = M.read_wav_cues(p)
    o:write(r.status, "|", r.source_id or "-", "|", r.frame_count and ("%.0f"):format(r.frame_count) or "-", "\\n")
    for _, c in ipairs(r.cues) do
        o:write(("%.0f|%.0f|%.0f|%s|"):format(c.cue_id, c.sample_offset, c.sample_rate, c.label_source),
            M.format_seconds(c.sample_offset, c.sample_rate))
        for _, x in ipairs{{24,1},{25,1},{24000,1001},{30000,1001},{60000,1001}} do
            o:write(("|%.0f"):format(M.cue_to_frame(c.sample_offset, c.sample_rate, {num=x[1],den=x[2]})))
        end
        o:write("|", (c.label:gsub("[\\r\\n]", " ")), "\\n")
    end
end
o:close()
""")
        printed = self.run_lua(script, LUA_SRC, out)
        with open(out, encoding="utf-8", newline="\n") as f:
            got = f.read().split("\n")[:-1]
        F = mp.Fraction
        rates = (F(24), F(25), F(24000, 1001), F(30000, 1001), F(60000, 1001))
        expected, statuses = [], set()
        for path in files:
            r = mp.read_wav_cues(path)
            statuses.add(r.status)
            expected.append(f"{r.status}|{r.source_id or '-'}|{'-' if r.frame_count is None else r.frame_count}")
            for c in r.cues:
                frames = "|".join(str(mp.cue_to_frame(c.sample_offset, c.sample_rate, x)[0]) for x in rates)
                expected.append(f"{c.cue_id}|{c.sample_offset}|{c.sample_rate}|{c.label_source}|"
                                f"{mp.format_seconds(c.sample_offset, c.sample_rate)}|{frames}|"
                                + re.sub("[\r\n]", " ", c.label))
        for e, g in zip(expected, got):
            self.assertEqual(e, g)
        self.assertEqual(len(expected), len(got), printed)
        self.assertEqual(statuses, {"ok", "no_cues", "read_failed", "not_found"})

    def test_startup_from_menu(self):
        """Oppstart slik menyen gjør det: scriptet kjøres med vertens navn i et eget miljø."""
        env = dict(os.environ)
        env.pop("MARKERPULL_TEST", None)
        res = subprocess.run(lua_cmd(LUA, os.path.join(REPO, "tests", "lua", "startup_check.lua")) + [LUA_SRC],
                             capture_output=True, text=True, timeout=60, env=env)
        self.assertIn("OPPSTART OK", res.stdout, res.stdout + res.stderr)

    def test_never_calls_timeline_marker_or_deletes(self):
        with open(LUA_SRC, encoding="utf-8") as f:
            code = "\n".join(l.split("--")[0] for l in f)
        self.assertEqual(code.count(":AddMarker("), 1)
        for word in ("DeleteMarker", "UpdateMarker", "timeline:AddMarker", "os.execute", "io.popen", "os.remove"):
            self.assertNotIn(word, code)
        self.assertNotRegex(code, r'io\.open\([^)]*"[wa]')

    def test_marker_colors(self):
        """Felles farge, egen farge per markør, og at eksisterende markører aldri endres."""
        a, b = build_files(self.tmp)[0][:2]
        row = lambda n, color=None, **kw: dict({"op": "row", "index": n, "color": color}, **kw)  # noqa: E731
        common = lambda c: click("All" + c)  # noqa: E731
        sc = lambda name, actions, markers=None: base(  # noqa: E731
            name, [mpi(a, "M1", markers=markers or {}), mpi(b, "M2")], [item(1, "T1"), item(2, "T2")], [[1, 2]], actions)

        def run(name, actions, markers=None):
            lines = [l.split("\t") for l in self.lua_log([sc(name, actions, markers)])]
            adds = [(l[2], int(l[3]), l[4]) for l in lines if l[0] == "ADD"]
            return adds, lines

        adds, _ = run("standard", [IMPORT])
        self.assertEqual(set(c for _, _, c in adds), {"Blue"})
        everyone = [x[:2] for x in adds]
        for color in ("Cream", "Fuchsia"):
            adds, lines = run("alle", [common(color), IMPORT])
            self.assertEqual(adds, [x + (color,) for x in everyone])
            self.assertIn(["LUA", "common", color], lines)
        # Rad 2 er cue 2 på frame 50. Valget overlever nytt utvalg og Oppdater.
        adds, lines = run("én", [row(2, "Red"), REFRESH, ALL, ALL, INSTANCES, INSTANCES, IMPORT, REFRESH])
        self.assertEqual([x for x in adds if x[2] != "Blue"], [("M1", 50, "Red")])
        self.assertIn(["LUA", "common", ""], lines, "ingen fellesfarge når de er ulike")
        last = lines[max(i for i, l in enumerate(lines) if l[0] == "STATE"):]
        self.assertIn(["LUA", "color", "Red", "Red"], last, "importert markør viser sin egen farge")
        # Felles farge overstyrer tidligere enkeltvalg, og enkeltvalg etterpå overstyrer den.
        adds, _ = run("begge", [row(1, "Red"), common("Mint"), row(2, "Sand"), IMPORT])
        self.assertEqual([c for _, _, c in adds[:2]], ["Mint", "Sand"])
        self.assertEqual(set(c for _, _, c in adds[2:]), {"Mint"})
        # Fargerutene tegnes på nytt hver gang, og et nytt valg virker også etter ny forhåndsvisning.
        _, lines = run("to ganger", [common("Red"), common("Mint")])
        last = lines[max(i for i, l in enumerate(lines) if l[0] == "STATE"):]
        self.assertEqual(set(l[2] for l in last if l[:2] == ["LUA", "color"]), {"Mint", ""},
                         "bare raden som tapte en kollisjon er uten farge")
        adds, lines = run("etter utvalg", [ALL, ALL, row(1, "Red"), IMPORT])
        self.assertEqual(adds[0], ("M1", 0, "Red"))
        self.assertIn(["LUA", "move", "713", "286"], lines, "rett under fargeruten")
        # Tidslinjeklippet har eget valg.
        adds, _ = run("forekomst", [INSTANCES, row(5, "Lemon"), IMPORT])
        self.assertEqual([x for x in adds if x[2] != "Blue"], [("T1", 0, "Lemon")])
        # Eksisterende markører: fargen vises, men kan ikke velges, og markøren står urørt.
        manual = {0: {"name": "Manuell", "color": "Purple"}}
        adds, lines = run("eksisterende", [row(1, "Red"), common("Green"), IMPORT], manual)
        self.assertNotIn(0, [f for uid, f, _ in adds if uid == "M1"])
        self.assertIn(["LUA", "picker", "false"], lines)
        self.assertIn(["LUA", "color", "Purple", "Purple"], lines)
        # Klikk i andre kolonner, etter import og på rader som ikke finnes, gjør ingenting.
        adds, lines = run("ingen effekt", [row(1, "Red", column=0), row(1, "Red", column=4), row(99, "Red"),
                                           IMPORT, row(1, "Red"), common("Cyan"), REFRESH, common("Rose")])
        self.assertEqual(set(c for _, _, c in adds), {"Blue"})
        self.assertNotIn(["LUA", "picker", "true"], lines)
        # Palettens valg etter at raden er borte: ingen krasj, ingen endring.
        adds, _ = run("palett åpen", [row(1), ALL, click("OneRed"), ALL, IMPORT])
        self.assertEqual(set(c for _, _, c in adds), {"Blue"})

    def test_plan_can_only_be_used_once(self):
        """Den indre sperren, uavhengig av at vinduet også forkaster planen."""
        script = os.path.join(self.tmp, "p.lua")
        with open(script, "w", encoding="ascii") as f:
            f.write("""local M = assert(loadfile(arg[1]))()
local plan = { targets = {}, files = {}, reasons = { "no_wav" } }
print(table.concat({ "X", M.execute_plan(plan).refused, M.execute_plan(plan).refused, M.execute_plan(nil).refused }, "|"))
""")
        self.assertIn("X|no_wav|preview_used|preview_used", self.run_lua(script, LUA_SRC))

    def test_shared_texts_and_profiles(self):
        """Faste tekster, farger og verifiserte versjoner skal være de samme i begge filene."""
        script = os.path.join(self.tmp, "t.lua")
        with open(script, "w", encoding="ascii") as f:
            f.write("""local M = assert(loadfile(arg[1]))()
for _, n in ipairs{"REASONS", "CANDIDATE_STATES", "STATE_TONES", "TONE_HEX"} do
    for k, v in pairs(M[n]) do print("X|" .. n .. "|" .. k .. "|" .. v) end
end
for v, p in pairs(M.VERIFIED_PROFILES) do
    print("X|P|" .. v .. "|" .. p.mediapool.fps_source .. "|" .. tostring(p.custom_data_roundtrip) .. "|" .. p.instance.mapping)
end
""")
        got = set(l for l in self.run_lua(script, LUA_SRC).splitlines() if l.startswith("X|"))
        expected = set(f"X|{n}|{k}|{v}" for n in ("REASONS", "CANDIDATE_STATES", "STATE_TONES", "TONE_HEX")
                       for k, v in getattr(mp, n).items() if k != "missing_wavinfo")
        expected |= set(f"X|P|{v}|{p['mediapool']['fps_source']}|{text(p['custom_data_roundtrip'])}|{p['instance']['mapping']}"
                        for v, p in mp.VERIFIED_PROFILES.items())
        self.assertEqual(got, expected)


class LabelWidthTests(unittest.TestCase):
    """Resolve måler ikke en Label med Weight 0 på nytt når teksten endres, så lengre tekst kuttes."""

    def test_labels_with_changing_text_are_not_fixed_width(self):
        for name, pattern in (("MarkerPull.lua", r'ID = "%s", Text = "", Weight = (\d+)'),
                              ("MarkerPull.py", r'"ID": "%s", "Text": "", "Weight": (\d+)')):
            with open(os.path.join(REPO, "src", name), encoding="utf-8") as f:
                source = f.read()
            for label in ("ContextLabel", "EnvLabel", "FilesCount", "PreviewCount"):
                with self.subTest(file=name, label=label):
                    self.assertEqual(re.findall(pattern % label, source), ["1"])


if __name__ == "__main__":
    unittest.main()
