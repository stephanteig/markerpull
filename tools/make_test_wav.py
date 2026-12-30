#!/usr/bin/env python3
"""Lag en syntetisk 48 kHz test-WAV for Fase 0-målinger.

Filen inneholder stillhet med korte klikk (impulser) nøyaktig på hver cue, slik at
markørplassering kan sammenlignes visuelt mot bølgeformen i Resolve. Ingen kundelyd.

    python3 tools/make_test_wav.py UTFIL.wav [--seconds 60]

Cue-ID, sample offset og forventet frame for 24, 25, 23.976 og 29.97 skrives til stdout.
"""

import argparse
import struct
from fractions import Fraction

SR = 48000
RATES = {"24": Fraction(24), "25": Fraction(25), "23.976": Fraction(24000, 1001),
         "29.97": Fraction(30000, 1001)}


def cue_plan(seconds):
    total = seconds * SR
    return [
        (1, 0, "Start frame 0"),
        (2, SR * 2, "To sekunder"),
        (3, SR * 5 + 960, "5 s + halv frame ved 25"),
        (4, SR * 10 + 1, "Ti sekunder + 1 sample"),
        (5, SR * 20, "Kapittel æøå"),
        (6, SR * 30 + 24000, "30,5 sekunder"),
        (7, total - SR // 10, "Nær slutt"),
    ]


def nearest(offset, fps):
    return int(round(Fraction(offset) * fps / SR))


def build(seconds):
    total = seconds * SR
    samples = bytearray(total * 2)
    cues = cue_plan(seconds)
    for _, off, _ in cues:
        for i in range(48):  # 1 ms klikk
            if off + i < total:
                struct.pack_into("<h", samples, (off + i) * 2, 20000 if i % 2 == 0 else -20000)
    fmt = struct.pack("<HHIIHH", 1, 1, SR, SR * 2, 2, 16)

    def chunk(ident, payload):
        return ident + struct.pack("<I", len(payload)) + payload + (b"\0" if len(payload) % 2 else b"")

    cue_payload = struct.pack("<I", len(cues))
    for cid, off, _ in cues:
        cue_payload += struct.pack("<II4sIII", cid, off, b"data", 0, 0, off)
    adtl = b"adtl"
    for cid, _, label in cues:
        adtl += chunk(b"labl", struct.pack("<I", cid) + label.encode("utf-8") + b"\0")
    body = chunk(b"fmt ", fmt) + chunk(b"data", bytes(samples)) + chunk(b"cue ", cue_payload) + chunk(b"LIST", adtl)
    return b"RIFF" + struct.pack("<I", 4 + len(body)) + b"WAVE" + body, cues


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--seconds", type=int, default=60)
    args = ap.parse_args()
    data, cues = build(args.seconds)
    with open(args.out, "wb") as f:
        f.write(data)
    print(f"Skrev {args.out} ({args.seconds} s, {SR} Hz, mono 16-bit)")
    print("cue  offset      " + "  ".join(f"{k:>7}" for k in RATES) + "  label")
    for cid, off, label in cues:
        frames = "  ".join(f"{nearest(off, fps):>7}" for fps in RATES.values())
        print(f"{cid:>3}  {off:>9}   {frames}  {label}")


if __name__ == "__main__":
    main()
