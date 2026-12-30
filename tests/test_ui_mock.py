"""UIManager-mock: dialogens hendelser, utvalg, busy-sperre og ugyldiggjort preview.

Dette er en mock av UIManager-overflaten MarkerPull bruker, ikke Resolve sitt GUI.
"""

import os
import shutil
import tempfile
import unittest

from tests import fakeresolve as fr
from tests._load import mp
from tests.test_plan_mock import PROFILE, VERSION, World, cue


class FakeTreeItem(object):
    def __init__(self):
        self.Text = {}
        self.TextColor = {}
        self.ToolTip = {}
        self.CheckState = {}
        self.Hidden = False
        self.Expanded = False
        self.children = []

    def AddChildren(self, items):
        self.children.extend(items)


class FakeWidget(object):
    def __init__(self, kind, props):
        self.kind = kind
        self.ID = props.get("ID")
        self.Text = props.get("Text", "")
        self.PlainText = props.get("Text", "")
        self.Enabled = True
        self.Checked = False
        self.Hidden = props.get("Hidden", False)
        self.ColumnCount = 0
        self.ColumnWidth = {}
        self.rows = []

    # Tree-API
    def NewItem(self):
        return FakeTreeItem()

    def SetHeaderItem(self, item):
        self.header = item

    def Clear(self):
        self.rows = []

    def AddTopLevelItem(self, item):
        self.rows.append(item)

    def InsertTopLevelItem(self, index, item):
        self.rows.insert(index, item)


class FakeUI(object):
    def __getattr__(self, kind):
        def make(props, children=None):
            if children is not None:
                return ("group", props, children)
            return FakeWidget(kind, props)
        return make


class Handlers(object):
    def __init__(self):
        object.__setattr__(self, "_slots", {})

    def __getattr__(self, name):
        slots = object.__getattribute__(self, "_slots")
        if name not in slots:
            slots[name] = type("Slot", (), {})()
        return slots[name]


class FakeDialog(object):
    def __init__(self, children):
        self.items = {}
        self.On = Handlers()
        self._collect(children)

    def _collect(self, node):
        if isinstance(node, list):
            for n in node:
                self._collect(n)
        elif isinstance(node, tuple):
            self._collect(node[2])
        elif isinstance(node, FakeWidget) and node.ID:
            self.items[node.ID] = node

    def GetItems(self):
        return self.items

    def Show(self):
        pass

    def Hide(self):
        pass

    def RecalcLayout(self):
        pass


class FakeDispatcher(object):
    def __init__(self, script):
        self.script = script
        self.dlg = None

    def AddWindow(self, props, children):
        self.dlg = FakeDialog(children)
        return self.dlg

    def RunLoop(self):
        self.script(self.dlg)

    def ExitLoop(self):
        pass


class FakeFusion(object):
    def __init__(self):
        self.UIManager = FakeUI()


class FakeBmd(object):
    def __init__(self, script):
        self.disp = FakeDispatcher(script)

    def UIDispatcher(self, ui):
        return self.disp


def click(dlg, wid, ev=None):
    getattr(dlg.On, wid).Clicked(ev or {})


def click_file(dlg, index):
    dlg.On.FileList.ItemClicked({"item": dlg.items["FileList"].rows[index]})


def checks(dlg):
    return [r.CheckState[0] == "Checked" for r in dlg.items["FileList"].rows]


def shown(dlg):
    return [g for g in dlg.items["PreviewList"].rows if not g.Hidden]


def statuses(dlg):
    return [c.Text[3] for g in shown(dlg) for c in g.children if 3 in c.Text]


