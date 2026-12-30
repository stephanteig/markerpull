"""Mock av Resolve-API: plan, preflight og sikker skriving."""

import os
import shutil
import tempfile
import unittest

from tests import fakeresolve as fr
from tests._load import mp

VERSION = "99.0.0.1"
PROFILE = {
    "mediapool": {"fps_source": "project", "evidence": "mock"},
    "custom_data_roundtrip": True,
    "instance": {"mapping": "source_absolute", "evidence": "mock"},
}


def cue(cue_id, offset, label=None, idx=0, sr=48000):
    return mp.Cue(cue_id, offset, sr, label or f"Cue {cue_id}", "labl", idx)


class World(object):
    """Bygger en mock-verden med ekte (tomme) filer for fingerprints."""

    def __init__(self, tmp):
        self.tmp = tmp
        self.cues = {}
        self.frame_counts = {}
        self.reads = []

    def file(self, name, cues, frame_count=48000 * 600):
        path = os.path.join(self.tmp, name)
        with open(path, "wb") as f:
            f.write(b"RIFF-mock")
        self.cues[path] = cues
        self.frame_counts[path] = frame_count
        return path

    def reader(self, path):
        self.reads.append(path)
        cs = self.cues[path]
        sid = mp.compute_source_id(48000, 1, 16, self.frame_counts[path],
                                   [(c.cue_id, c.sample_offset) for c in cs])
        status = "ok" if cs else "no_cues"
        return mp.WavReadResult(status, path, cs, source_id=sid, frame_count=self.frame_counts[path])

    def cache(self):
        return mp.CueCache(reader_fn=self.reader)


class Base(unittest.TestCase):
    def setUp(self):
        fr.WRITES.clear()
        self.tmp = tempfile.mkdtemp(prefix="markerpull mock æøå ")
        self.world = World(self.tmp)
        self._saved_profiles = dict(mp.VERIFIED_PROFILES)
        mp.VERIFIED_PROFILES.clear()
        mp.VERIFIED_PROFILES[VERSION] = PROFILE

    def tearDown(self):
        mp.VERIFIED_PROFILES.clear()
        mp.VERIFIED_PROFILES.update(self._saved_profiles)
        shutil.rmtree(self.tmp, ignore_errors=True)
        self.assertFalse([w for w in fr.WRITES if w[0] == "timeline.AddMarker"],
                         "Timeline.AddMarker skal aldri kalles")

    def make(self, tracks, project_fps="25", timeline_fps="25", version=VERSION):
        self.timeline = fr.FakeTimeline("TL-1", fps=timeline_fps, tracks=tracks)
        self.project = fr.FakeProject("PRJ-1", fps=project_fps, timeline=self.timeline)
        self.resolve = fr.FakeResolve(self.project, version=version)
        return self.resolve

    def preview(self, include_instances=False, selected=None, cache=None):
        snap = mp.scan_context(self.resolve)
        self.cache_obj = cache or getattr(self, "cache_obj", None) or self.world.cache()
        sel = set(snap.files()) if selected is None else selected
        return mp.build_plan(snap, self.cache_obj, sel, include_instances)

    def statuses(self, plan, kind="mediapool"):
        return [[c.status for c in t.candidates] for t in plan.targets if t.kind == kind]

    def writes(self):
        return [w for w in fr.WRITES if w[0].endswith("AddMarker")]


