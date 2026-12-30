import os
import shutil
import stat
import sys
import tempfile
import unittest

from tests._load import mp, wavinfo_available
from tests.wavgen import make_wav, write_wav

HAS_WAVINFO = wavinfo_available()


class _TmpDir(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="markerpull-test-æøå ")

    def tearDown(self):
        for root, dirs, files in os.walk(self.dir):
            for name in files:
                try:
                    os.chmod(os.path.join(root, name), stat.S_IRUSR | stat.S_IWUSR)
                except OSError:
                    pass
        shutil.rmtree(self.dir, ignore_errors=True)

    def path(self, name):
        return os.path.join(self.dir, name)


@unittest.skipUnless(HAS_WAVINFO, "wavinfo ikke installert i denne Python-en")
class WavinfoReaderTests(_TmpDir):
    def test_cue_at_zero_multiple_and_unicode(self):
        p = write_wav(self.path("a.wav"), 48000 * 10,
                      cues=[(1, 0), (2, 48000), (3, 96000)],
                      labels={1: "Intro", 2: "Kapittel æøå 🎙", 3: "  "})
        r = mp.read_wav_cues(p)
        self.assertEqual(r.status, "ok")
        self.assertEqual([c.cue_id for c in r.cues], [1, 2, 3])
        self.assertEqual([c.sample_offset for c in r.cues], [0, 48000, 96000])
        self.assertEqual(r.cues[0].label, "Intro")
        self.assertEqual(r.cues[1].label, "Kapittel æøå 🎙")
        # Blank label -> fallback etter rekkefølge, som før
        self.assertEqual(r.cues[2].label, "Marker 3")
        self.assertEqual(r.cues[2].label_source, "fallback")
        self.assertTrue(all(c.sample_rate == 48000 for c in r.cues))
        self.assertEqual(r.frame_count, 48000 * 10)

    def test_latin1_label_kept(self):
        p = write_wav(self.path("l.wav"), 4800, cues=[(1, 10)], labels={1: "Ærlig"},
                      label_encoding="latin-1")
        self.assertEqual(mp.read_wav_cues(p).cues[0].label, "Ærlig")

    def test_missing_label_fallback(self):
        p = write_wav(self.path("b.wav"), 4800, cues=[(5, 100), (9, 200)])
        r = mp.read_wav_cues(p)
        self.assertEqual([c.label for c in r.cues], ["Marker 1", "Marker 2"])

    def test_cue_near_end(self):
        p = write_wav(self.path("c.wav"), 48000, cues=[(1, 47999)])
        r = mp.read_wav_cues(p)
        self.assertEqual(r.status, "ok")
        self.assertEqual(r.cues[0].sample_offset, 47999)

    def test_no_cues_is_not_error(self):
        p = write_wav(self.path("d.wav"), 4800)
        r = mp.read_wav_cues(p)
        self.assertEqual(r.status, "no_cues")
        self.assertEqual(r.cues, ())

    def test_truncated_cue_chunk_is_read_failure(self):
        data = make_wav(4800, cues=[(1, 0), (2, 10)])
        # Kutt de siste bytene i cue-chunken (fila slutter midt i chunk)
        p = self.path("e.wav")
        with open(p, "wb") as f:
            f.write(data[:-10])
        r = mp.read_wav_cues(p)
        self.assertIn(r.status, ("read_failed",))

    def test_garbage_file(self):
        p = self.path("f.wav")
        with open(p, "wb") as f:
            f.write(b"dette er ikke en wav")
        self.assertEqual(mp.read_wav_cues(p).status, "read_failed")

    def test_missing_file(self):
        self.assertEqual(mp.read_wav_cues(self.path("finnes-ikke.wav")).status, "not_found")

    @unittest.skipIf(sys.platform.startswith("win") or os.geteuid() == 0, "chmod-test kun POSIX uten root")
    def test_unreadable_file(self):
        p = write_wav(self.path("g.wav"), 4800, cues=[(1, 0)])
        os.chmod(p, 0)
        self.assertIn(mp.read_wav_cues(p).status, ("unreadable", "read_failed"))

    def test_source_id_independent_of_path_and_labels(self):
        a = write_wav(self.path("x.wav"), 4800, cues=[(1, 0), (2, 10)], labels={1: "A"})
        b = write_wav(self.path("y kopi.wav"), 4800, cues=[(1, 0), (2, 10)], labels={1: "B"})
        c = write_wav(self.path("z.wav"), 4800, cues=[(1, 0), (2, 11)])
        ra, rb, rc = (mp.read_wav_cues(p) for p in (a, b, c))
        self.assertEqual(ra.source_id, rb.source_id)
        self.assertNotEqual(ra.source_id, rc.source_id)


class MissingWavinfoTests(_TmpDir):
    def test_missing_wavinfo_is_own_category(self):
        p = write_wav(self.path("a.wav"), 4800, cues=[(1, 0)])
        saved = sys.modules.get("wavinfo")
        sys.modules["wavinfo"] = None  # gjør import umulig
        try:
            r = mp.read_wav_cues(p)
        finally:
            if saved is not None:
                sys.modules["wavinfo"] = saved
            else:
                sys.modules.pop("wavinfo", None)
        self.assertEqual(r.status, "missing_wavinfo")


class CacheTests(_TmpDir):
    def test_reads_once_per_fingerprint_and_rereads_on_change(self):
        calls = []

        def fake_reader(path):
            calls.append(path)
            return mp.WavReadResult("no_cues", path)

        p = write_wav(self.path("a.wav"), 4800)
        cache = mp.CueCache(reader_fn=fake_reader)
        cache.get(p)
        cache.get(p)
        self.assertEqual(len(calls), 1)
        write_wav(p, 9600)  # endret størrelse -> nytt fingerprint
        cache.get(p)
        self.assertEqual(len(calls), 2)

    def test_missing_wavinfo_not_cached(self):
        calls = []

        def fake_reader(path):
            calls.append(path)
            return mp.WavReadResult("missing_wavinfo", path)

        p = write_wav(self.path("a.wav"), 4800)
        cache = mp.CueCache(reader_fn=fake_reader)
        cache.get(p)
        cache.get(p)
        self.assertEqual(len(calls), 2)


if __name__ == "__main__":
    unittest.main()
