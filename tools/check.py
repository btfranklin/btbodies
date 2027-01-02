"""Validate BTHumanoids and run the installable ZIP in an isolated exported game."""

import argparse
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
ADDON = Path("addons/bthumanoids")
SEEDPATH = Path("addons/seedpath")
FACES = Path("addons/btfaces")
NOTICES = {
    ADDON: ("README.md", "LICENSE"),
    FACES: ("README.md", "LICENSE", "ICT-LICENSE.txt", "ICT-CREDITS.txt"),
    SEEDPATH: ("README.md", "LICENSE", "VERSION"),
}
RUNTIME = {".gd", ".uid", ".res", ".tres", ".gdshader", ".gdshaderinc"}
FAILURES = re.compile(
    r"\bERROR:|\bassertion failed|\bleaked\b|resources? still in use|RID allocations? of type",
    re.IGNORECASE,
)
SIGNATURE = re.compile(r"^BTHumanoids pose ([0-9a-f]{64})$", re.MULTILINE)


def godot(project, *arguments, marker=None):
    command = [os.environ.get("GODOT", "godot"), "--headless", "--path", str(project)]
    try:
        result = subprocess.run(
            [*command, *map(str, arguments)],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=300,
            check=False,
        )
    except subprocess.TimeoutExpired as error:
        print((error.stdout or b"").decode(errors="replace"))
        raise SystemExit(f"Godot timed out in {project} ({arguments})") from error
    output = result.stdout
    if (
        result.returncode
        or FAILURES.search(output)
        or (marker and marker not in output)
    ):
        raise SystemExit(f"Godot failed in {project} ({arguments})\n{output}")
    return output


def build_zip(project, work, tag):
    suffix = f"-{tag[1:]}" if tag else ""
    archive = work / f"bthumanoids-godot{suffix}.zip"
    with ZipFile(archive, "w", compression=ZIP_DEFLATED) as package:
        for folder, notices in NOTICES.items():
            for name in notices:
                package.write(project / folder / name, folder / name)
            for path in sorted((project / folder).rglob("*")):
                if path.is_file() and path.suffix in RUNTIME:
                    package.write(path, path.relative_to(project))
    return archive


def verify_install(archive, work):
    game = work / "game"
    shutil.copytree(
        ROOT / "tools/consumer", game, ignore=shutil.ignore_patterns(".gdignore")
    )
    (game / "project.godot.in").rename(game / "project.godot")
    shutil.copytree(ROOT / "examples/heads", game / "examples/heads")
    with ZipFile(archive) as package:
        package.extractall(game)
    godot(game, "--import")
    signature = SIGNATURE.search(godot(game))
    if not signature:
        raise SystemExit("The consumer did not produce a pose signature.")
    player = work / "player"
    player.mkdir()
    pack = player / "game.pck"
    godot(game, "--export-pack", "Linux", pack)
    godot(player, "--main-pack", pack, marker=signature.group())
    print(f"Verified {archive.name} in a clean project and exported game.")
    print(signature.group())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--output", type=Path, help="Copy the verified ZIP to this directory."
    )
    parser.add_argument("--tag", help="Name a release ZIP from its vX.Y.Z tag.")
    args = parser.parse_args()
    if args.tag is not None and not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", args.tag):
        parser.error("--tag must be vX.Y.Z")
    if not shutil.which("perfect-doc"):
        raise SystemExit("Install Perfect Doc to run the offline documentation check.")
    subprocess.run(
        ["perfect-doc", "--no-banner", "check", ".", "--offline"], cwd=ROOT, check=True
    )
    if not (ROOT / SEEDPATH / "seedpath.gd").is_file():
        raise SystemExit(
            "Install Seedpath with python3 tools/setup.py before checking."
        )
    if not (ROOT / "addons/btfaces/bt_faces.gd").is_file():
        raise SystemExit("Install BTFaces with python3 tools/setup.py before checking.")
    with tempfile.TemporaryDirectory(prefix="bthumanoids-check-") as temporary:
        work = Path(temporary)
        project = work / "project"
        shutil.copytree(
            ROOT,
            project,
            ignore=shutil.ignore_patterns(
                ".git", ".godot", ".venv", "__pycache__", "dist"
            ),
        )
        godot(project, "--import")
        for name in ("check_humanoids", "identity", "check_profiles", "check_activity", "check_movement", "check_supports", "check_action_skin", "check", "forms_check", "check_extremities", "check_structure", "check_heads", "check_elbow", "check_shoulder", "check_leg", "check_hand", "check_foot", "check_body", "check_human", "check_streaming", "check_contacts", "check_reach", "check_accessories", "check_outfit", "check_patterns", "check_cloth_motion", "check_wind", "workshop", "check_presets", "check_condition", "check_condition_pose", "check_condition_workshop", "check_history"):
            godot(
                project,
                "--script",
                f"res://tests/{name}.gd",
                marker=f"Completed {name}",
            )
            print(f"Passed {name}.")
        archive = build_zip(project, work, args.tag)
        verify_install(archive, work)
        if args.output:
            args.output.mkdir(parents=True, exist_ok=True)
            shutil.copy2(archive, args.output / archive.name)


if __name__ == "__main__":
    main()