class ScanAndPreviewTests(Base):
    def test_preview_has_no_side_effects(self):
        p = self.world.file("a.wav", [cue(1, 0), cue(2, 48000)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]])
        plan = self.preview(include_instances=True)
        self.assertEqual(self.writes(), [])
        self.assertTrue(plan.write_allowed)
        self.assertEqual([c.frame for c in plan.targets[0].candidates], [0, 25])

    def test_same_target_on_multiple_tracks_gets_one_set(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi)], [fr.FakeTimelineItem("TI-2", mpi)]])
        plan = self.preview()
        self.assertEqual(len(plan.targets), 1)
        self.assertEqual(len(plan.targets[0].candidates), 1)
        self.assertEqual(len(self.world.reads), 1)

    def test_two_media_pool_items_same_path_each_get_a_set(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        a = fr.FakeMediaPoolItem("MPI-A", p)
        b = fr.FakeMediaPoolItem("MPI-B", p)
        self.make([[fr.FakeTimelineItem("TI-1", a)], [fr.FakeTimelineItem("TI-2", b)]])
        plan = self.preview()
        self.assertEqual(sorted(t.target_id for t in plan.targets), ["MPI-A", "MPI-B"])
        self.assertEqual(len(self.world.reads), 1, "samme fil leses én gang")
        report = mp.execute_plan(plan, self.resolve)
        self.assertEqual(report.totals()["created"], 2)
        self.assertIn(25, a.markers)
        self.assertIn(25, b.markers)

    def test_unknown_target_id_is_blocked(self):
        p = self.world.file("a.wav", [cue(1, 0)])
        self.make([[fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("", p))]])
        snap = mp.scan_context(self.resolve)
        self.assertEqual(snap.targets, [])
        self.assertEqual(snap.blocked_items[0][1], "target_id_unknown")

    def test_selection_is_respected(self):
        pa = self.world.file("a.wav", [cue(1, 0)])
        pb = self.world.file("b.wav", [cue(1, 0)])
        a = fr.FakeMediaPoolItem("MPI-A", pa)
        b = fr.FakeMediaPoolItem("MPI-B", pb)
        self.make([[fr.FakeTimelineItem("TI-1", a), fr.FakeTimelineItem("TI-2", b)]])
        plan = self.preview(selected={pb})
        self.assertEqual([t.target_id for t in plan.targets], ["MPI-B"])
        mp.execute_plan(plan, self.resolve)
        self.assertEqual(a.markers, {})
        self.assertIn(0, b.markers)

    def test_empty_selection_blocks(self):
        p = self.world.file("a.wav", [cue(1, 0)])
        self.make([[fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("MPI-A", p))]])
        plan = self.preview(selected=set())
        self.assertIn("no_selection", plan.reasons)
        self.assertEqual(mp.execute_plan(plan, self.resolve).refused, "no_selection")


class FpsTests(Base):
    def test_missing_project_fps_blocks_without_fallback(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        self.make([[fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("MPI-A", p, fps=None))]],
                  project_fps=None)
        plan = self.preview()
        self.assertEqual(plan.targets[0].blocked, "fps_missing")
        self.assertFalse(plan.write_allowed)

    def test_clip_and_project_fps_conflict_blocks(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        self.make([[fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("MPI-A", p, fps="24"))]],
                  project_fps="25")
        self.assertEqual(self.preview().targets[0].blocked, "fps_conflict")

    def test_different_project_and_timeline_fps(self):
        # Prosjekt 24, tidslinje 25: Media Pool følger profilens kilde (prosjekt)
        p = self.world.file("a.wav", [cue(1, 48000 * 2)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p, fps="24")
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]], project_fps="24", timeline_fps="25")
        plan = self.preview(include_instances=True)
        mp_t = [t for t in plan.targets if t.kind == "mediapool"][0]
        in_t = [t for t in plan.targets if t.kind == "instance"][0]
        self.assertEqual(mp_t.candidates[0].frame, 48)
        self.assertEqual(in_t.candidates[0].frame, 50)

    def test_ntsc_rates(self):
        p = self.world.file("a.wav", [cue(1, 48048)])
        self.make([[fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("MPI-A", p, fps="23.976"))]],
                  project_fps="23.976")
        t = self.preview().targets[0]
        self.assertEqual(t.candidates[0].frame, 24)
        self.assertIn("24000/1001", t.fps_provenance)


class UnverifiedVersionTests(Base):
    def test_unverified_version_previews_but_never_writes(self):
        p = self.world.file("a.wav", [cue(1, 0)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]], version="21.2.0.6-umålt")
        plan = self.preview(include_instances=True)
        self.assertEqual(plan.targets[0].write_blocked, "mapping_unverified")
        self.assertEqual(plan.targets[1].write_blocked, "instance_mapping_unverified")
        self.assertIn("[hypotese]", plan.targets[0].fps_provenance)
        self.assertFalse(plan.write_allowed)
        report = mp.execute_plan(plan, self.resolve)
        self.assertEqual(report.refused, "mapping_unverified")
        self.assertEqual(self.writes(), [])
        self.assertEqual(mpi.markers, {})


