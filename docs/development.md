# Development

## Check and package

Install Godot 4.8 or later, Python 3 and Perfect Doc. Run these from the
root of the checkout. The first command preserves an existing installation.
For offline setup pass `--archive` with the official Seedpath 0.1.0 Godot ZIP
and `--faces-archive` with the [BTFaces source ZIP](https://github.com/btfranklin/btfaces/archive/7fd0ca0538ad8e499d538f5b77a66259f67aa96a.zip).

```sh
python3 tools/setup.py
python3 tools/check.py --output dist
```

For documentation alone run `perfect-doc --no-banner check . --offline`.
The aggregate check includes it and works in a disposable copy. It checks
25 identities, foot contact, limb dimensions and grips across six builds,
collarbone and blade attachments, upper arm rotation, 48,048 actuator
positions, corrective deformation, finger lengths, handle contact,
sole clearance, planted skin drift, full-body seams, workshop state and generated example
code. Godot errors and leak reports fail the check.
Run `godot --headless --script tests/check_heads.gd` after import to
check eye placement, skull and robot attachments, collar fitting,
portrait reuse and node ownership.
The package check installs the ZIP, Seedpath and the head example
into a clean game without BTFaces. It compares body and eye transforms
before and after exporting and running a pack. The add-on ZIP contains
only the runtime, its guide and the license. Install Seedpath separately.

Use a graphical display to refresh the workshop images and social preview.

```sh
godot --headless --import
godot --audio-driver Dummy --script tools/capture.gd
```

To render the 15-second shoulder comparison at 30 frames per second,
run these commands on a graphical display with FFmpeg installed.
The capture directory must exist. Add a second argument after the
directory to sample just ten stills instead of the full sequence.

```sh
frames="$(mktemp -d)"
godot --audio-driver Dummy res://examples/shoulder/shoulder.tscn -- "$frames"
ffmpeg -framerate 30 -i "$frames/%04d.png" -c:v libx264 -crf 15 -pix_fmt yuv420p shoulder.mp4
```

Run `godot --headless --script tests/check_shoulder.gd` after import
for a table of socket rise and shoulder cap area. The test follows
the same loop of vertices around the cap, measuring the magnitude
of its vector area relative to rest. It checks the capped patch volume
at every whole degree of the lateral raise. The same check samples
121 positions along the reach and 121 twist angles. It also checks
the blade attachment, elbow position during twist and local triangle
orientation. These measures describe the generated mesh.

To capture the Reach lab, use the same commands with a fresh directory,
`res://examples/shoulder/reach.tscn` and `reach.mp4`. A second argument
selects eleven preview frames. The movie shows the grid during the twist.

To capture the 16-second hip and knee comparison, use the same commands
with a fresh directory, `res://examples/leg/leg.tscn` and `leg.mp4`.
A second argument selects fourteen stills. Run
`godot --headless --script tests/check_leg.gd` to compare joint sections
and capped volume at the bottom of the lift. The aggregate check also
runs this test. It samples gait, end attachments and triangle orientation
across six builds and both pelvis presets.

For the 16-second wrist and hand comparison use
`res://examples/hand/hand.tscn` and `hand.mp4`. The preview captures
fifteen stills. Run `godot --headless --script tests/check_hand.gd`
to measure the cross section at the wrist, check the length of each
finger segment and sample the corrected surface against the handle,
mounts and case wall. The aggregate check includes this test.

For the 16-second ankle and foot comparison use
`res://examples/foot/foot.tscn` and `foot.mp4`. The preview captures
nineteen stills. Run `godot --headless --script tests/check_foot.gd`
for a table of heel, ball and toe clearances. The aggregate check
includes this test. It samples both feet across six builds and checks
skin contact, triangle orientation and movement relative to the ground.

For the 16-second full-body comparison use
`res://examples/body/body.tscn` and `body.mp4`. The preview captures
eighteen stills. Run `godot --headless --script tests/check_body.gd`
to check shared edges, edge lengths,
ground clearance and two-handed contact. The test samples both
motions across all six builds.

## Source geometry

The 16 rigid body assemblies are original shapes built by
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

## BTFaces and the workshop

The setup script installs Seedpath and the BTFaces add-on. It checks the
[revision with articulated skulls and robots](https://github.com/btfranklin/btfaces/commit/7fd0ca0538ad8e499d538f5b77a66259f67aa96a)
by hashing the extracted add-on files. It preserves installed copies.
An existing BTFaces installation needs `BTFaces.Articulated`, `skin_color` and
`fit_neck`. If setup reports an older copy, move `addons/btfaces` outside
the project and rerun `python3 tools/setup.py`. This keeps any edits
in the old copy safe.
Keep the MIT licenses and ICT credits in `addons/btfaces` when sharing
the workshop. The runtime BTBodies ZIP needs only Seedpath.

To compare four people, render the [cast](../tools/people.gd) on a
graphical display. The first four seconds show the faces up close.
The walk uses each person's cadence. The lift uses the same phase for
everyone. Both full-body views use a common scale so heights compare
directly. A second argument after the folder selects nine stills.

```sh
frames="$(mktemp -d)"
godot --audio-driver Dummy --script tools/people.gd -- "$frames"
ffmpeg -framerate 24 -i "$frames/%04d.png" -c:v libx264 -crf 15 -pix_fmt yuv420p people.mp4
ffmpeg -i "$frames/0036.png" -frames:v 1 -q:v 2 docs/images/people.jpg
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
