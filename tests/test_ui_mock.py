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


class FakeWidget(object):
    def __init__(self, kind, props):
        self.kind = kind
        self.ID = props.get("ID")
        self.Text = props.get("Text", "")
        self.PlainText = props.get("Text", "")
        self.Enabled = True
        self.Checked = False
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

    def test_refresh_and_preview_write_nothing(self):
        def script(dlg):
            self.assertIn("Prosjekt: Testprosjekt", dlg.items["ContextLabel"].Text)
            self.assertEqual(len(dlg.items["FileList"].rows), 2)
            click(dlg, "PreviewBtn")
            self.assertTrue(dlg.items["ImportBtn"].Enabled)
            self.assertIn("Ingenting er skrevet", dlg.items["StatusText"].PlainText)
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_import_without_preview_does_nothing(self):
        def script(dlg):
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
            click(dlg, "ImportBtn")
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_double_click_import_uses_preview_once(self):
        def script(dlg):
            click(dlg, "PreviewBtn")
            click(dlg, "ImportBtn")
            click(dlg, "ImportBtn")  # køet andre klikk
            self.assertIn("allerede brukt", dlg.items["StatusText"].PlainText)
        self.run_ui(script)
        self.assertEqual(len(self.writes()), 3)

    def test_reentrant_click_during_import_is_ignored(self):
        holder = {}

        def reenter(item, frame):
            click(holder["dlg"], "ImportBtn")
            click(holder["dlg"], "PreviewBtn")
            return True

        self.a.add_result = reenter

        def script(dlg):
            holder["dlg"] = dlg
            click(dlg, "PreviewBtn")
            click(dlg, "ImportBtn")
            self.assertTrue(dlg.items["PreviewBtn"].Enabled, "frigjort i finally")
        self.run_ui(script)
        self.assertEqual(len(self.writes()), 3)

    def test_row_click_toggles_selection(self):
        def script(dlg):
            row_b = dlg.items["FileList"].rows[1]
            dlg.On.FileList.ItemClicked({"item": row_b})  # fjern b
            self.assertTrue(dlg.items["FileList"].rows[1].Text[0].startswith("[ ]"))
            click(dlg, "PreviewBtn")
            click(dlg, "ImportBtn")
        self.run_ui(script)
        self.assertEqual(sorted(self.a.markers), [0, 25])
        self.assertEqual(self.b.markers, {})

    def test_selection_change_invalidates_preview(self):
        def script(dlg):
            click(dlg, "PreviewBtn")
            dlg.On.FileList.ItemClicked({"item": dlg.items["FileList"].rows[0]})
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
            click(dlg, "ImportBtn")
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_project_switch_after_preview_refuses_import(self):
        def script(dlg):
            click(dlg, "PreviewBtn")
            self.resolve.pm.project = fr.FakeProject("PRJ-2", timeline=self.timeline)
            click(dlg, "ImportBtn")
            self.assertIn("endret etter forhåndsvisningen", dlg.items["StatusText"].PlainText)
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_unverified_version_blocks_import_button(self):
        self.resolve.version = "21.2.0.6"

        def script(dlg):
            click(dlg, "PreviewBtn")
            self.assertFalse(dlg.items["ImportBtn"].Enabled)
            self.assertIn("ikke verifisert", dlg.items["EnvLabel"].Text)
            self.assertIn("ikke verifisert", dlg.items["StatusText"].PlainText)
        self.run_ui(script)
        self.assertEqual(self.writes(), [])

    def test_no_timeline_reports_reason(self):
        self.project.timeline = None

        def script(dlg):
            self.assertIn("Ingen aktiv tidslinje", dlg.items["StatusText"].PlainText)
            click(dlg, "PreviewBtn")
        self.run_ui(script)
        self.assertEqual(self.writes(), [])


if __name__ == "__main__":
    unittest.main()
