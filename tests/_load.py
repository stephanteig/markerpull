"""Importer src/MarkerPull.py som modul uten Resolve-globals."""
import importlib
import os
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(REPO, "src")
if SRC not in sys.path:
    sys.path.insert(0, SRC)

mp = importlib.import_module("MarkerPull")


def wavinfo_available():
    try:
        import wavinfo  # noqa: F401
        return True
    except ImportError:
        return False