class MarkerStateTests(Base):
    def test_existing_manual_marker_is_preserved_and_blocks_frame(self):
        p = self.world.file("a.wav", [cue(1, 0, "Intro"), cue(2, 48000, "Del 2")])
        manual = {"color": "Red", "name": "Intro", "note": "", "duration": 1, "customData": ""}
        mpi = fr.FakeMediaPoolItem("MPI-A", p, markers={0: manual})
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]])
        plan = self.preview()
        self.assertEqual(self.statuses(plan), [["occupied", "pending"]])
        report = mp.execute_plan(plan, self.resolve)
        self.assertEqual(report.totals()["created"], 1)
        self.assertEqual(report.totals()["occupied"], 1)
        self.assertEqual(mpi.markers[0], manual)

    def test_second_import_is_already_imported(self):
        p = self.world.file("a.wav", [cue(1, 0), cue(2, 48000)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]])
        mp.execute_plan(self.preview(), self.resolve)
        n = len(self.writes())
        plan2 = self.preview()
        self.assertEqual(self.statuses(plan2), [["already_imported", "already_imported"]])
        self.assertFalse(plan2.write_allowed)
        report = mp.execute_plan(plan2, self.resolve)
        self.assertEqual(len(self.writes()), n)
        self.assertEqual(report.refused, "nothing_pending")

    def test_tag_on_other_frame_is_reported_not_moved(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        tmp = self.world.reader(p)
        tag = mp.make_tag(tmp.source_id, tmp.cues[0])
        mpi = fr.FakeMediaPoolItem("MPI-A", p, markers={30: {"name": "x", "customData": tag}})
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]])
        plan = self.preview()
        self.assertEqual(self.statuses(plan), [["tag_elsewhere"]])
        mp.execute_plan(plan, self.resolve)
        self.assertEqual(self.writes(), [])
        self.assertEqual(list(mpi.markers), [30])

    def test_without_custom_data_roundtrip_occupancy_only(self):
        mp.VERIFIED_PROFILES[VERSION] = dict(PROFILE, custom_data_roundtrip=False)
        p = self.world.file("a.wav", [cue(1, 0)])
        tmp = self.world.reader(p)
        tag = mp.make_tag(tmp.source_id, tmp.cues[0])
        mpi = fr.FakeMediaPoolItem("MPI-A", p, markers={0: {"name": "Cue 1", "customData": tag}})
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]])
        self.assertEqual(self.statuses(self.preview()), [["occupied"]])

    def test_collision_lowest_offset_then_cue_id_wins(self):
        # 960 og 0 gir begge frame 0 ved 25 fps (960 = 0,5 -> partall 0)
        p = self.world.file("a.wav", [cue(9, 960, "Senere"), cue(3, 0, "Tidlig"), cue(2, 0, "Lavest ID")])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]])
        plan = self.preview()
        by_id = dict((c.cue.cue_id, c) for c in plan.targets[0].candidates)
        self.assertEqual(by_id[2].status, "pending")
        self.assertEqual(by_id[3].status, "collision")
        self.assertEqual(by_id[9].status, "collision")
        mp.execute_plan(plan, self.resolve)
        self.assertEqual(mpi.markers[0]["name"], "Lavest ID")

    def test_marker_read_failure_blocks_target(self):
        p = self.world.file("a.wav", [cue(1, 0)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        mpi.get_markers_result = "ikke en dict"
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]])
        self.assertEqual(self.preview().targets[0].blocked, "marker_read_failed")

    def test_out_of_bounds_is_not_clamped(self):
        # frame_count 3821 @ 48 kHz og 25 fps -> øvre grense 1,99 frames; cue 3820 runder til 2
        p = self.world.file("a.wav", [cue(1, 3820), cue(2, 4000)], frame_count=3821)
        self.make([[fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("MPI-A", p))]])
        self.assertEqual(self.statuses(self.preview()), [["out_of_bounds", "invalid_cue"]])


