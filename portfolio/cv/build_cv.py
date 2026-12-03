#!/usr/bin/env python3
"""
Master CV Builder
Compiles the single ATS-optimized master PDF from master.tex without fabricating experience.

Output:
  portfolio/cv/Ajay_Patro_CV.pdf

Only this master PDF is used for applications and outreach. Role-specific variants are
intentionally not generated (see AGENTS.md H14).
"""

import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
CV_DIR = REPO_ROOT / "portfolio" / "cv"
MASTER_TEX = CV_DIR / "master.tex"
OUT_BUILD_DIR = CV_DIR / "out"
MASTER_PDF_DEST = CV_DIR / "Ajay_Patro_CV.pdf"


def compile_tex(tex_path: Path, dest_pdf: Path) -> bool:
    OUT_BUILD_DIR.mkdir(parents=True, exist_ok=True)
    temp_dir = OUT_BUILD_DIR / f"temp_{dest_pdf.stem}"
    temp_dir.mkdir(parents=True, exist_ok=True)

    build_tex = temp_dir / tex_path.name
    shutil.copy2(tex_path, build_tex)

    cmd = [
        "pdflatex",
        "-interaction=nonstopmode",
        "-output-directory", str(temp_dir),
        str(build_tex),
    ]

    res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    compiled_pdf = temp_dir / f"{tex_path.stem}.pdf"

    if compiled_pdf.exists() and res.returncode == 0:
        shutil.copy2(compiled_pdf, dest_pdf)
        shutil.rmtree(temp_dir, ignore_errors=True)
        return True

    print(f"Error compiling {tex_path.name}:", file=sys.stderr)
    print(res.stdout[-1000:], file=sys.stderr)
    return False


def build_master():
    if not MASTER_TEX.exists():
        print(f"Error: {MASTER_TEX} not found.", file=sys.stderr)
        sys.exit(1)

    print("=== BUILDING MASTER CV ===")
    print(f"Compiling {MASTER_TEX.name} -> {MASTER_PDF_DEST}...")
    if compile_tex(MASTER_TEX, MASTER_PDF_DEST):
        print("  Master CV compiled successfully.")
    else:
        print("  Master CV compilation failed.", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    build_master()
