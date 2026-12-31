"""Bygg- og installertester. Lua-delen kjøres med LuaJIT/fuscript hvis tilgjengelig,
alltid mot disponible tempmapper (aldri Resolves faktiske Scripts-mappe)."""

import importlib.util
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

from tests._load import REPO

BUILD = os.path.join(REPO, "scripts", "build_setup.py")
SRC = os.path.join(REPO, "src", "MarkerPull.py")
HARNESS = os.path.join(REPO, "tests", "lua", "setup_harness.lua")

spec = importlib.util.spec_from_file_location("build_setup", BUILD)
build_setup = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build_setup)


def find_lua():
    for cand in (os.environ.get("MARKERPULL_LUA"),
                 shutil.which("luajit"),
                 "/Applications/DaVinci Resolve/DaVinci Resolve.app/Contents/Libraries/Fusion/fuscript",
                 r"C:\Program Files\Blackmagic Design\DaVinci Resolve\fuscript.exe",
                 "/opt/resolve/libs/Fusion/fuscript"):
        if cand and os.path.isfile(cand):
            return cand
    return None


def lua_cmd(lua, script):
    if os.path.basename(lua).startswith("fuscript"):
        return [lua, "-l", "lua", script]
    return [lua, script]


class BuildTests(unittest.TestCase):
    def test_checked_in_installers_match_generator(self):
        for variant, v in build_setup.VARIANTS.items():
            with self.subTest(variant):
                src, known = build_setup.read_source(variant), build_setup.load_known(variant)
                lua, _, _ = build_setup.build_lua(variant, src, known)
                self.assertEqual(lua, build_setup.build_lua(variant, src, known)[0])
                with open(os.path.join(REPO, v["setup"]), "rb") as f:
                    self.assertEqual(f.read(), lua, "Kjør python3 scripts/build_setup.py")
                head = lua[:lua.index(b"M.PAYLOAD = ")] + lua[lua.index(b"-- ---- Plattform"):]
                self.assertNotIn(b"%%", head.replace(b"%%%%", b""), "malfelt som ikke er fylt ut")

    def test_variants_do_not_share_files_or_menu_names(self):
        for key in ("setup", "script", "menu"):
            self.assertEqual(len({v[key].lower() for v in build_setup.VARIANTS.values()}), 2, key)

    def test_delimiter_not_in_payload(self):
        for variant in build_setup.VARIANTS:
            content = build_setup.read_source(variant).decode("utf-8")
            level = build_setup.long_string_level(content)
            self.assertNotIn("]" + "=" * level + "]", content)
        self.assertEqual(build_setup.long_string_level("a ]=] b ]==] c"), 3)

    def test_no_pip_or_shell_in_installer(self):
        with open(os.path.join(REPO, "scripts", "setup_template.lua"), encoding="utf-8") as f:
            tpl = f.read()
        for bad in ("pip install", "--break-system-packages", "os.execute", "io.popen"):
            self.assertNotIn(bad, tpl)

    def test_source_has_unicode_and_lf_only(self):
        for variant in build_setup.VARIANTS:
            data = build_setup.read_source(variant)
            self.assertNotIn(b"\r", data)
            self.assertIn("æ".encode("utf-8"), data)

    def test_import_has_no_side_effects(self):
        out = subprocess.run([sys.executable, "-c", "import sys; sys.path.insert(0, 'src'); import MarkerPull"],
                             cwd=REPO, capture_output=True, text=True, timeout=30)
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertEqual(out.stdout, "")

    def test_cli_read_wav_is_explicit_and_read_only(self):
        from tests.wavgen import write_wav
        tmp = tempfile.mkdtemp(prefix="markerpull cli ")
        try:
            p = write_wav(os.path.join(tmp, "a.wav"), 4800, cues=[(1, 0)], labels={1: "Hei"})
            before = os.stat(p).st_mtime_ns
            out = subprocess.run([sys.executable, SRC, "--read-wav", p], capture_output=True,
                                 text=True, timeout=30)
            self.assertEqual(out.returncode, 0, out.stderr)
            self.assertEqual(os.stat(p).st_mtime_ns, before)
            bad = subprocess.run([sys.executable, SRC, "--ukjent"], capture_output=True, text=True,
                                 timeout=30)
            self.assertEqual(bad.returncode, 2)
        finally:
            shutil.rmtree(tmp, ignore_errors=True)