class WriteOutcomeTests(Base):
    def _two_targets(self, add_result_a):
        pa = self.world.file("a.wav", [cue(1, 0), cue(2, 48000), cue(3, 96000)])
        pb = self.world.file("b.wav", [cue(1, 0)])
        a = fr.FakeMediaPoolItem("MPI-A", pa, add_result=add_result_a)
        b = fr.FakeMediaPoolItem("MPI-B", pb)
        self.make([[fr.FakeTimelineItem("TI-1", a), fr.FakeTimelineItem("TI-2", b)]])
        return a, b

    def test_false_is_rejected_and_independent_target_continues(self):
        a, b = self._two_targets(False)
        report = mp.execute_plan(self.preview(), self.resolve)
        counts = dict((t.target_id, c) for t, c in report.targets)
        self.assertEqual(counts["MPI-A"]["rejected"], 1)
        self.assertEqual(counts["MPI-A"]["unprocessed"], 2)
        self.assertEqual(counts["MPI-A"]["created"], 0)
        self.assertEqual(counts["MPI-B"]["created"], 1)
        self.assertEqual(len([w for w in self.writes() if w[1] == "MPI-A"]), 1, "ingen retry")

    def test_none_is_uncertain_with_lookup(self):
        a, b = self._two_targets(None)
        report = mp.execute_plan(self.preview(), self.resolve)
        tp = [t for t, _ in report.targets if t.target_id == "MPI-A"][0]
        self.assertEqual(tp.candidates[0].status, "uncertain")
        self.assertIn("ingen markør ved oppslag", tp.candidates[0].detail)
        self.assertEqual(report.totals()["created"], 1)  # bare MPI-B

    def test_exception_is_uncertain(self):
        a, b = self._two_targets(RuntimeError("bro brutt"))
        report = mp.execute_plan(self.preview(), self.resolve)
        tp = [t for t, _ in report.targets if t.target_id == "MPI-A"][0]
        self.assertEqual(tp.candidates[0].status, "uncertain")
        self.assertIn("unntak", tp.candidates[0].detail)

    def test_truthy_non_bool_is_not_counted_as_created(self):
        a, b = self._two_targets(lambda item, frame: 1)
        report = mp.execute_plan(self.preview(), self.resolve)
        counts = dict((t.target_id, c) for t, c in report.targets)
        self.assertEqual(counts["MPI-A"]["created"], 0)
        self.assertEqual(counts["MPI-A"]["uncertain"], 1)

    def test_marker_appearing_between_preview_and_write_is_respected(self):
        p = self.world.file("a.wav", [cue(1, 0)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi)]])
        plan = self.preview()
        mpi.markers[0] = {"name": "Manuell", "customData": ""}
        report = mp.execute_plan(plan, self.resolve)
        self.assertEqual(report.totals()["occupied"], 1)
        self.assertEqual(mpi.markers[0]["name"], "Manuell")
        self.assertEqual(self.writes(), [])


class StaleContextTests(Base):
    def setUp(self):
        super().setUp()
        self.path = self.world.file("a.wav", [cue(1, 0), cue(2, 48000)])
        self.mpi = fr.FakeMediaPoolItem("MPI-A", self.path)
        self.make([[fr.FakeTimelineItem("TI-1", self.mpi)]])
        self.plan = self.preview()

    def assert_refused_without_writes(self, report):
        self.assertEqual(report.refused, "stale_context")
        self.assertEqual(self.writes(), [])
        self.assertEqual(self.mpi.markers, {})

    def test_project_switch(self):
        other_tl = fr.FakeTimeline("TL-1", tracks=self.timeline.tracks)
        self.resolve.pm.project = fr.FakeProject("PRJ-2", timeline=other_tl)
        self.assert_refused_without_writes(mp.execute_plan(self.plan, self.resolve))

    def test_timeline_switch(self):
        self.project.timeline = fr.FakeTimeline("TL-2", tracks=self.timeline.tracks)
        self.assert_refused_without_writes(mp.execute_plan(self.plan, self.resolve))

    def test_file_changed(self):
        with open(self.path, "ab") as f:
            f.write(b"endret")
        self.assert_refused_without_writes(mp.execute_plan(self.plan, self.resolve))

    def test_fps_changed(self):
        self.project.fps = "24"
        self.mpi.fps = "24"
        self.assert_refused_without_writes(mp.execute_plan(self.plan, self.resolve))

    def test_target_set_changed(self):
        self.timeline.tracks.append([fr.FakeTimelineItem("TI-9", fr.FakeMediaPoolItem("MPI-Z", self.path))])
        self.assert_refused_without_writes(mp.execute_plan(self.plan, self.resolve))

    def test_double_click_uses_preview_once(self):
        first = mp.execute_plan(self.plan, self.resolve)
        n = len(self.writes())
        second = mp.execute_plan(self.plan, self.resolve)
        self.assertEqual(first.totals()["created"], 2)
        self.assertEqual(second.refused, "preview_used")
        self.assertEqual(len(self.writes()), n)

    def test_context_change_during_import_stops_remaining(self):
        calls = {"n": 0}

        def ids(_resolve):
            calls["n"] += 1
            return ("PRJ-1", "TL-1") if calls["n"] == 1 else ("PRJ-2", "TL-1")

        report = mp.execute_plan(self.plan, self.resolve, ids=ids)
        self.assertEqual(report.aborted, "stale_context")
        self.assertEqual(report.totals()["created"], 1)
        self.assertEqual(report.totals()["unprocessed"], 1)


