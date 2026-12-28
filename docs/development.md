# Development

## Check and package

Install Godot 4.8 or later, Python 3 and Perfect Doc. Run these from the
root of the checkout. The first command preserves an existing installation.
For offline setup pass `--archive` with the official Seedpath 0.1.0 Godot ZIP.

```sh
python3 tools/setup.py
python3 tools/check.py --output dist
```

For documentation alone run `perfect-doc --no-banner check . --offline`.
The aggregate check includes it and works in a disposable copy. It checks
25 identities, foot contact, limb dimensions and grips across six builds,
48,048 actuator positions, corrective deformation, workshop state and
generated example code. Godot errors and leak reports fail the check.
It installs the ZIP into a clean game and compares a pose signature
before and after exporting and running a pack. The add-on ZIP contains
only the runtime, its guide and the license. Install Seedpath separately.

Use a graphical display to refresh the workshop images and social preview.

```sh
godot --headless --import
godot --audio-driver Dummy --script tools/capture.gd
```

## Source geometry

The rigid assemblies are original shapes built by
[the mesh generator](../tools/model/parts.py). The generator uses millimetres
and writes triangles, normals and vertex colors. The [packer](../tools/model/pack.gd)
saves the named surfaces in metres. Rebuild only when changing geometry.
Use a Python environment with NumPy, SciPy, scikit-image and fast-simplification.

```sh
root="$PWD"
work="$(mktemp -d)"
(cd "$work" && python3 "$root/tools/model/parts.py")
godot --headless --script tools/model/pack.gd -- "$work/parts.bin"
python3 tools/check.py
```

## GitHub

The package workflow tests Godot 4.8 and the latest 4.8 patch. The review
workflow renders the workshop on a virtual display. A maintainer with
GitHub CLI admin access can apply the repository defaults with
`python3 tools/configure_github.py`. Upload the
[social preview](../.github/social%20preview/btbodies_social_preview.jpg)
in the repository settings.

Before tagging a release, set the Actions secret `OPENAI_API_KEY` to the
dedicated Release Notes Scribe key. Run **Create Draft Release** manually
to check that the secret exists. A public `vX.Y.Z` tag runs validation,
prepares a draft with Scribe and attaches the verified add-on ZIP. Review
the draft before publishing it.
