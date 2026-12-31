#!/usr/bin/env python3
"""Generer én installer per versjon ved å bygge inn kildefilen som Lua long string:

    src/MarkerPull.lua -> MarkerPull_Setup_Lua.lua
    src/MarkerPull.py  -> MarkerPull_Setup_Python.lua

Kjør fra hvor som helst:
    python3 scripts/build_setup.py              # bygg begge installerne
    python3 scripts/build_setup.py --refresh-known
        # oppdater scripts/known_payloads.json fra git-historikken (krever git)

Generatoren er kilden. De genererte installerne skal aldri redigeres manuelt.
Utdata er deterministisk: samme kilde gir byte-identisk Lua.
"""

import json
import os
import re
import subprocess
import sys

REPO_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KNOWN_PATH = os.path.join(REPO_DIR, "scripts", "known_payloads.json")
TEMPLATE_PATH = os.path.join(REPO_DIR, "scripts", "setup_template.lua")

VARIANTS = {
    "lua": {
        "label": "Lua",
        "source": "src/MarkerPull.lua",
        "setup": "MarkerPull_Setup_Lua.lua",
        # Eget filnavn: to filer som begge het MarkerPull ville sett like ut i menyen.
        "script": "MarkerPull Lua.lua",
        "menu": "MarkerPull Lua",
        "version": rb'^M\.VERSION = "([^"]+)"',
        "other": "python",
        "runtime": "Lua-versjonen trenger verken Python eller wavinfo.",
    },
    "python": {
        "label": "Python",
        "source": "src/MarkerPull.py",
        "setup": "MarkerPull_Setup_Python.lua",
        "script": "MarkerPull.py",
        "menu": "MarkerPull",
        "version": rb'^MARKERPULL_VERSION = "([^"]+)"',
        "other": "lua",
        "runtime": "Python-versjonen trenger Python og wavinfo, som ikke installeres her. "
                   "Detaljer i MarkerPull-vinduet viser om de er på plass.",
    },
}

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


def read_source(variant):
    source = VARIANTS[variant]["source"]
    with open(os.path.join(REPO_DIR, source), "rb") as f:
        data = f.read()
    if b"\r" in data:
        raise SystemExit(f"{source} inneholder CR; Lua long strings normaliserer linjeslutt.")
    data.decode("utf-8")  # må være gyldig UTF-8
    return data


def source_version(variant, data):
    m = re.search(VARIANTS[variant]["version"], data, re.M)
    if not m:
        raise SystemExit(f"Fant ikke versjonsnummeret i {VARIANTS[variant]['source']}.")
    return m.group(1).decode("ascii")


def load_known(variant):
    if not os.path.exists(KNOWN_PATH):
        return []
    with open(KNOWN_PATH, encoding="utf-8") as f:
        return json.load(f)["payloads"][variant]


def lua_quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def build_lua(variant, src_bytes, known):
    content = src_bytes.decode("utf-8")
    level = long_string_level(content)
    open_s, close_s = "[" + "=" * level + "[", "]" + "=" * level + "]"
    current_hash = payload_hash(src_bytes)
    entries = {}
    for k in known:
        entries.setdefault(k["hash"], k["label"])
    version = source_version(variant, src_bytes)
    entries[current_hash] = f"denne versjonen ({version})"
    known_lua = "\n".join(
        f"    [{lua_quote(h)}] = {lua_quote(label)}," for h, label in sorted(entries.items()))
    with open(TEMPLATE_PATH, encoding="utf-8") as f:
        template = f.read()
    # Den første linjeskiftet etter åpningsklammen hoppes over av Lua, slik at
    # payload blir nøyaktig lik kildefilen.
    payload_lua = open_s + "\n" + content + close_s
    v = VARIANTS[variant]
    other = VARIANTS[v["other"]]
    values = {
        "SETUP_NAME": v["setup"], "SCRIPT_NAME": v["script"], "VARIANT": v["label"],
        "MENU_NAME": v["menu"], "RUNTIME_TEXT": v["runtime"],
        "OTHER_SCRIPT_NAME": other["script"], "OTHER_VARIANT": other["label"],
        "OTHER_MENU_NAME": other["menu"],
        "VERSION": version, "PAYLOAD_HASH": current_hash, "KNOWN_HASHES": known_lua,
    }
    out = template
    for key, value in values.items():
        out = out.replace(f"%%{key}%%", value)
    out = out.replace("%%PAYLOAD%%", payload_lua)  # sist, så kildekoden aldri tolkes som mal
    return out.encode("utf-8"), level, current_hash


def historic_payloads(variant):
    """Hashes for alle historiske varianter av kildefilen som kan være installert."""
    source = VARIANTS[variant]["source"]
    log = subprocess.run(["git", "-C", REPO_DIR, "log", "--format=%H %h %ad", "--date=short",
                          "--", source], check=True, capture_output=True, text=True)
    current = payload_hash(read_source(variant))
    payloads = []
    seen = set()
    for line in log.stdout.splitlines():
        full, short, date = line.split()
        blob = subprocess.run(["git", "-C", REPO_DIR, "show", f"{full}:{source}"],
                              capture_output=True)
        if blob.returncode != 0:
            continue
        data = blob.stdout
        copies = [("kildefil", data)]
        if variant == "python":
            # Tidligere generator la til en ekstra linjeskift før lukkeklammen.
            copies.append(("installer", data + b"\n"))
        for name, v in list(copies):
            copies.append((name + " CRLF", v.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")))
        for name, v in copies:
            h = payload_hash(v)
            if h in seen or h == current:
                continue
            seen.add(h)
            payloads.append({"hash": h, "label": f"MarkerPull {short} ({date}, {name})"})
    return payloads


def refresh_known():
    known = {variant: historic_payloads(variant) for variant in VARIANTS}
    with open(KNOWN_PATH, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"note": "Generert av build_setup.py --refresh-known. Kjente, uendrede "
                           "MarkerPull-payloads som installererne kan oppgradere trygt.",
                   "payloads": known}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    for variant, payloads in known.items():
        print(f"{variant}: skrev {len(payloads)} kjente payloads til {KNOWN_PATH}")


def main(argv):
    if argv[:1] == ["--refresh-known"]:
        refresh_known()
        return 0
    for variant, v in VARIANTS.items():
        src = read_source(variant)
        lua, level, h = build_lua(variant, src, load_known(variant))
        out_path = os.path.join(REPO_DIR, v["setup"])
        with open(out_path, "wb") as f:
            f.write(lua)
        print(f"Generated: {out_path}")
        print(f"  {len(src):,} bytes of {v['source']} embedded (hash {h}, long string level {level})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
