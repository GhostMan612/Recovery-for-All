# tools/generate_rfa_assets.py
# ============================================================
# As Above, So Below. As Within, So Without.
# The Future Dictates the Past and the Past is Always Present.
# ============================================================

"""Rebuild the generated RFA audio assets from the local toolchain.

SFX come from the Godot 4 asset vault's deterministic synthesizer; the calm BGM
loop comes from Toxic Creationz Studio's out-of-process stem worker in its
offline (no-network, no-model) mode. Both are mastered through the vault's
K-weighted LUFS normalizer before landing in assets/sounds/.

Usage:
    python tools/generate_rfa_assets.py

Paths can be overridden with RFA_VAULT_ROOT / RFA_TCS_ROOT; intermediates stay
in the system temp directory and are never committed.
"""

from __future__ import annotations

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
VAULT = Path(os.environ.get("RFA_VAULT_ROOT", r"C:\godot4-asset-vault"))
TCS = Path(os.environ.get("RFA_TCS_ROOT", r"C:\Toxic Creationz Studio"))
SOUNDS = ROOT / "assets" / "sounds"
STAGE = Path(tempfile.gettempdir()) / "rfa_asset_gen"


def _run(cmd: list[str]) -> None:
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(
            "generator failed:\n"
            + " ".join(cmd)
            + "\nstdout: "
            + result.stdout
            + "\nstderr: "
            + result.stderr
        )
    print(result.stdout.strip())


def vault_call(tool: str, name: str, arguments: dict) -> None:
    _run(
        [
            sys.executable,
            str(VAULT / "tools" / tool),
            "--call",
            name,
            "--args",
            json.dumps(arguments),
        ]
    )


def synthesize(name: str, spec: dict, *, peak: float, lufs: float, fade_ms: int) -> None:
    raw = STAGE / f"{name}_raw.wav"
    out = SOUNDS / f"{name}.wav"
    vault_call(
        "audio_studio_tools.py",
        "synthesize_sfx",
        {"spec": spec, "out_path": str(raw)},
    )
    vault_call(
        "audio_studio_tools.py",
        "master_audio",
        {
            "source_path": str(raw),
            "out_path": str(out),
            "target_peak_db": peak,
            "target_lufs_db": lufs,
            "soft_clip": True,
            "fade_ms": fade_ms,
        },
    )


def generate_ambient() -> None:
    raw = STAGE / "ambient_calm_raw.wav"
    out = SOUNDS / "ambient_calm.wav"
    _run(
        [
            sys.executable,
            str(TCS / "mcp" / "ai_audio_worker.py"),
            "--action",
            "generate",
            "--prompt",
            "calm warm ambient pad for a recovery companion, gentle and steady",
            "--duration",
            "10",
            "--output",
            str(raw),
            "--backend",
            "offline",
            "--key",
            "Am",
            "--bpm",
            "72",
        ]
    )
    vault_call(
        "audio_studio_tools.py",
        "master_audio",
        {
            "source_path": str(raw),
            "out_path": str(out),
            "target_peak_db": -3.0,
            "target_lufs_db": -20.0,
            "soft_clip": True,
            # Matched fades on both ends keep the loop seam click-free.
            "fade_ms": 40,
        },
    )


def main() -> None:
    STAGE.mkdir(parents=True, exist_ok=True)
    SOUNDS.mkdir(parents=True, exist_ok=True)
    synthesize(
        "pet_hatch",
        {
            "kind": "sweep",
            "duration": 0.42,
            "sample_rate": 44100,
            "seed": 11,
            "f0": 330,
            "f1": 990,
        },
        peak=-2.0,
        lufs=-18.0,
        fade_ms=6,
    )
    synthesize(
        "dresser_equip",
        {
            "kind": "impact",
            "duration": 0.24,
            "sample_rate": 44100,
            "seed": 23,
            "decay": 26.0,
        },
        peak=-2.0,
        lufs=-20.0,
        fade_ms=4,
    )
    generate_ambient()
    print(f"audio assets written to {SOUNDS}")


if __name__ == "__main__":
    main()
