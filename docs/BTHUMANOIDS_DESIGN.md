# BTHumanoids design and implementation plan

This historical plan predates the required BTFaces runtime dependency.
See [resolved identities](../addons/bthumanoids/README.md#resolved-identities)
for current generation and installation.

**Status — implemented.** [Human anatomy](../spec/BEHAVIOR.md#full-body-surface),
[runtime skinning](../spec/BEHAVIOR.md#runtime-skinning),
[physical profiles](../spec/BEHAVIOR.md#physical-profiles),
[activities](../spec/BEHAVIOR.md#activities),
[clothing and equipment](../spec/BEHAVIOR.md#clothing-and-equipment) and
[mechanical and skeletal refinement](../spec/BEHAVIOR.md#mechanical-and-skeletal-assemblies)
are complete. This page preserves the original implementation brief and
acceptance criteria. The [generation contract](../spec/BEHAVIOR.md) and
[add-on guide](../addons/bthumanoids/README.md) describe what ships today.

The goal is a reusable Godot character library. A developer should be able
to generate a recognizable person, dress them, put a case in their hands,
and watch them carry it up stairs. The same motion system should support a
skeleton, a machine or a person with a mechanical limb. A close camera should
reveal convincing joints and contact. A distant crowd should be affordable.

## Goal prompt

This prompt is historical. For current [review instructions](development.md#review-the-cast)
start in the development guide. The [next five tranches](BTHUMANOIDS_EVOLUTION.md)
have their own proposal.

> Implement all six tranches of BTHumanoids `docs/BTHUMANOIDS_DESIGN.md` in order.
> Work directly on `main`. Own the library, workshop, examples, tests, docs,
> measurements and visual review. Capture the starting baseline before
> changing the generator. For each tranche, implement its full scope, run
> the shared and specific checks, and render the same 25 identities against
> the previous accepted revision. Inspect the actual Godot results in motion
> and at rest. Fix defects and repeat affected measurements and renders.
> Commit and push each tested tranche to `main` separately, verify GitHub
> checks, and share the commit, findings and downloadable comparisons before
> advancing. Resume at the first unfinished tranche. Finish with a review of
> the starting baseline and all six accepted stages. Keep BTHumanoids usable
> without BTFaces. Do not publish a release or change a game in this Goal.

| Order | Tranche | Evidence needed to advance |
| --- | --- | --- |
| 1 | [Finish human anatomy](#1-finish-human-anatomy) | Continuous skin under load, a convincing shoulder and the first cost measurements |
| 2 | [Production skinning and performance](#2-production-skinning-and-performance) | A packaged human form, measured deformation costs, automatic detail and a crowd trial |
| 3 | [Individual physical variation](#3-individual-physical-variation) | Distinguishable bodies and movement with reproducible proportions |
| 4 | [Movement and animation](#4-movement-and-animation) | Connected actions with stable hands, feet and props |
| 5 | [Clothing and equipment](#5-clothing-and-equipment) | Fitted layers and equipment that follow the wearer through those actions |
| 6 | [Mechanical and skeletal refinement](#6-mechanical-and-skeletal-refinement) | Distinct working machines, articulated extremities, mixed limbs and usable damaged configurations |

Each row includes the [comparison protocol](#rendered-comparisons) and
[completion checks](#completing-a-tranche). A still image alone cannot
establish that a moving joint works.

## Starting point

At [the planning revision](https://github.com/btfranklin/bthumanoids/commit/85cdc3acc9245e8982f47c91d978c9b996f30182),
the [public generator](../addons/bthumanoids/bthumanoids.gd) creates a joint
guide, skeleton or robot. The [motion solver](../addons/bthumanoids/motion.gd)
supports a two-step walking cycle and a four-second case lift. The workshop
adds a [human surface](../addons/bthumanoids/human/body.gd) evaluated on the CPU.
It samples the joint studies at reduced resolution. The shirt and shorts
are vertex colors. The fingers and toes are separate patches.

BTFaces already supplies animated human portraits, articulated skulls and
ten working robot head layouts. The workshop samples their motion alongside
the body. Keep exercising those features. The remaining mechanical work
concerns the body below the head.

### Rules shared by all six tranches

- Keep runtime logic and examples in GDScript and Godot shaders. Support
  the project's Godot 4.8 baseline and GL Compatibility renderer. Keep build
  and measurement tools outside the add-on. Retain editable geometry sources,
  licenses and credits. Use original geometry and redistributable inputs.
- Keep Seedpath as the only required external runtime library. The workshop
  can use BTFaces. A clean exported game must support a bare neck and
  caller-supplied heads. Follow [attachment ownership](../addons/bthumanoids/README.md#head-attachments),
  including detach, reuse, size and optional neck fitting.
- Generate a person once from `Seedpath.create(world).child("person", id)`.
  Keep `rig.identity` for other libraries. Name new streams below `body`
  by trait, side and part as needed. Sample stable identifiers independently
  of iteration order, frame count, view distance or which optional parts
  exist. Use explicit geometric dependencies for traits that must agree.
- Keep pose, identity and presentation separate. Resolve dimensions and
  attachment frames once, then solve contacts and joints from those
  dimensions. All visible forms consume that pose. Keep mutable clocks,
  materials, overrides and equipment state independent between instances.
- Use metres, +Y up and −Z forward at the public boundary. Convert the
  solver's +Z frame and the studies' millimetres at named boundaries.
  Record units and reference frames with every measurement. Test both
  sides and a translated, rotated parent.
- Extend the existing API and workshop in place. Keep ordinary generation,
  `walk()`, `lift()`, `seek()`, form changes and head ownership simple.
  Preserve meaningful behavior and update affected callers together.
  Keep diagnostic comparisons in maintainer tools or the workshop.

## Rendered comparisons

### Establish the baseline

1. Record the actual starting commit, engine build, renderer, operating
   system, CPU, GPU, display resolution and dependency revisions. Start
   from a clean copy of that commit. Follow [setup and capture](development.md).
   If the installed BTFaces lacks articulation, use a fresh disposable
   checkout with the declared dependencies. Preserve existing installations.
2. Before changing anatomy, extend the [four-person renderer](../tools/people.gd)
   or add a companion under `tools/` for repeatable cast reviews. It must
   work with the starting study. Run the capture against each revision's
   own code and dependencies in isolation. Keep the original output for
   the final review. Do not substitute a new generator running with a
   feature switched off for an actual earlier revision.
3. Use world `2857927792` and IDs `port/00` through `port/24`, ordered
   left to right in five rows. Use generated build and pelvis for the main
   cast. Also retain the existing close-up group of `port/00` Broad,
   `port/05` Compact, `port/03` Long Legs and `port/11` Balanced.
   Exercise Tall and Long Torso explicitly and both pelvic presets in
   the stress cases. Keep the original choices even when a seed looks bad.
4. Fix lighting, camera projection, floor, scale, time samples and prop
   dimensions for each comparison. Use identical world framing so that
   height and reach remain visible. Use the same BTFaces head and pose
   on both sides when comparing bodies. Include a neutral material pass
   where color, facial cues or clothing could conceal a defect.

### Required after every tranche

- Render all 25 people before and after in matching 5 × 5 sheets. Include
  a standing or shared stride pose and the loaded lift. Add the specific
  views for the tranche. Label identity, build, phase or time and revision
  outside the silhouette. Supply full-resolution crops for individual review.
- Capture synchronized walk and lift clips for all 25 in manageable groups.
  Use the same phase for geometric comparisons and a second real-time
  pass for differences in cadence. Include at least one complete stride
  across the loop boundary and the entire lift, hold and return. Keep
  feet, handle contact and the ground visible. Show the close-up group
  at normal speed and provide slow motion or frame stepping.
- Add a targeted movie and diagnostic stills for the new behavior. For
  a capability absent in the earlier revision, compare the closest shared
  task, then show the new action or feature separately. Label any within-build
  control, such as standard skinning versus corrected skinning. Keep those
  panels distinct from the revision comparison.
- Use a fixed simulation clock and actual Godot renders. Capture lossless
  frames at 24 or 30 fps and encode a shareable MP4. Sample fast contacts
  more densely in tests. Inspect the rendered clips at normal speed, then
  step through reversals, contacts, transitions and the worst measured
  frames. Check for clipping, sliding, sudden changes, shading seams and
  camera framing. A frame count or pixel difference cannot decide quality.
- Keep a manifest with seeds, overrides, camera transforms, lighting, scale,
  frame times, commands, revisions and output paths. Supply an offline
  bundle with labeled comparisons, metrics and a short review identifying
  the strongest improvement, worst remaining example and any tradeoff.
  Store private evidence outside the repository in a durable location.
  Use a unique temporary directory for intermediate files and remove only
  those files after verifying the bundle.

The [development guide](development.md#check-and-package) documents
existing study scenes and FFmpeg commands. These commands provide a
quick baseline for the four-person cast and full-body study on a graphical
display after setup. Add the new 25-person commands to that guide in
Tranche 1.

```sh
work="$(mktemp -d)"
mkdir "$work/cast" "$work/body"
godot --headless --import
godot --audio-driver Dummy --script tools/people.gd -- "$work/cast"
godot --audio-driver Dummy res://examples/body/body.tscn -- "$work/body"
ffmpeg -framerate 24 -i "$work/cast/%04d.png" -c:v libx264 -crf 15 -pix_fmt yuv420p "$work/cast.mp4"
ffmpeg -framerate 30 -i "$work/body/%04d.png" -c:v libx264 -crf 15 -pix_fmt yuv420p "$work/body.mp4"
```

## 1. Finish human anatomy

**Outcome.** The assembled human should hold up to the same close camera
as the individual studies, including a tight grasp, toe-off, a high reach
and the bottom of a squat. Establish the cost of that quality.

### Implementation

1. Measure the current [body assembly](../addons/bthumanoids/human/body.gd) and
   [skin updates](../addons/bthumanoids/human/skin.gd) before changing them. Record
   vertex and triangle counts by region, generation time, per-frame pose,
   deformation, normal calculation and upload costs. Repeat on the finished
   surface using the [performance protocol](#performance-protocol).
2. Trace the palm and forefoot boundaries and the root rings of each digit.
   Rebuild the end of each parent surface into five openings. Share edge
   indices, close the fingertips and toe tips, and shape the webs with
   short connecting strips. Give the thumb a deeper saddle and the big
   toe its own spacing. Preserve the arches, pads, knuckles and nail-side
   contour. Blend tangents and normals across the joins.
3. Drive the webs from adjacent joints and the parent surface. Limit stretch
   during finger spread, thumb opposition and a tight curl. Test toe spread,
   compression and push-off with a controlled pose in the study. Keep the
   existing ball and toe contact schedule for the walk.
4. Compare the assembled shoulder against the [shoulder and reach studies](workshop.md#reach-lab).
   Combine elevation, forward reach, cross-body sweep and upper-arm twist.
   Carry the clavicle and scapula into the visible surface. Sculpt the
   deltoid cap, armpit fold and transition into chest and back. Distribute
   twist down the arm. Inspect intermediate poses as carefully as keys.
5. Refine muscle contours and bony landmarks at the elbow, wrist, pelvis,
   kneecap, shin and ankle. Use the underlying joint locations and load to
   shape compression and tension. Increase sampling where curvature requires
   it. Compare silhouettes under a moving light to catch lumps and creases.
6. Reconcile the collar rim, upper neck, jaw clearance and skin tone with
   [head fitting](../spec/BEHAVIOR.md#head-and-neck). Keep the detachable
   head separate. Verify the bare neck, rigid head, custom anchor and fitted
   portrait through head turns, deep lean and changes of head size.

### Acceptance

- Extend [the seam check](../tests/check_body.gd) to verify a connected
  skin surface, paired oppositely wound interior edges and the intended
  collar boundary. Trace actual loops and vertex connectivity. Check every
  digit root, web and tip, finite unit normals and nondegenerate triangles.
  Check local inversion in each moving joint's own frame.
- Run the [hand](../tests/check_hand.gd), [foot](../tests/check_foot.gd),
  [shoulder](../tests/check_shoulder.gd) and [head](../tests/check_heads.gd)
  checks on representative assembled poses as well as the studies. Retain
  the existing contact and volume tolerances. Verify the corrected lift's
  two grips within 0.5 mm in reference dimensions and planted sole clearance
  under 1 mm on the flat floor. Sample the intervening motion for penetration,
  web collapse, foot drift and collar exposure.
- Record the worst pose and seed for each metric. The close-up review must
  show continuous webs, a stable shoulder silhouette and a closed-looking
  collar without dragging the head off its attachment.

### Rendered comparison

Pair the starting and finished surfaces in front, back and oblique views.
Show a hand opening, spreading, closing on the cutaway bar and releasing.
Show the underside of the foot from heel strike through toe-off. Orbit the
collar and shoulder during a 0–150° raise, a forward reach with twist and
a case lift. Include a grid or wireframe view of the new joins and shaded
close-ups at the worst measured poses.

## 2. Production skinning and performance

**Outcome.** A game can generate and animate human bodies from the
installed add-on. Close views preserve Tranche 1 anatomy, while a moving
camera can cross a crowd without visible changes of identity or contact.

### Performance protocol

Use the same machine and settings for each candidate. Start measurements
in Tranche 1. Record the renderer, hardware, resolution, build mode, VSync,
visible count, motion mix and whether heads are present. Keep image capture,
encoding and file I/O outside timed sections.

| Workload | What to measure |
| --- | --- |
| Fresh process and first character | Load, generation, attachment, first visible draw and first use of each action and detail level |
| Regenerate the cast | Warm generation time, peak and retained memory, allocations, cache hits and eviction |
| One moving character | Pose solve, corrective work, skinning, buffer uploads, draw calls, triangles and frame time |
| 1, 8, 32 and 64 characters | Independent phases and builds, mixed distances, all visible, then pan to hide and reveal the crowd |
| Repeated spawn, switch and free | Live nodes and resources after settling, memory trend and longest frame |

Measure the empty scene too. Use at least three runs, a warm-up and 600
measured frames per steady workload. Report median, 95th percentile and
worst frame, including the exact trigger for a spike. Report cold timings
separately. Compare body-only with complete characters. Record GPU timings
only where the renderer exposes them. Keep software-renderer observations
separate from hardware performance claims.

Use 1080p, 32 visible mixed-detail bodies and a 16.7 ms frame as an initial
engineering target on a named hardware reference machine. Record the
achieved count at that budget and at 33.3 ms. Report the 64-body stress
result even when it misses both. These are proposed targets. Set the
supported envelope from measurements and explain any shortfall. A software
renderer can establish relative costs and correctness. It cannot certify
a hardware frame rate.

### Implementation

1. Profile before choosing the backend. Compare the corrected CPU reference,
   Godot skeletal skinning with corrective blend shapes, and shader or hybrid
   deformation where the measurements warrant it. Compare the same vertices
   or named landmarks, joint volume, contacts, memory and frame cost. State
   which offsets act in bind space and which require the posed joint frame.
2. Separate topology, rest shape, bone lengths, bind transforms and dynamic
   pose. Exercise an altered shoulder width, limb length and circumference
   before choosing the design. Tranche 3 must be able to change proportions
   without duplicating the motion solver or borrowing another person's bind.
3. Ship the best measured production path. Reuse immutable topology, indices,
   shared materials and geometry where the inputs agree. Bound caches by
   measured cost. Keep animation state and mutable material parameters local.
   Avoid rebuilding topology each frame. Support preparation before first
   display if cold work causes a visible stall.
4. Provide close, intermediate and distant levels of detail (LOD) with forced
   selection for review and automatic selection from projected body height
   in pixels. Choose thresholds from native-size renders. Add hysteresis,
   stable bounds, offscreen behavior and clean camera removal. Preserve the
   pose, clock, grip, sole, collar and equipment frames through a switch.
   Coordinate head and body detail without forcing both to switch together.
5. Add `BTHumanoids.Form.HUMAN` to the [public generator](../addons/bthumanoids/bthumanoids.gd).
   Support generated and explicit builds, pelvis options, an independent
   skin tone, head attachment, form switching and the existing motion calls.
   Expose detail selection and inspection. Move reusable code under the
   add-on. Make the workshop consume it. Keep the CPU study as a diagnostic
   reference only where it helps verification.

### Acceptance

- Exercise the public human in the [clean consumer](../tools/consumer/main.gd)
  and exported pack with only Seedpath. Verify ownership, simultaneous
  independent characters, form switches, reattachment and cleanup. Separately
  exercise BTFaces and custom heads in the workshop.
- Define a numerical deformation tolerance from the Tranche 1 reference
  before backend selection. Publish maximum and RMS deviations by region.
  Preserve contact tolerances. Validate posed geometry on the graphical
  path as well as the CPU reference. Rest arrays alone cannot verify
  shader output.
- Show a measured saving for mixed detail versus forced high detail under
  identical load. Report warm and first-use spikes, steady memory after
  repeated teardown and the supported crowd size. Investigate any unbounded
  growth or repeatable hitch before acceptance.

### Rendered comparison

Show reference and production deformation at the same close poses, then
forced levels beside automatic selection at native display sizes. Move
toward and away from a walking character, hover around each threshold and
cut directly from far to close. Include a crowd fly-through with independent
motion and a synchronized frame-time trace. Check hands, feet and head
alignment during switches.

## 3. Individual physical variation

**Outcome.** Recognize people by their silhouettes, posture and motion,
even with faces and colors hidden. Keep the six builds useful as broad
starting choices.

### Implementation

1. Resolve seeded anatomy into one profile consumed by the skeleton,
   corrective surfaces, gait, attachment points and later garments. Allow
   targeted overrides and inspection of the resolved measurements. Keep
   unrelated Seedpath draws stable when a single trait is edited.
2. Vary muscularity and regional fat distribution across arms, shoulders,
   trunk, hips and legs. Vary rib cage depth, shoulder breadth and slope,
   abdominal projection, waist, pelvis, limb circumference and taper.
   Derive proportions around bones and joint clearances. Avoid applying a
   single scale factor to every cross section.
3. Vary hand span, finger proportions, foot length and breadth, arch and toe
   proportions. Recompute grip reach, pad clearance, sole pivots, stride and
   collar fit. Constrain dependent dimensions before skinning. Expose the
   resulting value when an override reaches a physical limit.
4. Include adult age-related variation in posture, tissue distribution and
   movement. Coordinate an explicit age with a portrait when supplied by
   the caller. Keep pelvis geometry, gender, age and ability distinct.
   Support overlapping ranges and independent overrides.
5. Give each person a repeatable resting stance, head carriage, cadence,
   step width, arm swing and weight transfer. Derive feasible travel from
   joint ranges and leg length. Preserve personal timing when changing
   visual forms or levels of detail.

### Acceptance

- Replay all 25 identities from their hashes, generate in a different order
  and exercise overrides. Verify the selected measurement changes, expected
  dependencies follow and independent traits and the face stay stable.
  Include all builds and pelvis choices, boundary values and a wider seeded
  sweep. Record clamped or unreachable cases with a reproducible input.
- Measure height-normalized shoulder, rib, waist, hip, limb, hand and foot
  ratios plus cadence and step width. Compare distributions and nearest
  pairs against Tranche 2. Verify variation within each fixed build.
  Inspect the most similar pairs and the extremes for implausible anatomy.
- Repeat seam, reach, grip, foot, head and detail tests for the most
  demanding combinations. The original reference case must still work
  for the supported generated population. Profile the effect of unique
  rest shapes on sharing and crowd memory.

### Rendered comparison

Include front, side and back silhouette sheets with faces hidden, common
scale and neutral clothing. Repeat with the complete characters. Show the
same build across several identities, the same identity with one trait
changed, the closest pair and the extremes. Compare synchronized strides
and natural cadence, then show both hands and feet during the lift.
Repeat the [four-build proportions review](development.md#review-the-cast)
with the new profiles. Pair the male and female pelvis walks at matched
height, speed and stride phase. Inspect shoulder slope, ribs, waist,
hip and thigh contours, knee tracking, calf taper and arm clearance in
front, side and rear views. Show how much each independently adjustable
trait contributes. Keep the ranges overlapping.

## 4. Movement and animation

**Outcome.** A caller can direct continuous activity, interrupt it safely
and replay it at a chosen time. The body retains its individual motion
through changes of speed, direction and task.

### Implementation

1. Separate action intent, timing, contact constraints and final pose.
   Define how a caller supplies speed, facing, targets and support geometry,
   inspects root displacement and contact events, pauses and seeks. Keep
   in-place playback useful. Specify who owns world movement so a game
   cannot accidentally apply the same stride twice.
2. Add quiet breathing, alternating weight shifts and independent head
   tracking. Limit neck rotation relative to the chest and ease back to
   neutral when a target disappears. Preserve local eye, jaw and robot
   animations while the head mount turns.
3. Add starts, stops, turns in place and during travel, variable-speed walks,
   running with a flight phase and smooth walk–run transitions. Choose the
   next plant from speed, turn radius, leg length and individual cadence.
   Keep planted feet fixed in world space until release.
4. Add reaching, opening, grasping, lifting, carrying, placing and releasing
   with explicit target frames. Start with the reference case and handle
   geometry. Schedule individual finger closure and transfer prop ownership
   once. Coordinate two-hand constraints with shoulders, balance, torso lean
   and steps. Define a safe response to an unreachable or removed target.
5. Add sitting and standing from a specified seat, ascending and descending
   stairs with explicit tread heights and depths, and climbing up and down
   ladders with known rung frames. Include entry, exit and interrupted
   transitions. Use hand and foot supports appropriate to each task.
6. Blend in the correct contact phase and solve constraints after blending.
   Specify interruption rules while bearing weight or holding a prop. Keep
   the workshop timeline, slow motion, target controls and copied examples
   usable. Drive the same tasks on human, skeletal and robotic forms.

### Acceptance

- Script a reproducible route through idle, start, turn, walk, run, stop,
  pick up, carry, set down, sit, stand, stairs and ladder. Run the route
  on short and tall builds and on the cast at natural timing. Test both
  turn directions, several speeds and non-default seat and step dimensions.
- Compare fixed-step playback, irregular frame intervals and direct seeks
  at the same elapsed times with the same input history. Check continuity
  of root, joint velocity and prop transforms across boundaries. Log peak
  discontinuities and inspect worst frames. Require ordered, single contact
  events and consistent release after cancellation.
- Measure drift and penetration against each active support, including
  moving handles. Verify heel and toe roll, flight clearance, stable seat
  contact and secure rung holds. Exercise out-of-range requests and targets
  removed mid-reach. Repeat the crowd benchmark with mixed actions.

### Rendered comparison

Show side and overhead foot trails at starts, stops, turns and speed
changes. Follow the case from reach through release with hand close-ups.
Show seat contact, stair edges and ladder rungs from the side. Include a
continuous normal-speed route, slow transitions, a head-tracking shot and
a matched task across all three visible body families.

## 5. Clothing and equipment

**Outcome.** A garment recipe fits different people and moves with the
wearer. A developer can change outfits without regenerating the person
or resetting the action.

### Implementation

1. Derive a small set of measurements, joint frames and attachment points
   from the resolved body. Include head circumference or a supplied hat
   fitting frame, collar, shoulders, chest, waist, pelvis, wrists, hands,
   inseam, ankles and soles. Define how to handle a missing head, an
   unsupported mount and a changed build.
2. Start with hats, shoes and boots, then gloves. Fit the heel, toe bend
   and sole thickness into the contact solver. Preserve fingertip motion
   and clearance inside a grip. Check hat placement during neck turns,
   including a custom head that supplies its own fitting dimensions.
3. Prototype procedural panels for fitted shirts and trousers. Construct
   front, back, sleeve and leg panels from measured sections with matching
   seam samples, ease, openings and hems. Bind them to the body rig.
   Give elbows, shoulders, knees and the seat extra room in flexion. Extend
   the same construction to collars, cuffs and longer garments.
4. Fit belts, straps, holsters and carried equipment to named frames.
   Separate rigid hardware from flexible sections. Resolve layer order
   from skin outward, including material thickness and clearance. Define
   coverage so hidden skin can be omitted safely and restored on removal.
5. Add jackets and coats with controlled secondary motion. Compare a simple
   joint-driven solution with constrained moving panels. Limit stretch,
   penetration and overshoot. Define settling, reset on teleport and
   reproducible seek behavior. Reduce secondary work with distance.
6. Add workshop outfit selection, layer inspection and a way to reproduce
   an outfit in a game. Seed garment choices separately from anatomy and
   gait. Share reusable patterns and materials across wearers.

### Acceptance

- Fit the same outfit recipes to the cast, all builds and extreme profiles.
  Check seam agreement, coverage, clearance, fastener attachment, hat and
  boot alignment, grip and sole contact. Sample motion between keys and
  record worst penetrations by layer. Inspect visible skin at openings.
- Equip, replace and remove items during playback. Confirm that the rig,
  face, action time and unrelated items stay intact. Exercise missing
  mounts, incompatible layers, level changes, repeat seeks, teleports and
  teardown. Bound simulation work and rerun the crowd trial clothed.
- Demonstrate a complete outfit and a moving coat in the clean exported
  consumer without workshop assets or a required face library.

### Rendered comparison

Show the same bodies in a simple base outfit, fitted garments, equipment
and outer layers. Compare the same recipe across the 25 people. Show
soles and gloves in contact, shoulders under a raised arm, the seat during
sitting and coat tails during running, turning, climbing and stopping.
Include close and distant views and a temporary layer cutaway for diagnosis.

## 6. Mechanical and skeletal refinement

**Outcome.** Machine silhouettes and working structures should vary as
recognizably as the ten BTFaces robot heads. A skeleton, a machine and a
person with a mechanical limb can perform a shared task where their
available joints permit it.

### Implementation

1. Refine skeletal hands and feet with distinct carpals, metacarpals,
   phalanges, tarsals, metatarsals and believable joint spacing. Model
   thumb opposition, finger flexion, heel support, arch and toe roll.
   Keep the simplified guide useful for inspecting the same motion.
2. Choose a mechanical structure before materials. Use named Seedpath
   choices for load-bearing frame, spine, chest, shoulder and hip mounts,
   limb sections, joint axes, actuator placement and end effectors. Each
   choice constrains later ones. Resolve valid combinations directly and
   report impossible explicit requests.
3. Demonstrate visibly different working architectures. Include a frame
   driven by exposed hydraulic cylinders, a compact rotary-drive body
   and an articulated linkage with separated rails. Vary the structure
   within each family. Match mounting points, stroke, gear or linkage
   travel and clearances to the selected proportions and intended motion.
4. Route hoses and cables through anchored guides with slack for extension,
   a minimum bend radius and service loops near hinges. Keep endpoints on
   the fittings. Check the swept path against the moving mechanism.
   Represent travel geometrically without claiming hydraulic simulation.
5. Allow substitution at named limb sockets on either side. Fit biological
   and mechanical sections at a stable interface with compatible lengths,
   axes, covers and equipment anchors. Preserve the identity and motion
   of unaffected parts. Keep robot heads in BTFaces and support a bare
   mount or custom head.
6. Expose explicit damaged, immobilized and missing-component configurations.
   Resolve dependent parts, hoses, attachment points and available actions
   together. A missing hand cannot hold a bar. A disabled leg needs a
   supported stance or an unavailable locomotion result. Define safe
   release or refusal when equipment or an active task loses its support.
   Keep the workshop able to inspect and reproduce each case.

### Acceptance

- Verify joint limits, pin coincidence, rigid link lengths, piston
  engagement, cable endpoints, bend radius and clearance across the entire
  supported travel. Extend the [form checks](../tests/forms_check.gd) with
  deterministic sweeps beyond the gallery. Include every architecture,
  the six builds, mirrored substitutions and damaged assemblies.
- Count structural choices independently of color and head style. Force
  each architecture on the same seed and vary seeds within each one.
  For intact equivalent rigs, compare grip, foot and head frames through
  the same actions. Test unavailable actions and loss of support mid-task.
- Exercise the existing animated skull and all ten robot head layouts
  with moving mounts. Inspect large pods, horns, antennae and gimbals
  against shoulders and equipment. Repeat clean export, detail changes,
  mixed crowd measurements and repeated creation and removal.

### Rendered comparison

Show the original and refined skeleton in hand and foot close-ups.
Render a 25-body machine lineup with a common finish and the same head
or bare mounts so construction is visible. Include a matched-seed sheet
for each forced architecture, plus mixed limbs and intact, damaged and
missing-part variants. Follow the pins, actuators and cables in slow
motion through a full reach, squat, lift and stride. End on the same
task performed by the human, skeleton and machine with animated heads.

## Completing a tranche

1. Start from the last accepted `main` revision. Record the baseline,
   candidate scope and pass criteria. On resumption inspect the worktree,
   latest commits, checks and evidence. Continue the first unfinished row
   without discarding existing work or repeating an accepted tranche.
2. Add focused checks for the supported behavior and its failure cases.
   Register new suites in [the aggregate check](../tools/check.py).
   Test geometry and motion numerically where possible. Avoid tests whose
   only purpose is to assert that an old implementation has disappeared.
3. Update the [generation contract](../spec/BEHAVIOR.md), self-contained
   [add-on guide](../addons/bthumanoids/README.md), [workshop guide](workshop.md),
   [development guide](development.md) and [index](README.md) as affected.
   Move delivered behavior out of [future work](future.md). Update the
   status at the top of this plan and link each completed row to its
   implementation in the generation contract. Record measured limits and
   deviations there. Keep the plan as a historical reference when complete.
4. Run `python3 tools/check.py --output dist` from the project root for
   every implementation tranche. It includes the offline Perfect Doc
   check, clean import, tests, packaging and an exported consumer. Treat
   errors, leaks, missing success markers and failed exports as failures.
   For documentation alone run `perfect-doc --no-banner check . --offline`.
5. Complete the [rendered comparisons](#rendered-comparisons) and specific
   acceptance checks on the final candidate. Examine every reference
   identity. Record actual measurements and review findings. Fix issues
   and rerun affected checks and captures. Verify the delivered movies
   play and the offline bundle opens without access to the source checkout.
6. Commit the tested tranche directly to `main` and push it. Verify that
   the remote contains the commit and that the applicable package and
   workshop workflows pass. Keep fixes with that tranche until it passes.
   Do not start the next row with failed checks or missing evidence.
7. Report the accepted commit and CI links, previous revision, checks run,
   cost changes, comparison links, worst remaining case and next row.
   If blocked, preserve progress and report the exact failed command,
   identity, pose or missing resource and what still needs verification.

### Final review

Deliver a navigable offline collection of the baseline and six accepted
stages. Include the 25-person comparisons, key movies, hardware and timing
tables, supported action and equipment combinations, known limitations,
and links to the tested commits. Finish with a clean install demonstration
of the standalone add-on and a second demonstration with BTFaces attached.
