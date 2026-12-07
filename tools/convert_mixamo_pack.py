"""Build the shared animation library using Godot's native Humanoid retargeting (.fbx/.glb/.gltf)."""

import argparse
import shutil
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / ".dream-loop/anim_sources"
SUPPORTED_EXTS = {".fbx", ".glb", ".gltf"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="Path to the Godot 4.7 console executable")
    parser.add_argument("--source", type=Path, default=WORK / "ual_cc0")
    parser.add_argument("--output", type=Path, default=ROOT / "assets/animations/town_npc_library.res")
    parser.add_argument("--only", type=str, default="", help="Optional single filename to convert")
    args = parser.parse_args()
    if args.only:
        candidate = args.source / args.only
        files = [candidate] if candidate.is_file() else []
    else:
        files = sorted(
            path for path in args.source.glob("*")
            if path.is_file() and path.suffix.lower() in SUPPORTED_EXTS
        )
    if not files:
        parser.error(f"No supported animation clips (.fbx/.glb/.gltf) in {args.source}")
    if args.output.suffix != ".res":
        parser.error("The output must use the .res extension")

    WORK.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="godot_npc_", dir=WORK) as temporary:
        project = Path(temporary)
        (project / "project.godot").write_text("config_version=5\n", encoding="utf-8", newline="\n")
        (project / "data/npc").mkdir(parents=True)
        (project / "clips").mkdir()
        shutil.copyfile(ROOT / "data/npc/mixamo_bone_map.tres", project / "data/npc/mixamo_bone_map.tres")
        shutil.copyfile(ROOT / "data/npc/ual_rigify_bone_map.tres", project / "data/npc/ual_rigify_bone_map.tres")
        shutil.copyfile(ROOT / "tools/build_npc_anim_library.gd", project / "build_npc_anim_library.gd")
        for file in files:
            shutil.copyfile(file, project / "clips" / file.name)
            if file.suffix.lower() == ".gltf":
                companion = file.with_suffix(".bin")
                if companion.is_file():
                    shutil.copyfile(companion, project / "clips" / companion.name)
        godot = [args.godot, "--headless", "--audio-driver", "Dummy", "--path", str(project),
                 "--log-file", str(project / "godot.log")]
        builder = ["--script", "res://build_npc_anim_library.gd", "--"]
        target = project / "town_npc_library.res"
        subprocess.run([*godot, *builder, "prepare", str(target)], check=True)
        subprocess.run([*godot, "--import"], check=True)
        subprocess.run([*godot, *builder, "build", str(target)], check=True)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(target, args.output)


if __name__ == "__main__":
    main()
