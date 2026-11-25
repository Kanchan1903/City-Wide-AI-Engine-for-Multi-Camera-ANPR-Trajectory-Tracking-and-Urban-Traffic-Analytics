"""
Pytest configuration for the root-level tests/ directory.
Adds the project root (d:/SIH_2026) and the backend directory to sys.path
so that `from backend.services...` and `from services...` imports both work.
"""
import sys
import os

# Project root: d:\SIH_2026
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BACKEND = os.path.join(ROOT, "backend")

for p in [ROOT, BACKEND]:
    if p not in sys.path:
        sys.path.insert(0, p)
