#!/usr/bin/env python3
"""Locate the simulation models in native Yosys or OSS CAD Suite installations."""
from pathlib import Path
import os, shutil, subprocess
exe = shutil.which(os.environ.get("YOSYS", "yosys"))
candidates = []
config = shutil.which("yosys-config")
if config:
    try:
        candidates.append(Path(subprocess.check_output([config,"--datdir"],text=True).strip()))
    except (subprocess.SubprocessError,OSError):
        pass
if exe:
    candidates += [Path(exe).resolve().parent.parent/"share"/"yosys",
                   Path(exe).resolve().parent/"../share/yosys"]
for item in candidates:
    if (item/"ice40/cells_sim.v").is_file():
        print(item.resolve());break
