import unittest
from fractions import Fraction

from tests._load import mp


def expected_frame(offset, sr, num, den):
    """Uavhengig heltallsberegning: nærmeste frame, halvveis til partall."""
    n = offset * num
    d = sr * den
    q, r = divmod(n, d)
    if 2 * r > d:
        return q + 1
    if 2 * r == d:
        return q + (q % 2)
    return q


RATES = {
    "24": (24, 1),
    "25": (25, 1),
    "23.976": (24000, 1001),
    "29.97": (30000, 1001),
}


class ParseFpsTests(unittest.TestCase):
    def test_known_rates(self):
        self.assertEqual(mp.parse_fps("24")[0], Fraction(24))
        self.assertEqual(mp.parse_fps(25.0)[0], Fraction(25))
        self.assertEqual(mp.parse_fps("23.976")[0], Fraction(24000, 1001))
        self.assertEqual(mp.parse_fps(29.97)[0], Fraction(30000, 1001))
        self.assertEqual(mp.parse_fps("29.97 DF")[0], Fraction(30000, 1001))

    def test_missing_and_invalid(self):
        for raw in (None, "", False, "abc", "0", "-25"):
            fps, err, _ = mp.parse_fps(raw)
            self.assertIsNone(fps, raw)
            self.assertEqual(err, "fps_missing", raw)

    def test_unsupported_rate_has_no_fallback(self):
        fps, err, _ = mp.parse_fps("27.5")
        self.assertIsNone(fps)
        self.assertEqual(err, "fps_unsupported")

    def test_provenance_mentions_rational(self):
        _, _, prov = mp.parse_fps("23.976")
        self.assertIn("24000/1001", prov)


class FrameTests(unittest.TestCase):
    def test_zero_is_valid_frame(self):
        for name, (num, den) in RATES.items():
            self.assertEqual(mp.cue_to_frame(0, 48000, Fraction(num, den))[0], 0, name)

    def test_against_independent_calculation(self):
        offsets = [0, 1, 959, 960, 961, 1920, 2880, 48000, 48047, 48048, 96000, 1234567,
                   48000 * 3600 + 17, 48000 * 3600 * 3 - 1]
        for name, (num, den) in RATES.items():
            fps = Fraction(num, den)
            for off in offsets:
                got, exact = mp.cue_to_frame(off, 48000, fps)
                self.assertEqual(got, expected_frame(off, 48000, num, den), (name, off))
                self.assertEqual(exact, Fraction(off * num, 48000 * den))

    def test_ties_to_even(self):
        fps = Fraction(25)
        # 960 samples = 0,5 frame -> 0 ; 2880 = 1,5 -> 2 ; 4800 = 2,5 -> 2
        self.assertEqual(mp.cue_to_frame(960, 48000, fps)[0], 0)
        self.assertEqual(mp.cue_to_frame(2880, 48000, fps)[0], 2)
        self.assertEqual(mp.cue_to_frame(4800, 48000, fps)[0], 2)

    def test_ntsc_exact(self):
        self.assertEqual(mp.cue_to_frame(48048, 48000, Fraction(24000, 1001))[0], 24)
        self.assertEqual(mp.cue_to_frame(48048, 48000, Fraction(30000, 1001))[0], 30)

    def test_invalid_inputs(self):
        with self.assertRaises(ValueError):
            mp.cue_to_frame(-1, 48000, Fraction(25))
        with self.assertRaises(ValueError):
            mp.cue_to_frame(0, 0, Fraction(25))
        with self.assertRaises(ValueError):
            mp.cue_to_frame(0, 48000, 25.0)
        with self.assertRaises(ValueError):
            mp.cue_to_frame(1.5, 48000, Fraction(25))


class TagTests(unittest.TestCase):
    def test_roundtrip(self):
        cue = mp.Cue(7, 1234, 48000, "Æøå", "labl", 0)
        tag = mp.make_tag("abc123", cue)
        self.assertEqual(mp.parse_tag(tag), ("abc123", 7, 1234, 48000))
        self.assertNotIn("Æøå", tag)

    def test_foreign_custom_data(self):
        for raw in (None, "", "noe annet", "markerpull/1;src=x", "markerpull/2;src=a;cue=1;off=1;sr=1"):
            self.assertIsNone(mp.parse_tag(raw))


if __name__ == "__main__":
    unittest.main()