class InstallerScenarios:
    """Samme scenarier for begge installerne."""
    variant = None

    def historic(self):
        raise NotImplementedError

    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="markerpull lua ")
        self.home = os.path.join(self.tmp, "Brukær med mellomrom")
        os.makedirs(self.home)
        self.out = os.path.join(self.tmp, "out")
        os.makedirs(self.out)
        self.script = build_setup.VARIANTS[self.variant]["script"]
        old = self.historic()
        self.old_path = os.path.join(self.tmp, "old")
        with open(self.old_path, "wb") as f:
            f.write(old)
        # Symlenke-scenario
        self.linkdir = ""
        if hasattr(os, "symlink") and not sys.platform.startswith("win"):
            self.linkdir = os.path.join(self.tmp, "lenke", "Fusion", "Scripts", "Utility")
            os.makedirs(self.linkdir)
            self.link_target = os.path.join(self.tmp, "ekte-mål")
            with open(self.link_target, "wb") as f:
                f.write(old)
            os.symlink(self.link_target, os.path.join(self.linkdir, self.script))
        self.old = old

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_installer_scenarios(self):
        env = dict(os.environ, MP_SETUP=os.path.join(REPO, build_setup.VARIANTS[self.variant]["setup"]),
                   MP_NAME=self.script,
                   MARKERPULL_SETUP_TEST="1", MP_OUT=self.out, MP_OLD=self.old_path, MP_HOME=self.home,
                   MP_LINKDIR=self.linkdir)
        # umask 0 som i Resolve/fuscript: installereren må selv sette 0644
        preexec = (lambda: os.umask(0)) if os.name == "posix" else None
        proc = subprocess.run(lua_cmd(find_lua(), HARNESS), env=env, capture_output=True,
                              text=True, timeout=120, preexec_fn=preexec)
        lines = proc.stdout.splitlines()
        fails = [l for l in lines if l.startswith("FAIL ")]
        self.assertFalse(fails, proc.stdout + proc.stderr)
        self.assertIn("FAILURES 0", lines, proc.stdout + proc.stderr)
        # Payload ekstrahert fra Lua er byte-identisk med kilden
        with open(os.path.join(self.out, "payload"), "rb") as f:
            payload = f.read()
        self.assertEqual(payload, build_setup.read_source(self.variant))
        # Lua-hash == Python-hash
        lua_hash = [l.split()[1] for l in lines if l.startswith("LUAHASH")][0]
        self.assertEqual(lua_hash, build_setup.payload_hash(payload))
        # Ingen filer i Scripts-mappen utover MarkerPull (backup ligger utenfor)
        utility = os.path.join(self.home, "Library", "Application Support", "Blackmagic Design",
                               "DaVinci Resolve", "Fusion", "Scripts", "Utility")
        self.assertEqual(os.listdir(utility), [])
        if os.name == "posix":
            # Backups (unntatt den med simulert chmod-feil) og installert fil er ikke
            # skrivbare for andre selv med umask 0
            backups = os.path.join(self.home, "Library", "Application Support",
                                   "Blackmagic Design", "DaVinci Resolve", "MarkerPull Backups")
            skip = {l.split(" ", 1)[1] for l in lines if l.startswith("MODEFAILBACKUP ")}
            modes = [os.stat(os.path.join(backups, n)).st_mode & 0o777
                     for n in os.listdir(backups) if os.path.join(backups, n) not in skip]
            self.assertTrue(modes)
            self.assertTrue(all(m & 0o022 == 0 for m in modes), [oct(m) for m in modes])
            if self.linkdir:
                installed = os.path.join(self.linkdir, self.script)
                self.assertEqual(os.stat(installed).st_mode & 0o777, 0o644)
        if self.linkdir:
            link = os.path.join(self.linkdir, self.script)
            self.assertFalse(os.path.islink(link), "lenken erstattes av vanlig fil")
            with open(self.link_target, "rb") as f:
                self.assertEqual(f.read(), self.old, "lenkemålet skal være urørt")


def git_show(spec):
    return subprocess.run(["git", "-C", REPO, "show", spec], capture_output=True, check=True).stdout


@unittest.skipUnless(find_lua(), "LuaJIT/fuscript ikke tilgjengelig")
class PythonInstallerTests(InstallerScenarios, unittest.TestCase):
    variant = "python"

    def historic(self):
        # b3cbd6f installert av forrige generator (kilde + "\n")
        return git_show("b3cbd6f:src/MarkerPull.py") + b"\n"


@unittest.skipUnless(find_lua(), "LuaJIT/fuscript ikke tilgjengelig")
class LuaInstallerTests(InstallerScenarios, unittest.TestCase):
    variant = "lua"

    def historic(self):
        return git_show("f3d1df6:src/MarkerPull.lua")  # 3.0.0, kopiert inn for hånd


if __name__ == "__main__":
    unittest.main()