class UiTests(unittest.TestCase):
    def setUp(self):
        fr.WRITES.clear()
        self.tmp = tempfile.mkdtemp(prefix="markerpull ui ")
        self.world = World(self.tmp)
        self._saved = dict(mp.VERIFIED_PROFILES)
        mp.VERIFIED_PROFILES.clear()
        mp.VERIFIED_PROFILES[VERSION] = PROFILE
        self._orig_cache = mp.CueCache
        world = self.world
        self._orig_env = mp.runtime_report
        self.env = dict(mp.runtime_report(), wavinfo_version="4.0.0", wavinfo_path="mock")
        mp.runtime_report = lambda: self.env
        mp.CueCache = lambda: self._orig_cache(reader_fn=world.reader)
        pa = self.world.file("a.wav", [cue(1, 0), cue(2, 48000)])
        pb = self.world.file("b.wav", [cue(1, 0)])
        self.a = fr.FakeMediaPoolItem("MPI-A", pa)
        self.b = fr.FakeMediaPoolItem("MPI-B", pb)
        self.timeline = fr.FakeTimeline("TL-1", tracks=[[fr.FakeTimelineItem("TI-1", self.a),
                                                          fr.FakeTimelineItem("TI-2", self.b)]])
        self.project = fr.FakeProject("PRJ-1", timeline=self.timeline)
        self.resolve = fr.FakeResolve(self.project, version=VERSION)

    def tearDown(self):
        mp.CueCache = self._orig_cache
        mp.runtime_report = self._orig_env
        mp.VERIFIED_PROFILES.clear()
        mp.VERIFIED_PROFILES.update(self._saved)
        shutil.rmtree(self.tmp, ignore_errors=True)
        self.assertFalse([w for w in fr.WRITES if w[0] == "timeline.AddMarker"])

    def run_ui(self, script):
        bmd = FakeBmd(script)
        mp.run_ui(self.resolve, FakeFusion(), bmd)
        return bmd.disp.dlg

    def writes(self):
        return [w for w in fr.WRITES if w[0].endswith("AddMarker")]

    def status(self, dlg):
        return dlg.items["StatusText"].Text

    def test_preview_is_ready_on_open_and_writes_nothing(self):
        def script(dlg):
            self.assertIn("Testprosjekt", dlg.items["ContextLabel"].Text)
            self.assertEqual(checks(dlg), [True, True])
            self.assertEqual(statuses(dlg), ["● Klar"] * 3)
            self.assertTrue(dlg.items["ImportBtn"].Enabled)
            self.assertEqual(dlg.items["ImportBtn"].Text, "Importer 3 markører")
            self.assertIn("Ingenting er skrevet", self.status(dlg))
            self.assertIn("Klar", dlg.items["EnvLabel"].Text)
            self.assertTrue(dlg.items["DetailsText"].Hidden)
            click(dlg, "RefreshBtn")
            click(dlg, "SelectAllBtn")
            click(dlg, "SelectAllBtn")
            click(dlg, "InstancesChk")
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_double_click_import_uses_preview_once(self):
        def script(dlg):
            click(dlg, "ImportBtn")
            click(dlg, "ImportBtn")  # køet andre klikk
            self.assertIn("allerede brukt", self.status(dlg))
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
        self.run_ui(script)
        self.assertEqual(len(self.writes()), 3)

    def test_result_stays_visible_and_locks_until_refresh(self):
        def script(dlg):
            click(dlg, "ImportBtn")
            self.assertEqual(statuses(dlg), ["● Opprettet"] * 3)
            self.assertIn("Opprettet 3", self.status(dlg))
            self.assertIn("Media Pool", dlg.items["DetailsText"].PlainText)
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
            click(dlg, "RefreshBtn")
            self.assertEqual(statuses(dlg), ["● Allerede importert"] * 3)
            self.assertIn("allerede importert", self.status(dlg))
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
        self.run_ui(script)
        self.assertEqual(len(self.writes()), 3)

    def test_rejected_marker_opens_details(self):
        self.a.add_result = False

        def script(dlg):
            click(dlg, "ImportBtn")
            self.assertIn("● Avvist", statuses(dlg))
            self.assertFalse(dlg.items["DetailsText"].Hidden)
        self.run_ui(script)

    def test_reentrant_click_during_import_is_ignored(self):
        holder = {}

        def reenter(item, frame):
            dlg = holder["dlg"]
            click(dlg, "ImportBtn")
            click(dlg, "RefreshBtn")
            row = dlg.items["FileList"].rows[1]
            row.CheckState[0] = "Unchecked"  # Qt endrer avkrysningen før hendelsen
            click_file(dlg, 1)
            return True

        self.a.add_result = reenter

        def script(dlg):
            holder["dlg"] = dlg
            click(dlg, "ImportBtn")
            self.assertTrue(dlg.items["RefreshBtn"].Enabled, "frigjort i finally")
            self.assertEqual(checks(dlg), [True, True], "avkrysning følger tilstanden")
        self.run_ui(script)
        self.assertEqual(len(self.writes()), 3)

    def test_file_click_toggles_selection_and_updates_preview(self):
        def script(dlg):
            click_file(dlg, 1)
            self.assertEqual(checks(dlg), [True, False])
            self.assertEqual(len(shown(dlg)), 1)
            self.assertEqual(dlg.items["ImportBtn"].Text, "Importer 2 markører")
            self.assertEqual(dlg.items["SelectAllBtn"].Text, "Velg alle")
            click(dlg, "ImportBtn")
        self.run_ui(script)
        self.assertEqual(sorted(self.a.markers), [0, 25])
        self.assertEqual(self.b.markers, {})

    def test_preview_order_and_rows_survive_toggling(self):
        def script(dlg):
            before = [g.Text[0] for g in shown(dlg)]
            click(dlg, "SelectAllBtn")
            self.assertEqual(shown(dlg), [])
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
            click_file(dlg, 1)
            click_file(dlg, 0)
            self.assertEqual([g.Text[0] for g in shown(dlg)], before)
            self.assertEqual(len(dlg.items["PreviewList"].rows), 2, "radene gjenbrukes")
        self.run_ui(script)

    def test_preview_order_when_first_file_is_added_last(self):
        def script(dlg):
            click_file(dlg, 0)
            self.a.markers[0] = {"customData": ""}  # a får nytt innhold og må bygges på nytt
            click_file(dlg, 0)
            self.assertEqual([g.Text[0] for g in shown(dlg)],
                             ["Media Pool: a.wav", "Media Pool: b.wav"])
            self.assertEqual(statuses(dlg), ["● Opptatt", "● Klar", "● Klar"])
        self.run_ui(script)

    def test_instances_option_updates_preview(self):
        def script(dlg):
            self.assertEqual(len(shown(dlg)), 2)
            dlg.items["InstancesChk"].Checked = True
            click(dlg, "InstancesChk")
            self.assertEqual(len(shown(dlg)), 4)
            self.assertIn("Tidslinjeklipp 1", shown(dlg)[1].Text[0])
        self.run_ui(script)

    def test_same_name_in_two_folders(self):
        os.mkdir(os.path.join(self.tmp, "kort2"))
        other = self.world.file(os.path.join("kort2", "a.wav"), [cue(1, 96000)])
        self.timeline.tracks[0].append(fr.FakeTimelineItem("TI-3", fr.FakeMediaPoolItem("MPI-C", other)))

        def script(dlg):
            names = [r.Text[1] for r in dlg.items["FileList"].rows]
            self.assertEqual(len(set(names)), 3)
            index = names.index("a.wav  (kort2)")
            click_file(dlg, index)
            self.assertEqual(checks(dlg).count(False), 1)
            self.assertFalse(checks(dlg)[index])
        self.run_ui(script)

    def test_project_switch_after_preview_refuses_import(self):
        def script(dlg):
            self.resolve.pm.project = fr.FakeProject("PRJ-2", timeline=self.timeline)
            click(dlg, "ImportBtn")
            self.assertIn("endret etter forhåndsvisningen", self.status(dlg))
            self.assertEqual(shown(dlg), [])
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_changed_timeline_requires_refresh(self):
        def script(dlg):
            self.timeline.tracks = [self.timeline.tracks[0][:1]]
            click_file(dlg, 0)
            self.assertIn("Trykk Oppdater", self.status(dlg))
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
            self.assertEqual(shown(dlg), [])
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_unverified_version_blocks_import_button(self):
        self.resolve.version = "21.2.0.6"

        def script(dlg):
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
            self.assertIn("Skriving sperret", dlg.items["EnvLabel"].Text)
            self.assertIn("ikke verifisert", self.status(dlg))
            self.assertIn("ikke verifisert", dlg.items["DetailsText"].PlainText)
            self.assertFalse(dlg.items["DetailsText"].Hidden)
            self.assertEqual(statuses(dlg)[-1], "● Hypotese")
            click(dlg, "ImportBtn")
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_missing_wavinfo_opens_details_once(self):
        self.env.update(wavinfo_version=None, wavinfo_path=None)
        mp.CueCache = lambda: self._orig_cache(
            reader_fn=lambda path: mp.WavReadResult("missing_wavinfo", path))

        def script(dlg):
            self.assertIn("wavinfo mangler", dlg.items["EnvLabel"].Text)
            self.assertIn("wavinfo mangler", dlg.items["DetailsText"].PlainText)
            self.assertFalse(dlg.items["DetailsText"].Hidden)
            click(dlg, "DetailsBtn")
            click(dlg, "RefreshBtn")
            self.assertTrue(dlg.items["DetailsText"].Hidden, "lukket av brukeren")
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_no_timeline_reports_reason(self):
        self.project.timeline = None

        def script(dlg):
            self.assertIn("Ingen aktiv tidslinje", self.status(dlg))
            click(dlg, "ImportBtn")
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_project_name_is_not_html(self):
        self.project.name = "<b>A & B</b>"

        def script(dlg):
            self.assertIn("&lt;b&gt;A &amp; B&lt;/b&gt;", dlg.items["ContextLabel"].Text)
        self.run_ui(script)

    def test_unexpected_error_locks_import(self):
        original = mp.build_plan

        def script(dlg):
            def broken(*args, **kwargs):
                raise RuntimeError("test")
            mp.build_plan = broken
            try:
                click(dlg, "RefreshBtn")
            finally:
                mp.build_plan = original
            self.assertIn("Uventet feil", self.status(dlg))
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
            self.assertTrue(dlg.items["RefreshBtn"].Enabled)
        self.run_ui(script)

    def test_every_state_has_a_tone(self):
        self.assertEqual(set(mp.STATE_TONES), set(mp.CANDIDATE_STATES))
        self.assertLessEqual(set(mp.STATE_TONES.values()), set(mp.TONE_RGBA))


if __name__ == "__main__":
    unittest.main()
