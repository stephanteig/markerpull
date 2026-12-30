#!/usr/bin/env python3
"""Generer MarkerPull_Setup.lua ved å bygge inn src/MarkerPull.py som Lua long string.

Kjør fra hvor som helst:
    python3 scripts/build_setup.py              # bygg installer
    python3 scripts/build_setup.py --refresh-known
        # oppdater scripts/known_payloads.json fra git-historikken (krever git)

Generatoren er kilden. MarkerPull_Setup.lua skal aldri redigeres manuelt.
Utdata er deterministisk: samme kilde gir byte-identisk Lua.
"""

import json
import os
import re
import subprocess
import sys

REPO_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_PATH = os.path.join(REPO_DIR, "src", "MarkerPull.py")
OUT_PATH = os.path.join(REPO_DIR, "MarkerPull_Setup.lua")
KNOWN_PATH = os.path.join(REPO_DIR, "scripts", "known_payloads.json")
TEMPLATE_PATH = os.path.join(REPO_DIR, "scripts", "setup_template.lua")

# Må være identisk med M.hash i setup_template.lua.
_P1, _M1 = 31, 2147483629
_P2, _M2 = 131, 2147483587


def payload_hash(data):
    """To polynomiske hasher (mod primtall) som Lua 5.1 kan regne eksakt med doubles."""
    h1 = 0
    h2 = 0
    for b in data:
        h1 = (h1 * _P1 + b) % _M1
        h2 = (h2 * _P2 + b) % _M2
    return "%08x%08x" % (h1, h2)


def long_string_level(content):
    level = 1
    while ("]" + "=" * level + "]") in content:
        level += 1
    return level


def read_source():
    with open(SRC_PATH, "rb") as f:
        data = f.read()
    if b"\r" in data:
        raise SystemExit("src/MarkerPull.py inneholder CR; Lua long strings normaliserer linjeslutt.")
    data.decode("utf-8")  # må være gyldig UTF-8
    return data


def source_version(data):
    m = re.search(rb'^MARKERPULL_VERSION = "([^"]+)"', data, re.M)
    if not m:
        raise SystemExit("Fant ikke MARKERPULL_VERSION i kilden.")
    return m.group(1).decode("ascii")


def load_known():
    if not os.path.exists(KNOWN_PATH):
        return []
    with open(KNOWN_PATH, encoding="utf-8") as f:
        return json.load(f)["payloads"]


def lua_quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def build_lua(src_bytes, known):
    content = src_bytes.decode("utf-8")
    level = long_string_level(content)
    open_s, close_s = "[" + "=" * level + "[", "]" + "=" * level + "]"
    current_hash = payload_hash(src_bytes)
    entries = {}
    for k in known:
        entries.setdefault(k["hash"], k["label"])
    entries[current_hash] = f"denne versjonen ({source_version(src_bytes)})"
    known_lua = "\n".join(
        f"    [{lua_quote(h)}] = {lua_quote(label)}," for h, label in sorted(entries.items()))
    with open(TEMPLATE_PATH, encoding="utf-8") as f:
        template = f.read()
    # Den første linjeskiftet etter åpningsklammen hoppes over av Lua, slik at
    # payload blir nøyaktig lik kildefilen.
    payload_lua = open_s + "\n" + content + close_s
    out = (template
           .replace("%%VERSION%%", source_version(src_bytes))
           .replace("%%PAYLOAD_HASH%%", current_hash)
           .replace("%%KNOWN_HASHES%%", known_lua)
           .replace("%%PAYLOAD%%", payload_lua))
    return out.encode("utf-8"), level, current_hash


def refresh_known():
    """Hashes for alle historiske varianter av MarkerPull.py som kan være installert."""
    log = subprocess.run(["git", "-C", REPO_DIR, "log", "--format=%H %h %ad", "--date=short",
                          "--", "src/MarkerPull.py"], check=True, capture_output=True, text=True)
    current = payload_hash(read_source())
    payloads = []
    seen = set()
    for line in log.stdout.splitlines():
        full, short, date = line.split()
        blob = subprocess.run(["git", "-C", REPO_DIR, "show", f"{full}:src/MarkerPull.py"],
                              capture_output=True)
        if blob.returncode != 0:
            continue
        data = blob.stdout
        variants = [
            ("kildefil", data),
            # Tidligere generator la til en ekstra linjeskift før lukkeklammen.
            ("installer", data + b"\n"),
        ]
        for name, v in list(variants):
            variants.append((name + " CRLF", v.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")))
        for name, v in variants:
            h = payload_hash(v)
            if h in seen or h == current:
                continue
            seen.add(h)
            payloads.append({"hash": h, "label": f"MarkerPull {short} ({date}, {name})"})
    with open(KNOWN_PATH, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"note": "Generert av build_setup.py --refresh-known. Kjente, uendrede "
                           "MarkerPull-payloads som installereren kan oppgradere trygt.",
                   "payloads": payloads}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"Skrev {len(payloads)} kjente payloads til {KNOWN_PATH}")


def main(argv):
    if argv[:1] == ["--refresh-known"]:
        refresh_known()
        return 0
    src = read_source()
    lua, level, h = build_lua(src, load_known())
    with open(OUT_PATH, "wb") as f:
        f.write(lua)
    print(f"Generated: {OUT_PATH}")
    print(f"  {len(src):,} bytes of MarkerPull.py embedded (hash {h})")
    print(f"  Lua long string level: {level}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
