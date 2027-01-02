# Development

## Check and package

Install Godot 4.8 or later, Python 3 and Perfect Doc. Run these from the
root of the checkout. The first command preserves an existing installation.
For offline setup pass `--archive` with the official Seedpath 0.1.0 Godot ZIP
and `--faces-archive` with the [BTFaces source ZIP](https://github.com/btfranklin/btfaces/archive/b966dea147b42bd0f983bdf33c651222a6c3ce47.zip).

```sh
python3 tools/setup.py
python3 tools/check.py --output dist
```

For documentation alone run `perfect-doc --no-banner check . --offline`.
The aggregate check includes it and works in a disposable copy. It checks
25 identities, foot contact, limb dimensions and grips across six builds,
collarbone and blade attachments, upper arm rotation, 48,048 actuator
positions, corrective deformation, finger lengths, handle contact,
sole clearance, planted skin drift, full-body seams, clothing fit, workshop state and generated example
code. [Preset checks](../tests/check_presets.gd) load a saved character in a
fresh workshop with a separate test library. Godot errors and leak reports
fail the check.
Run `godot --headless --script tests/check_heads.gd` after import to
check eye placement, skull and robot attachments, collar fitting,
portrait reuse and node ownership.
The [identity check](../tests/check_humanoids.gd) covers shared age,
history, skin, ownership and independent instances. The package check
installs the ZIP and a custom head example into a clean project. It
checks the attached heads and compares the pose signature before and
after export. The ZIP includes all three runtime add-ons and notices.

Use a graphical display to refresh the workshop images and social preview.

```sh
godot --headless --import
godot --audio-driver Dummy --script tools/capture.gd
godot --audio-driver Dummy --resolution 1280x640 --script tools/banner.gd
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

## Runtime skinning

After setup and import, run these tools on a graphical display. Keep
the Godot build, renderer, adapter, VSync and window size fixed between
runs. Allow time to prepare each distinct rig. The headless tests cover
ownership, level changes, camera removal, shared geometry and the clean
consumer. Use the graphical checks for actual vertex positions.

```sh
work="$(mktemp -d)"
mkdir "$work/trial" "$work/detail"
godot --disable-vsync --script tools/skeletal_trial.gd -- "$work/trial" 600
godot --disable-vsync --script tools/verify_skin.gd -- "$work/vertices.json"
godot --disable-vsync --script tools/lifetime.gd -- "$work/lifetime.json"
godot --disable-vsync --script tools/detail.gd -- "$work/detail"
ffmpeg -framerate 30 -i "$work/detail/%04d.png" -c:v libx264 -crf 16 -pix_fmt yuv420p "$work/detail.mp4"
```

The skeletal trial compares a weighted Godot skeleton with and without
corrective blend shapes against the CPU reference, then times corrected
skinning and the shipping shader. The shader check draws two points per
vertex and reads their RGB bytes at 1/16 mm steps. It samples 48 off-key
poses per motion for each build, alternating pelvic presets. Limits are
15 mm peak and 3 mm RMS per region, 1 mm under the planted sole and
0.5 mm for the closest radial grip in nominal body coordinates. The
volume check caps three rings on either side of the elbow and knee.
The lifetime trial prepares the cast twice and exercises recent entries,
switches, frees and cache release. Object counts are live counts.

Use a fresh process for each 1080p crowd size. Repeat with `--heads` for
complete actors using `generate`. The `generate_us` stage includes the
initial portrait and its attachment in this mode. Steady runs record
`prewarm_levels()` separately. The `cache` totals include repeated spawns
with `--churn`. Cold runs include lazy portrait
creation. Compare `--detail close` with automatic detail at 32. Add
`--cold` for first use or `--capture "$work/pan"` for an untimed replay
of the pan at 60 samples per second. The fixed clock lets frame indices
match the timed trace. The two capture options are mutually exclusive.

```sh
for n in 0 1 8 32 64
do
    godot --disable-vsync --script tools/crowd.gd -- --count "$n" --output "$work/$n.json"
done
```

After changing topology, regenerate the two reduced index sets with
`godot --headless --script tools/build_detail.gd` in the editor build.
The simplification guide emphasizes clothing edges and finger and foot
contacts. Repeat the graphical checks before committing the resource.

## Source geometry

The eight skeletal assemblies and 32 machine assemblies are built by
[the mesh generator](../tools/model/parts.py). The generator uses millimetres
and writes triangles, normals and vertex colors. The [packer](../tools/model/pack.gd)
saves the named surfaces in metres. Each machine part has close, medium
and far geometry. Reserve pure red, green and blue vertex colors for the
enamel, trim and signal masks in the [finish shader](../addons/bthumanoids/machine.gdshader).
Use stock sRGB colors for the remaining surfaces. Rebuild only when
changing geometry.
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
[tested BTFaces revision](https://github.com/btfranklin/btfaces/commit/b966dea147b42bd0f983bdf33c651222a6c3ce47)
by hashing the extracted add-on files. It preserves installed copies.
When a local installation differs, setup reports it. Run
`python3 tools/check.py` to exercise the installed API in Godot. This
checks resolved identities, portrait loading, shared colors and the
workshop editor. To use the tested revision, keep a
backup of `addons/btfaces` outside the project and rerun
`python3 tools/setup.py` with the add-on directory absent. This preserves
local edits in the backup.
Keep the MIT licenses and ICT credits in `addons/btfaces` when sharing
the workshop or a game. The package includes the notices for all three add-ons.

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

## Review the cast

Use a graphical Godot 4.8 session, FFmpeg, ffprobe and Python with Pillow.
Use the same engine, display and rendering settings for both revisions.
Keep each revision in its own clean directory with its own dependencies.
Choose a working directory outside the repository for the frames. When
reviewing an earlier revision that predates the capture scripts, copy the
capture drivers and [reach pose](../examples/body/reach_pose.gd) into
its disposable checkout. Leave the generator itself unchanged.

In one shell, run `work="$(mktemp -d)"` once. Run the block below from
each project root, setting `side=before` for the accepted revision and
`side=after` for the candidate. Keep the same `work` directory. Record
any local edits alongside the revision so the pair can be reproduced.

```sh
side=before
revision="$(git rev-parse --short HEAD)"
out="$work/$side"
godot --headless --import
for row in 0 1 2 3 4
do
    mkdir -p "$out/$row"
    godot --audio-driver Dummy --script tools/cast.gd -- "$out/$row" "$revision" "$row"
done
mkdir -p "$out/close" "$out/grid"
godot --audio-driver Dummy --script tools/anatomy.gd -- "$out/close" "$revision"
godot --audio-driver Dummy --script tools/anatomy.gd -- "$out/grid" "$revision" stills
```

The [cast renderer](../tools/cast.gd) uses world `2857927792`, sequential
IDs `port/00` to `port/24` and each person's generated proportions.
Each row contains 169 frames at 24 fps. Frame 0 starts a shared stride,
36 starts walking at individual pace and 72 starts a four-second lift.
The [anatomy renderer](../tools/anatomy.gd) follows Balanced `port/00`
through eight two-second views. The stills include a surface grid.
Review the same identity on both sides, first at matching stride phase,
then at its own pace. Watch foot roll, knee tracking and finger contact
through pickup and release. Inspect the grid at shoulders, wrists, hips and
the open collar. Run the [CPU reference](#cpu-reference) in both checkouts
before assembling the offline comparison.

Use the [proportions review](../tools/proportions.gd) for four builds
with the female pelvis preset and a matched male and female pelvis walk.
The stills use explicit body and portrait controls. Use `upper` for
a closer view of the waist, rib cage and shoulder transitions. The matched walk
changes only pelvis selection. Use `paired` or `paired-rear` to compare
two art-directed body profiles with the same speed and phase. Both
walkers use Balanced `port/11`. The script prints shoulder span, hip
spacing, heel track, roll amplitude and stride period. Divide 30 by that
period for the playback frame rate of one cycle.

```sh
mkdir -p "$out/proportions" "$out/walk" "$out/rear"
godot --audio-driver Dummy --script tools/proportions.gd -- "$out/proportions"
godot --audio-driver Dummy --script tools/proportions.gd -- "$out/walk" walk
godot --audio-driver Dummy --script tools/proportions.gd -- "$out/rear" rear
```

## Individual variation

Use `out` and `revision` from [the cast procedure](#review-the-cast).
Run the survey in each checkout using the same tools. The first argument
is a file for the 175 readings, covering the generated cast and every
fixed build. The comparison reports height-normalized distributions
and nearest pairs. The gallery keeps the identity order and camera scale
fixed across the six views. The sheet tool requires Pillow.

```sh
godot --headless --script tools/measure_profiles.gd -- "$out/profiles.json" "$revision"
godot --headless --script tools/trait_effects.gd -- "$out/traits.json"
godot --audio-driver Dummy --script tools/shape_views.gd -- "$out/shapes" "$revision"
godot --audio-driver Dummy --script tools/contact_views.gd -- "$out/contacts" port/05
godot --audio-driver Dummy --script tools/profile_memory.gd -- "$out/memory.json"
```

After both runs, assemble the comparison in the candidate checkout.

```sh
before="$work/before"
out="$work/after"
python3 tools/compare_profiles.py "$before/profiles.json" "$out/profiles.json" "$out/metrics"
python3 tools/shape_sheets.py "$out/shapes" "$out/gallery" --before "$before/shapes"
```

Pass a JSON file as the last argument to [shape views](../tools/shape_views.gd)
to choose specific people. For example, use
`{"pose":"rest","people":[{"id":"port/11","build":"BALANCED","overrides":{"thigh":0.5}}]}`.
Omit `pose` for the shared comparison pose. The contact film shows both
grips and a separate view of the feet with the case hidden at 24 fps.
The trait survey changes one control at a time on Balanced `port/11`.
It records endpoint pairs in millimetres or steps per minute for cadence
and age. Use `tools/verify_skin.gd -- "$out/limits.json" 6 48 limits`
on a display to check the [boundary cases](../tests/profile_limits.gd).
The memory test records live copies sharing one shape and independently
generated shapes at 1, 8, 25 and 32 actors, then releases each group.

## CPU reference

Run the [CPU profile](../tools/profile_body.gd) separately from capture.
It generates a fresh body for each of three runs and measures both walk
and lift at 60 samples per simulated second. Each action gets 60 warm-up
frames and 600 measured frames. It records first use and reports timings
in microseconds through mesh submission. Drawing and GPU completion fall
outside the measurement. Headless mode provides a smoke test only.

```sh
godot --audio-driver Dummy --disable-render-loop --no-header --script tools/profile_body.gd > "$out/cpu.json"
```

After both runs, combine the close-ups and create an
[offline comparison](../tools/compare_cast.py). Replace the two revision
labels with the commits under review. The output folder must be new.

```sh
ffmpeg -framerate 24 -i "$work/before/close/%04d.png" -framerate 24 -i "$work/after/close/%04d.png" -filter_complex hstack -c:v libx264 -crf 16 -pix_fmt yuv420p "$work/anatomy.mp4"
python3 tools/compare_cast.py "$work/before" "$work/after" "$work/review" --before BASE --after CANDIDATE --supplement Anatomy "$work/anatomy.mp4" --supplement Baseline "$work/before/cpu.json" --supplement Candidate "$work/after/cpu.json"
```

Open `review/index.html` locally. Check the sheets, individual crops,
movies, contacts and worst measured poses. Keep the whole folder together.
Save the review outside the repository before cleaning up temporary files.

## GitHub

The package workflow tests Godot 4.8 and the latest 4.8 patch. The review
workflow renders the workshop on a virtual display. A maintainer with
GitHub CLI admin access can apply the repository defaults with
`python3 tools/configure_github.py`. Upload the
[social preview](../.github/social%20preview/bthumanoids_social_preview.jpg)
in the repository settings.

Before tagging a release, set the Actions secret `OPENAI_API_KEY` to the
dedicated Release Notes Scribe key. Run **Create Draft Release** manually
to check that the secret exists. A public `vX.Y.Z` tag runs validation,
prepares a draft with Scribe and attaches the verified add-on ZIP. Review
the draft before publishing it.

## Movement personalities

Open [Personality](workshop.md#movement-personalities) and lock Body and
Outfit. Use the same pose phase to compare carriage, then switch to real
time to see when the leading foot plants. For the repeatable test, use a
graphical display, Python with Pillow, FFmpeg and the Godot build used
for the [cast](#review-the-cast). Set `review` to an absolute directory
outside the checkout.

```sh
review="$(mktemp -d)"
revision="$(git rev-parse HEAD)"
godot --headless --script tools/measure_movement.gd -- "$review/movement-metrics.json"
godot --audio-driver Dummy --script tools/movement_film.gd -- "$review/after" "$revision" movement stills
for view in blind fixed cast directed side rear walk-phase
do
    godot --audio-driver Dummy --script tools/movement_film.gd -- "$review/frames/after" "$revision" movement "$view"
done
python3 tools/movement_review.py "$review" --frames "$review/frames"
```

For paired sheets, prepare a separate copy of the accepted baseline
`c61de07` with the same dependencies. Copy only
[movement_film.gd](../tools/movement_film.gd) and
[movement_route.gd](../tools/movement_route.gd) into its tools directory.
Import the project and run the stills command from there with
`"$review/before" c61de07 baseline stills` after the argument separator.
Rerun the Python command to assemble the pairs and open `index.html`
locally. The walk-phase run also records elapsed time. The optional frame count and first frame after the view name
select an excerpt at 24 frames per second.

The [route](../tools/movement_route.gd) begins with seven seconds at rest,
then changes pace, turns, picks up a case, carries it and sets it down.
The fixed trials give Balanced `port/11` each of the 25 movement profiles
in row order. The cast uses each person's own generated body. The
[measurement script](../tools/measure_movement.gd) samples contacts at
120 Hz and at event boundaries. It ranks the closest pairs using distances
from the pelvis at equal phase within each action. Compare those pairs in
silhouette before inspecting their timing and joint measurements.
The markers describe the rig. Check the visible fingers and soles in
the close-ups as well.

## Movement review

The [route](../examples/route.gd) uses the [workshop controls](workshop.md#routes).
The aggregate runs the [activity tests](../tests/check_activity.gd) and
[skin tests](../tests/check_action_skin.gd) with the other suites. They
cover different update intervals, direct seeks, interruptions, a rotated
start, carrying on steps, event order, skin bindings and digit controls.
The exported game follows a curved travel plan with the bundled add-ons.

To measure the generated cast and capture the exercise films, run these
commands from the project root with FFmpeg and a graphical display.
Use a fresh output folder. Keep the results outside the checkout.

```sh
out="$(mktemp -d)"
godot --headless --script tools/measure_route.gd -- "$out/measurements.json" 120
mkdir "$out/plates"
for row in 0 1 2 3 4
do
    godot --audio-driver Dummy --disable-vsync --script tools/route_cast.gd -- "$out/plates" "$row"
done
for shot in full steps turn case seat stairs ladder look forms
do
    godot --audio-driver Dummy --disable-vsync --script tools/route_film.gd -- "$out/frames" "$shot"
done
python3 tools/route_review.py "$out/frames" "$out/review" --revision "$(git rev-parse --short HEAD)"
godot --audio-driver Dummy --disable-vsync --script tools/crowd.gd -- --mixed --count 32 --output "$out/crowd.json"
```

[Measure route](../tools/measure_route.gd) samples each person at natural
timing. It tracks the planted landmark from first contact, evaluates
tread height under the heel, ball and toe and measures the distance from
each grip to its moving target. At events, step centers and task boundaries
the report compares velocities over the preceding and following 2 ms.
This finite difference includes acceleration. Inspect the recorded
identity, time and joint in motion before interpreting a peak as a jump.
These are solver measurements. Use rendered surface readback and the
contact views to check the final skin.

[Route cast](../tools/route_cast.gd) shows idle, travel, carry, seat,
stairs and ladder at common framing. The last row includes a 120 Hz
sequence around the fast knee bend on port/20. [Route film](../tools/route_film.gd)
captures 24 fps scenes. [Route review](../tools/route_review.py) assembles
the offline gallery and a slow replay. For the [crowd benchmark](#runtime-skinning)
use `--mixed` to offset a full route for each person, keeping travel in
place so the camera, depth bands and detail settings remain comparable.

## Clothing review

### Measure moving garments

Run the [headless garment benchmark](../tools/profile_garments.gd) on
both checkouts with the same Godot binary. Copy the script into the
earlier checkout if needed. Alternate the order of the builds and
pause other tests and renders while measuring.

```sh
godot --headless --script tools/profile_garments.gd
godot --headless --script tools/profile_garments.gd -- --route
```

The first run measures independent walk cycles. The second samples the
full route at staggered phases. Both time the current pose, belt frame,
history and moving canvas coat and scarf for 1, 8, 32 and 64 people.
The script rotates through close, medium and far detail by person.
Each of three passes warms up twice and reports median and 95th percentile
milliseconds across 24 updates. The results exclude generation, skinning,
equipment, heads and drawing. Use the [crowd trial](#runtime-skinning)
for rendered frame times.

### Compare garment renders

For paired garments, copy [the capture driver](../tools/garment_film.gd)
into the earlier checkout and use the same renderer and absolute frames
directory in both. Run the first command there and the others in the
current checkout. Choose a new directory for the offline review.

```sh
godot --audio-driver Dummy --disable-vsync --script tools/garment_film.gd -- "$frames" before 0 25
godot --audio-driver Dummy --disable-vsync --script tools/garment_film.gd -- "$frames" after 0 25
python3 tools/garment_review.py "$frames" "$review" --before "$base" --after "$(git rev-parse HEAD)"
```

Check the eight actions and close views of both grips, armholes, knees,
belt and seat. The [review builder](../tools/garment_review.py) checks
frame counts and timing. Each identity includes excerpts at matching
stride phase, natural pace and during a lift. Use port/11 for complete
cycles, inspection modes, light and heavy fabric, stops and deck braking.

The [workshop](workshop.md#outfits) and the exported consumer both use
the [public outfit API](../addons/bthumanoids/README.md#clothing-and-equipment).
The aggregate tests exercise slot changes, gear mounts, layer dependencies,
the moving hem, three levels of detail, a custom hat marker and both feet.
Use a graphical display, FFmpeg, FFprobe and Python with Pillow for the
[rendered comparison](#review-the-cast).

```sh
out="$(mktemp -d)"
mkdir -p "$out/plates" "$out/four"
godot --headless --script tools/measure_outfits.gd > "$out/fit.log"
godot --audio-driver Dummy --script tools/verify_outfits.gd -- "$out/panels.json"
for row in 0 1 2 3 4; do
    mkdir -p "$out/$row"
    godot --audio-driver Dummy --disable-vsync --script tools/cast.gd -- "$out/$row" Clothing "$row" coat
    godot --audio-driver Dummy --disable-vsync --script tools/outfit_cast.gd -- "$out/plates" "$row"
done
godot --audio-driver Dummy --disable-vsync --script tools/people.gd -- "$out/four" coat
for shot in walk lift contacts tails seat ladder layers; do
    godot --audio-driver Dummy --disable-vsync --script tools/wardrobe_film.gd -- "$out/frames" "$shot"
done
python3 tools/wardrobe_review.py "$out/frames" "$out/review" --revision "$(git rev-parse --short HEAD)"
```

Open `review/index.html` locally. The first movie follows four strides
and a full lift across four outfits. The other films include a simple
joint-driven control and a half cutaway. Append `preview` to a film
capture command to check framing before a full capture. Use separate
directories for previews. Pass the full review directory to
[compare_cast.py](../tools/compare_cast.py) with `--supplement`.

The last line of `fit.log` reports worst distances in millimetres for
the generated cast and two extreme profiles per build. Walk and lift
use 96 off-key phases each, followed by the route at 12 Hz at three
detail levels. The GL readback in `panels.json` measures signed offsets
from the corrected skin and clearance at the handles in 1/16 mm steps.
It samples four walk and four lift phases for each of four outfits.
For the [crowd trial](#runtime-skinning) append `--mixed --outfit coat`
to the arguments after `--`. Repeat with `--heads` and keep readback
and capture out of the timed runs.

## Mechanical review

### Compare machine purposes

Use a fresh output directory outside the project. Copy
[the capture driver](../tools/machine_cast.gd) into the baseline checkout
and run the first capture there. Run the remaining commands in the current
checkout with the same dependencies, Godot binary and renderer.

```sh
godot --audio-driver Dummy --disable-vsync --script tools/machine_cast.gd -- "$out" baseline
godot --audio-driver Dummy --disable-vsync --script tools/machine_cast.gd -- "$out" industrial precision agricultural expedition salvage heavy_labor
godot --audio-driver Dummy --disable-vsync --script tools/machine_motion.gd -- "$out/motion"
godot --headless --script tools/measure_machines.gd -- "$out/measure.json"
```

Each folder contains the same 25 IDs, bare mounts, assembled robots,
lifts and construction records. Compare `11.png` across jobs and use its
joint views to check both ends of the lift. Body enamel and framing stay
fixed. The BTFaces layout is the identity index modulo ten. The
[motion study](../tools/machine_motion.gd) records a matched walk,
a timed 10 kg lift and a deck transfer at 24 fps. The
[sweep](../tools/measure_machines.gd) checks 256 constructions per job.
It reports distances between construction choices separately from the
sampled geometry. Head clearance measures distance to shoulder pivots.
Inspect the housing and head together in the renders.

For a mixed crowd, add `--machines` to `--assemblies` in the
[crowd trial](#runtime-skinning). This rotates the robot slots through
the six jobs. Keep the flags, hardware and camera identical between runs.

### Compare drive families

The aggregate check runs [form sweeps](../tests/forms_check.gd),
[bone contact checks](../tests/check_extremities.gd) and
[assembly tests](../tests/check_structure.gd). Run the scripts individually
with `godot --headless --script tests/forms_check.gd` and the other two
filenames to see the measurements. Use [Structure](workshop.md#structure)
to reconstruct a particular frame or disabled contact. See the
[generation contract](../spec/BEHAVIOR.md#mechanical-and-skeletal-assemblies)
for the measured limits.

Use a display with GL Compatibility, FFmpeg, FFprobe and Pillow.
Keep each capture in its own directory. Append `preview` to a Godot
command to test the framing. Use full captures for assembly.

```sh
out="$(mktemp -d)"
mkdir -p "$out/bones" "$out/four"
godot --audio-driver Dummy --disable-vsync --script tools/bone_film.gd -- "$out/bones"
for mode in machines mixed; do
    for row in 0 1 2 3 4; do
        mkdir -p "$out/$mode/$row"
        godot --audio-driver Dummy --disable-vsync --script tools/cast.gd -- "$out/$mode/$row" "$mode" "$row" "$mode"
    done
done
godot --audio-driver Dummy --disable-vsync --script tools/people.gd -- "$out/four" mixed
for shot in lineup drives heads mixed damage shared; do
    godot --audio-driver Dummy --disable-vsync --script tools/mechanism_film.gd -- "$out/frames" "$shot"
done
python3 tools/mechanism_review.py "$out/frames" "$out/review" --revision "$(git rev-parse --short HEAD)"
```

The [bone study](../tools/bone_film.gd) follows pickup and release
beside two strides for Balanced port/11. The machine cast uses bare
mounts. The mixed cast wears a coat with a mechanical left arm and
right leg. The [mechanism films](../tools/mechanism_film.gd) cover
the same 25 seeds in each family, the elbow and knee drives, all ten
head layouts, mixed forms, damage and one shared task. Open the
[assembled review](../tools/mechanism_review.py) at `review/index.html`.
Pass the directory as a supplement to [the cast review](#review-the-cast).

For the [crowd trial](#runtime-skinning) use `--assemblies --mixed`
after `--`. Each group of four includes two robots, a skeleton and
a human on staggered routes. Add `--heads` for the matching BTFaces
forms. Use a graphical run for rendering costs. A headless trial
measures update work only.

## Gangway review

The aggregate includes [support tests](../tests/check_supports.gd) and
runs a moving platform in the exported game. For the full
[workshop trial](workshop.md#gangway), start with the two sets of rows
from [Review the cast](#review-the-cast). Use a new output directory,
Pillow, FFmpeg and a graphical Godot session for the captures.

```sh
work="$(mktemp -d)"
godot --headless --script tools/measure_supports.gd -- "$work/contacts.json"
godot --headless --script tools/support_trials.gd -- "$work/variants.json"
godot --audio-driver Dummy --disable-vsync --script tools/verify_support_skin.gd -- "$work/sole.json"
godot --audio-driver Dummy --disable-vsync --script tools/gangway_film.gd -- "$work/render"
godot --audio-driver Dummy --disable-vsync --script tools/gangway_film.gd -- "$work/render" 0 1 journey
python3 tools/gangway_review.py "$work" "$work/review"
python3 tools/compare_cast.py "$before" "$after" "$work/review/cast" --before "$base" --after "$candidate"
```

Open `review/index.html` and check each pair. The left view fixes
the supports and the right view moves them. The film driver takes
optional start and exclusive end indices after the output directory.
Capture index zero for the extended stop, placement and rail sequence.
The survey probes the independent geometry at 120 Hz and records
the worst site, person and time. The second run checks the eight
combinations of motion, rail and load for each person. Review contact
markers on the clean boot views and on the overlays. Confirm the case
continues with the deck after placement and compare the opening with
the handrail. Check the Godot logs for errors even on a zero exit.

For [crowd measurements](#runtime-skinning) compare `--mixed` with
`--gangway` in separate runs. Add `--assemblies` for mixed forms
and repeat with `--heads`. Use `--churn 2` to exercise warm reuse
and release. The optional `--width 960` reduces the 16:9 viewport
for software trials. Keep dimensions, warm-up and frame counts matched.
The crowd stays in place and samples independently timed poses, props
and optional portraits. The timing excludes capture and support meshes.

## Condition review

Run the [cast driver](../tools/condition_cast.gd) in a graphical session.
Use the same script and dependency revisions in an isolated checkout of
`6321faa` for the first command. Run the other commands on the current
checkout. Set `OUT` to an absolute path outside the project.

```sh
godot --audio-driver Dummy --script tools/condition_cast.gd -- "$OUT" baseline
godot --audio-driver Dummy --script tools/condition_cast.gd -- "$OUT" age task service
godot --audio-driver Dummy --script tools/condition_film.gd -- "$OUT/frames"
ffmpeg -framerate 24 -i "$OUT/frames/cycle-%03d.png" -pix_fmt yuv420p "$OUT/cycles.mp4"
ffmpeg -framerate 24 -i "$OUT/frames/deck-%03d.png" -pix_fmt yuv420p "$OUT/deck.mp4"
```

Each directory has 25 JSON records and matched walk and lift frames.
Compare the baseline with rest before judging changes. Keep grooming
fixed at 23, 48 and 77, then compare the training and weight samples with
age 48. Check the wrists of port/11 at full scale. The [film](../tools/condition_film.gd)
shows the same elapsed seconds in both views. The boots and contact
frames sample the same instant in the recorded deck motion.

Repeat [crowd measurements](#runtime-skinning) with `--condition` for
per-instance fatigue and drive wear. Use `--shared` on both sides to
repeat four identities with shared skin geometry, separate portraits and
independent animation times. Use distinct identities for cold generation measurements.
The package check covers [state and refits](../tests/check_condition.gd),
[contacts](../tests/check_condition_pose.gd) and [preset replay](../tests/check_condition_workshop.gd).

## Collar review

Run the [collar driver](../tools/collar.gd) against each pair of
BTHumanoids and BTFaces revisions. Copy the same driver into the earlier
checkout when needed. Use the corresponding absolute BTFaces capture
directory as `out`. Add `--preview` after the path in a separate
directory for five sample poses per age.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/collar.gd -- "$out/collar"
```

The two cameras follow `port/09` in a fitted shirt at 25 and 85.
Check the turn, the lift and the return of the case at the same
phase. The driver measures 12 corresponding rim positions in each
of 96 frames per age. The maximum separation must stay below 0.01 mm.
The [volume study](https://github.com/btfranklin/btfaces/blob/main/docs/comparisons.md#facial-volume-study)
combines both sequences in a labeled film.

## Attached expressions

Use the same [collar driver](../tools/collar.gd) in both review copies.
With `out` set to the corresponding absolute capture directory, run

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/collar.gd -- "$out/dressed" --expressions
```

Compare the clothed actor and close view of `port/09` at 70.
The four images hold the body still for neutral, smile, suspicion and
concern. Both cameras see the same full-detail portrait. Check that the
creased areas move with the expression and the collar remains attached.
Use the [BTFaces crease review](https://github.com/btfranklin/btfaces/blob/main/docs/comparisons.md#crease-study)
to assemble the pairs.

## Hat and hair review

Run setup first. Use [the hat driver](../tools/hats.gd)
with an absolute output path and an active display. The first command
captures a turn with an independently moving portrait, checking the
distance between the hat and its live marker. The second captures the
same clothed person with long hair from four directions.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/hats.gd -- "$out/hat"
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/hats.gd -- "$out/dressed" --long
```

## Headwear review

Use the same [cast driver](../tools/headwear_cast.gd) and
[fixed cuts](../tools/headwear_cases.gd) in both checkouts. Set
`before` and `after` to the corresponding BTFaces capture directories.
Run the first command in the earlier BTHumanoids checkout with those two
drivers copied in. Run the others in the candidate.

```sh
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/headwear_cast.gd -- "$before/hats" 0 1 --reference
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/headwear_cast.gd -- "$after/hats" 0 2
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/headwear_cast.gd -- "$after/hats" 1 2
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/headwear_cast.gd -- "$after/orbit" --orbit
godot --headless --script tools/measure_headwear.gd -- "$after"
```

For an individual diagnostic, choose a new output directory. Append
`--style dust_cover` to the candidate orbit command to isolate the
cover, including matching relaxed and open jaw profiles. On a cast run
use `0 1 --style dust_cover --only 3 11` to isolate two people. Keep
partial runs separate from the full capture.

Each cast process writes one CSV. The last two numbers are the
zero-based shard and shard count. Compare the free mesh and restored
pixels for every outfit. The [measurement driver](../tools/measure_headwear.gd)
records each decision, limiting section, room in millimetres, allowed
contact and aperture samples. Stacks have a row per successful layer.
The values describe the contact model. Check finished trim and cloth
in the [rendered review](https://github.com/btfranklin/btfaces/blob/main/docs/comparisons.md#headwear-comparisons).

## Wind review

Run the same [driver](../tools/wind_cast.gd) with the two paired
installations. Copy it into the previous checkout if needed. Use the
same absolute before and after paths as the BTFaces portrait captures.

```sh
# Previous pair
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/wind_cast.gd -- "$before/wind" 0 1 --reference
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/wind_cast.gd -- "$before/breeze" 0 1 --film --reference
# Candidate pair
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/wind_cast.gd -- "$after/wind" 0 1
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/wind_cast.gd -- "$after/breeze" 0 1 --film
```

Use shard index and count in place of `0 1` for disjoint runs. Keep
each partial diagnostic separate. Append `--only 2 9` for cast members
or `--only cap wrap` after the film flag. The CSV reports root drift,
per-link span error, peak overlap of free controls with sampled balls,
collar mismatch and CPU pose time in microseconds. Pose time excludes
GPU work and includes the scene sampler. The [comparison builder](https://github.com/btfranklin/btfaces/blob/main/docs/comparisons.md#wind-comparisons)
verifies clocks and identities and assembles the films.

## Life history review

Use [history_cast.gd](../tools/history_cast.gd) from this checkout to
capture the previous and candidate pairs. Import each project first.
Set `before` and `after` to the same absolute capture directories used
for [BTFaces](https://github.com/btfranklin/btfaces/blob/main/docs/comparisons.md#life-history-comparisons).

```sh
godot --path "$old_bodies" --audio-driver Dummy --resolution 128x128 --disable-vsync --script "$PWD/tools/history_cast.gd" -- "$before/people" 0 1 --reference
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/history_cast.gd -- "$after/people" 0 1
godot --audio-driver Dummy --resolution 128x128 --disable-vsync --script tools/history_cast.gd -- "$after/inputs" 0 1 --inputs
```

The last numbers specify shard index and count. Keep the same controls
and camera across runs. Review the 25 clothed wearers, the two motion
cycles for person 00, and their portraits with and without a desert
wrap. The people CSV records speed, cycle duration, stride, skull
position, limb lengths, base color, cut and weather. The contacts CSV
records the collar and guide checks. Its time column holds normalized
phase. Pose timings are unused. Compare matching ages and phases.
