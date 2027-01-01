"""Install runtime dependencies without replacing existing add-ons."""

import argparse
import hashlib
import io
import re
import shutil
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.request import urlopen
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
SEEDPATH_URL = "https://github.com/btfranklin/seedpath/releases/download/v0.1.0/seedpath-godot-0.1.0.zip"
SEEDPATH_SHA256 = "c4bbf4190830b251b68d5f33cfd6ed3283bdebd2335cb81baeab63efa522785e"
# Use the tested source snapshot until a release includes resolved identities.
REVISION = "c88bc8226b2e36f11eeb97434c57078f220ef31f"
FACES_URL = f"https://codeload.github.com/btfranklin/btfaces/zip/{REVISION}"
FACES_SHA256 = "4150d3b31d34e8e7a0d988b841897e0aae526870c481dd638769a31bf50aba18"


def addon_digest(folder):
    # GitHub can recompress source archives. Verify the installed files.
    digest = hashlib.sha256()
    for path in sorted(folder.rglob("*")):
        if path.is_file():
            digest.update(path.relative_to(folder).as_posix().encode() + b"\0")
            digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def install(name, script, url, archive):
    target = ROOT / "addons" / name
    if (target / script).is_file():
        if name == "btfaces":
            source = (target / script).read_text()
            portrait = target / "portrait.gd"
            age = re.search(r'"age_years"\s*:\s*\[\s*(\d+(?:\.\d+)?)', source)
            if (
                "const Articulated " not in source
                or "class Identity " not in source
                or "func generate_resolved(" not in source
                or "const Hairstyles " not in source
                or not portrait.is_file()
                or "func hair_cost(" not in portrait.read_text()
                or "func fit_headwear(" not in portrait.read_text()
                or "func sample_hair_motion(" not in portrait.read_text()
                or "var pigment_age:" not in source
                or "const History " not in source
                or not (target / "history_editor.gd").is_file()
                or not age
                or float(age[1]) > 6
            ):
                raise SystemExit(
                    "BTHumanoids needs BTFaces with resolved identities and articulated heads. "
                    "Move addons/btfaces outside the project and rerun setup to install it."
                )
            if addon_digest(target) != FACES_SHA256:
                print("Installed BTFaces differs from the tested revision. "
                      "See docs/development.md to refresh it safely.")
        print(f"Using existing {name}.")
        return
    if target.exists():
        raise SystemExit(f"Check the incomplete installation at {target}.")
    data = archive.read_bytes() if archive else urlopen(url, timeout=60).read()
    if name == "seedpath" and hashlib.sha256(data).hexdigest() != SEEDPATH_SHA256:
        raise SystemExit("Seedpath release checksum mismatch")
    with (
        TemporaryDirectory(prefix="bthumanoids-setup-") as tmp,
        ZipFile(io.BytesIO(data)) as package,
    ):
        package.extractall(tmp)
        source = Path(tmp) / "addons" / name
        if name == "btfaces":
            if not source.exists():
                source = Path(tmp) / f"btfaces-{REVISION}" / "addons/btfaces"
            if addon_digest(source) != FACES_SHA256:
                raise SystemExit("BTFaces add-on checksum mismatch")
        shutil.copytree(source, target)
    print(f"Installed {name} for Godot.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, help="Local Seedpath 0.1.0 Godot ZIP")
    parser.add_argument("--faces-archive", type=Path, help="Local BTFaces source or add-on ZIP")
    args = parser.parse_args()
    install("seedpath", "seedpath.gd", SEEDPATH_URL, args.archive)
    install("btfaces", "bt_faces.gd", FACES_URL, args.faces_archive)


if __name__ == "__main__":
    main()
