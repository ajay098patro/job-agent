#!/usr/bin/env python3
"""
Master CV Builder
Compiles the single ATS-optimized master PDF from the profile's master.tex.

Output path is read from portfolio/profile.json:
  cv.master_pdf, falling back to portfolio/cv/<First>_<Last>_CV.pdf

Only this master PDF is used for applications and outreach. Role-specific variants are
intentionally not generated (see AGENTS.md H14).
"""

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
CV_DIR = REPO_ROOT / "portfolio" / "cv"
PROFILE_JSON = REPO_ROOT / "portfolio" / "profile.json"
DEFAULT_MASTER_TEX = CV_DIR / "master.tex"
BUILD_DIR = CV_DIR / "out"


def die(message: str) -> None:
    print(f"Error: {message}", file=sys.stderr)
    sys.exit(1)


def load_profile() -> dict:
    if not PROFILE_JSON.exists():
        die(
            "portfolio/profile.json not found. Run ./init.sh and then type `init` "
            "in OpenCode to create your profile and CV."
        )
    try:
        return json.loads(PROFILE_JSON.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        die(f"portfolio/profile.json is not valid JSON: {exc}")


def slug(value: str) -> str:
    return re.sub(r"[^A-Za-z0-9]+", "_", value).strip("_")


def resolve_configured(value: str, default: Path) -> Path:
    """Resolve a profile-configured path, tolerating repo-root or portfolio/ prefixes."""
    if not value:
        return default
    direct = REPO_ROOT / value
    if direct.exists():
        return direct
    under_portfolio = REPO_ROOT / "portfolio" / value
    if under_portfolio.exists():
        return under_portfolio
    return direct


def resolve_master_paths(profile: dict) -> tuple[Path, Path]:
    cv = profile.get("cv") or {}
    tex = resolve_configured(cv.get("master_tex") or "", DEFAULT_MASTER_TEX)

    configured_pdf = cv.get("master_pdf") or cv.get("existing_pdf")
    if configured_pdf:
        pdf = resolve_configured(configured_pdf, CV_DIR / "CV.pdf")
    else:
        name = ((profile.get("identity") or {}).get("full_name") or "").strip()
        if not name:
            die(
                "profile.json has no identity.full_name, so the CV filename cannot be "
                "derived. Set cv.master_pdf or complete the profile first."
            )
        parts = [slug(p) for p in name.split() if p]
        pdf = CV_DIR / f"{'_'.join(parts)}_CV.pdf"

    return tex, pdf


def compile_tex(tex_path: Path, dest_pdf: Path) -> bool:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    temp_dir = BUILD_DIR / f"temp_{dest_pdf.stem}"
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
        dest_pdf.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(compiled_pdf, dest_pdf)
        shutil.rmtree(temp_dir, ignore_errors=True)
        return True

    print(f"Error compiling {tex_path.name}:", file=sys.stderr)
    print(res.stdout[-1500:], file=sys.stderr)
    return False


def build_master() -> None:
    if not shutil.which("pdflatex"):
        die("pdflatex not found. Install TeX Live (or a smaller LaTeX distribution) to build the CV.")

    profile = load_profile()
    tex_path, dest_pdf = resolve_master_paths(profile)

    if not tex_path.exists():
        template = CV_DIR / "master.template.tex"
        hint = (
            f"Copy {template.relative_to(REPO_ROOT)} to {tex_path.relative_to(REPO_ROOT)} "
            "and fill it from the profile, or run `init` in OpenCode."
            if template.exists()
            else "Run `init` in OpenCode to generate it from your profile."
        )
        die(f"{tex_path.relative_to(REPO_ROOT)} not found. {hint}")

    print("=== BUILDING MASTER CV ===")
    print(f"Compiling {tex_path.relative_to(REPO_ROOT)} -> {dest_pdf.relative_to(REPO_ROOT)}...")
    if not compile_tex(tex_path, dest_pdf):
        die("master CV compilation failed.")

    print(f"  Master CV compiled successfully: {dest_pdf.relative_to(REPO_ROOT)}")


if __name__ == "__main__":
    build_master()
