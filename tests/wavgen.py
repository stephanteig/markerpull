"""Generer syntetiske RIFF/WAV-filer med cue- og labl-chunks for tester.

Kun stillhet og syntetiske metadata. Ingen kundelyd.
"""

import struct


def _chunk(ident, payload):
    pad = b"\x00" if len(payload) % 2 else b""
    return ident + struct.pack("<I", len(payload)) + payload + pad


def make_wav(frame_count, sample_rate=48000, channels=1, bits=16, cues=(), labels=None,
             label_encoding="utf-8"):
    """Bygg WAV-bytes.

    cues:   sekvens av (cue_id, sample_offset)
    labels: {cue_id: tekst}
    """
    block_align = channels * bits // 8
    fmt = struct.pack("<HHIIHH", 1, channels, sample_rate, sample_rate * block_align,
                      block_align, bits)
    body = _chunk(b"fmt ", fmt)
    body += _chunk(b"data", b"\x00" * (frame_count * block_align))
    if cues:
        cue_payload = struct.pack("<I", len(cues))
        for cue_id, offset in cues:
            cue_payload += struct.pack("<II4sIII", cue_id, offset, b"data", 0, 0, offset)
        body += _chunk(b"cue ", cue_payload)
    if labels:
        adtl = b"adtl"
        for cue_id, text in labels.items():
            adtl += _chunk(b"labl", struct.pack("<I", cue_id) + text.encode(label_encoding) + b"\x00")
        body += _chunk(b"LIST", adtl)
    return b"RIFF" + struct.pack("<I", 4 + len(body)) + b"WAVE" + body


def write_wav(path, *args, **kwargs):
    data = make_wav(*args, **kwargs)
    with open(path, "wb") as f:
        f.write(data)
    return path