class InstanceModeTests(Base):
    def test_source_absolute_with_trim_and_nonzero_timeline_start(self):
        p = self.world.file("a.wav", [cue(1, 0), cue(2, 48000 * 4), cue(3, 48000 * 20)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        # Venstre trim 50 frames (2 s), varighet 300 frames, start langt ut på tidslinjen
        ti = fr.FakeTimelineItem("TI-1", mpi, start=86400 + 1000, duration=300, left=50)
        self.make([[ti]])
        plan = self.preview(include_instances=True)
        inst = [t for t in plan.targets if t.kind == "instance"][0]
        self.assertEqual([c.frame for c in inst.candidates], [0, 100, 500])
        self.assertEqual([c.status for c in inst.candidates], ["out_of_bounds", "pending", "out_of_bounds"])
        mp.execute_plan(plan, self.resolve)
        self.assertEqual(sorted(ti.markers), [100])
        self.assertEqual(sorted(mpi.markers), [0, 100, 500])

    def test_trim_boundaries_are_half_open(self):
        # left=50, varighet=300: synlig område er [50, 350)
        p = self.world.file("a.wav", [cue(i, f * 1920) for i, f in enumerate((49, 50, 349, 350), 1)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi, duration=300, left=50)]])
        inst = [t for t in self.preview(True).targets if t.kind == "instance"][0]
        self.assertEqual([c.status for c in inst.candidates],
                         ["out_of_bounds", "pending", "pending", "out_of_bounds"])

    def test_unknown_instance_mapping_never_writes(self):
        mp.VERIFIED_PROFILES[VERSION] = dict(PROFILE, instance={"mapping": "clip_relative_left_offset"})
        p = self.world.file("a.wav", [cue(1, 48000)])
        ti = fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("MPI-A", p))
        self.make([[ti]])
        plan = self.preview(True)
        self.assertEqual(plan.targets[1].write_blocked, "instance_mapping_unverified")
        mp.execute_plan(plan, self.resolve)
        self.assertEqual(ti.markers, {})

    def test_untrimmed_instance(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi, left=0, duration=1000)]])
        inst = [t for t in self.preview(True).targets if t.kind == "instance"][0]
        self.assertEqual(inst.candidates[0].frame, 25)

    def test_unknown_speed_blocks_instance_only(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi, speed=None)],
                   [fr.FakeTimelineItem("TI-2", mpi, speed=50.0)]])
        plan = self.preview(True)
        kinds = [(t.kind, t.blocked) for t in plan.targets]
        self.assertEqual(kinds, [("mediapool", None), ("instance", "speed_unknown"),
                                 ("instance", "speed_unknown")])

    def test_trim_conflict_and_subframe(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        self.make([[fr.FakeTimelineItem("TI-1", mpi, left=10, source_start=12)],
                   [fr.FakeTimelineItem("TI-2", mpi, left=10.5, source_start=10.5)]])
        blocked = [t.blocked for t in self.preview(True).targets if t.kind == "instance"]
        self.assertEqual(blocked, ["trim_conflict", "subframe_trim"])

    def test_source_start_rounded_down_is_not_a_conflict(self):
        # Målt i Resolve 21.2.0.6: trim 58 (2,32 s ved 25 fps) rapporteres som kildeframe 57
        p = self.world.file("a.wav", [cue(1, 48000 * 2), cue(2, 58 * 1920), cue(3, 48000 * 20)])
        ti = fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("MPI-A", p), left=58.0, source_start=57)
        self.make([[ti]])
        plan = self.preview(True)
        inst = [t for t in plan.targets if t.kind == "instance"][0]
        self.assertIsNone(inst.blocked)
        self.assertEqual([(c.frame, c.status) for c in inst.candidates],
                         [(50, "out_of_bounds"), (58, "pending"), (500, "pending")])
        mp.execute_plan(plan, self.resolve)
        self.assertEqual(sorted(ti.markers), [58, 500])

    def test_source_start_tolerance_is_one_sided(self):
        p = self.world.file("a.wav", [cue(1, 48000 * 10)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        starts = (56, 57, 58, 59)
        self.make([[fr.FakeTimelineItem(f"TI-{n}", mpi, left=58, source_start=n) for n in starts]])
        blocked = [t.blocked for t in self.preview(True).targets if t.kind == "instance"]
        self.assertEqual(blocked, ["trim_conflict", None, None, "trim_conflict"])

    def test_source_start_uses_clip_fps(self):
        # 2 s trim: 50 frames i en 25 fps tidslinje, 48 i et klipp med 24 fps
        p = self.world.file("a.wav", [cue(1, 48000 * 10)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p, fps="24")
        self.make([[fr.FakeTimelineItem("TI-1", mpi, left=50, source_start=48),
                    fr.FakeTimelineItem("TI-2", mpi, left=50, source_start=50)]],
                  project_fps="24", timeline_fps="25")
        blocked = [t.blocked for t in self.preview(True).targets if t.kind == "instance"]
        self.assertEqual(blocked, [None, "trim_conflict"])

    def test_instance_mode_off_by_default(self):
        p = self.world.file("a.wav", [cue(1, 48000)])
        mpi = fr.FakeMediaPoolItem("MPI-A", p)
        ti = fr.FakeTimelineItem("TI-1", mpi)
        self.make([[ti]])
        plan = self.preview()
        self.assertEqual([t.kind for t in plan.targets], ["mediapool"])
        mp.execute_plan(plan, self.resolve)
        self.assertEqual(ti.markers, {})
        self.assertNotIn("ti.AddMarker", [w[0] for w in fr.WRITES])


class ReportTextTests(Base):
    def test_report_and_rows_render(self):
        p = self.world.file("a.wav", [cue(1, 0, "Æøå")])
        self.make([[fr.FakeTimelineItem("TI-1", fr.FakeMediaPoolItem("MPI-A", p))]])
        plan = self.preview()
        rows = mp.plan_rows(plan)
        self.assertTrue(any("Æøå" in r[1] for r in rows))
        text = mp.describe_report(mp.execute_plan(plan, self.resolve))
        self.assertIn("Opprettet 1", text)


class InstallHintTests(unittest.TestCase):
    def env(self, prefix, platform="darwin", exe="/x/Resolve"):
        return {"python": "3.10.11", "base_prefix": prefix, "executable": exe, "platform": platform}

    def test_framework_python_with_user_site(self):
        prefix = "/Library/Frameworks/Python.framework/Versions/3.10"
        cmd, _ = mp.wavinfo_install_hint(self.env(prefix), isfile=lambda p: True,
                                         user_site="/u/site", sys_path=["/u/site"],
                                         enable_user_site=True)
        self.assertEqual(cmd, '"/Library/Frameworks/Python.framework/Versions/3.10/bin/python3.10" '
                              '-m pip install --user "wavinfo>=4,<5"')

    def test_no_command_without_user_site_on_path(self):
        prefix = "/Library/Frameworks/Python.framework/Versions/3.10"
        cmd, why = mp.wavinfo_install_hint(self.env(prefix), isfile=lambda p: True,
                                           user_site="/u/site", sys_path=[], enable_user_site=True)
        self.assertIsNone(cmd)

    def test_resolvepython_gets_no_command(self):
        cmd, why = mp.wavinfo_install_hint(
            self.env("/Applications/DaVinci Resolve/x/ResolvePython"), isfile=lambda p: True,
            user_site="/u", sys_path=["/u"], enable_user_site=True)
        self.assertIsNone(cmd)
        self.assertIn("ResolvePython", why)

    def test_windows_powershell(self):
        cmd, _ = mp.wavinfo_install_hint(self.env(r"C:\Python310", platform="win32"),
                                         isfile=lambda p: True, user_site="u", sys_path=["u"],
                                         enable_user_site=True)
        self.assertTrue(cmd.startswith("& '"))
        self.assertIn("'wavinfo>=4,<5'", cmd)

    def test_homebrew_unknown(self):
        cmd, _ = mp.wavinfo_install_hint(self.env("/opt/homebrew/opt/python@3.13"),
                                         isfile=lambda p: True, user_site="u", sys_path=["u"],
                                         enable_user_site=True)
        self.assertIsNone(cmd)


if __name__ == "__main__":
    unittest.main()
