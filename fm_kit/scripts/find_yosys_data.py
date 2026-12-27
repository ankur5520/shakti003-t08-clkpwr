#!/usr/bin/env python3
"""Locate the Yosys simulation models (native, OSS CAD Suite or pip/pipx yowasp)."""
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
# pip/pipx "yowasp-yosys" keeps its data inside its Python package.
if exe and Path(exe).name.startswith("yowasp-"):
    for py in sorted(Path(exe).resolve().parent.glob("python3*")) + [Path(exe).resolve().parent / "python"]:
        try:
            d = subprocess.check_output([str(py), "-c", "import yowasp_yosys,os;print(os.path.dirname(yowasp_yosys.__file__))"], text=True).strip()
            candidates.append(Path(d) / "share")
            break
        except (subprocess.SubprocessError, OSError):
            continue
    try:
        import yowasp_yosys
        candidates.append(Path(yowasp_yosys.__file__).parent / "share")
    except ImportError:
        pass
for item in candidates:
    if (item/"ice40/cells_sim.v").is_file():
        print(item.resolve());break
