# BTBodies design for movement, environment and physical change

**Proposed.** The [original six tranches](BTBODIES_DESIGN.md) are complete.
[How BTBodies works](architecture.md) and the [generation contract](../spec/BEHAVIOR.md)
describe today's library. Everything below is a design target. Proposed
names and thresholds are starting decisions for implementation.

Start with a worker carrying a case up a gangway. One foot is still on
the ramp when the other lands on a rolling deck. Can the worker keep both
grips, finish the step and brace as the ship stops? This is the first
priority for Titans of the Sand. Use the same support model for uneven
ground, stairs and moving platforms in any Godot game.

Garments, machine construction and changing physical condition follow.
Movement personalities come last. All four earlier tranches must work
with the existing gait and action planner.

## Goal prompt

For the environmental interaction work alone, use this limited scope.

> Implement only [environmental interaction](#1-environmental-interaction)
> in BTBodies. Follow the [shared design](#shared-design), the
> [rendered comparison procedure](#rendered-comparisons) and the
> [completion checks](#completion-checks) for this tranche. Work on main.
> Start with the loaded gangway crossing. Deliver the workshop example,
> tests, current guides and the 25-person review. Verify the pushed commit
> and CI. Stop after this tranche. Keep Titans unchanged.

For a separate effort covering the whole plan, use the full prompt below.

> Implement the five tranches of BTBodies `docs/BTBODIES_EVOLUTION.md` in
> order. Work directly on main. Begin each tranche at the preceding accepted
> commit. Own runtime changes, workshop controls, examples, tests, current
> documentation and actual Godot comparisons for all 25 identities. Inspect
> the results, fix failures and repeat the affected checks and captures.
> Commit and push each completed tranche separately. Verify the remote
> revision and applicable GitHub workflows and share its evidence before
> starting the next row. Finish with an offline review of all five stages.
> Keep Seedpath as the only runtime dependency. Do not publish a release
> or change a downstream game.

| Order | Deliverable | Decisive comparison |
| --- | --- | --- |
| 1 | [Environmental interaction](#1-environmental-interaction) | Loaded gangway crossing onto a stationary and a moving deck |
| 2 | [Procedural garments](#2-procedural-garments) | Same cut across bodies, fabrics and actions |
| 3 | [Mechanical construction grammar](#3-mechanical-construction-grammar) | Same constraints across seeds, then one seed across six jobs |
| 4 | [Physical condition and aging](#4-physical-condition-and-aging) | One person over time, including setbacks and recovery |
| 5 | [Movement personalities](#5-movement-personalities) | One body and outfit, 25 movement signatures |

## Shared design

### Separate identity, intent and state

Use the existing [generator](../addons/btbodies/btbodies.gd),
[body](../addons/btbodies/body.gd) and [activity](../addons/btbodies/activity.gd)
as the public entry points. Extend the smallest owner that needs each choice.
Keep runtime and workshop logic in GDScript and Godot shaders. Keep offline
geometry tools and evaluation scripts outside the add-on. Prefer built-in
Godot types and small typed values. Do not introduce a scripting language,
a second animation engine or an application save format.

| Owner | Stable input | Mutable or sampled input |
| --- | --- | --- |
| Person and rig | Seedpath identity, build, proportions, handedness and movement preferences | Explicit edits and measured changes in body shape |
| Activity | Task, requested route, targets, contact order | Progress, committed steps and interruptions |
| Surroundings | Support IDs and local attachment points | Sampled transforms, surface patches and disturbances |
| Wardrobe | Garment identity, pattern, fabric and attachments | Adjustments, motion and wear |
| Machine | Purpose, constraints, construction and mount dimensions | Actuator state, service condition and replacements |
| Game | Character identity and saved choices | Elapsed life, exertion, injury, recovery and maintenance decisions |

Give each independent choice its own named Seedpath child. Keep existing
paths for anatomy, gait, clothing, face age and robot finishes. New paths
in this document are relative to the person. Never consume a global stream
during playback. Changing a sleeve must leave the stride and other sleeve's
random choices intact. A dependent dimension can change when its parent
constraint changes. Expose the selected value and reason when a constraint
limits an edit. Reject impossible combinations before changing the actor.

### Order of evaluation

1. Resolve stable traits, shape, equipment, available limbs and task limits.
   Prepare shared geometry for that resolved shape. Validate new requests.
2. Plan support changes and contacts in route or support space. Apply
   preferences only to unconstrained choices. Give task feasibility and
   existing grips priority over expressive movement.
3. Sample the surroundings and condition at the requested time. Solve
   balance, feet, carried object, occupied hands, free limbs and gaze.
   Publish one pose for every form. Apply head-local motion once.
4. Drive skin, rigid parts, clothing and attachments from that pose. Keep
   detail selection and visibility independent of the simulation clock.
5. On forward playback, emit each crossed event once in time order.
   A direct seek restores the pose and ownership silently. Replaying
   the same interval from the same inputs must reproduce its events.

A pause, seek or offscreen frame cannot accumulate drift. For a changing
world, require a recorded sequence or a reproducible function of time
for replay. Never claim that a live physics query can reproduce yesterday's
deck motion. Store the short history needed for secondary movement with
the actor or derive it from the plan. Reset it at teleports and discontinuities.

### Workshop and integration

Extend the existing [workshop](workshop.md). Give each tranche a single
place to edit its inputs, inspect effective choices, reset one value or
restore generated values. Include those choices in **Copy example**.
Keep paired views locked to the same camera and clock. Allow one deliberate
difference per comparison. Label fixed overrides, automatically limited
values and unavailable actions. Use metres, seconds, radians and the
public −Z forward frame at the API boundary.

Keep the bare mount, custom head, BTFaces portrait, skull and robot options
working. Verify the exported consumer with only Seedpath. Put optional
BTFaces coordination in the workshop or host. If a shared interface needs
to change, describe the contract on both sides and test each library alone
and together before adopting it.

## 1. Environmental interaction

**Goal.** Keep a person convincingly supported when the floor moves under
them. Start with the [existing footprints and contact schedule](../spec/BEHAVIOR.md#activities).

### First trial for Titans

Use a standalone Godot scene with three supports. Give the ground a
fixed frame and the deck its own moving frame. Hinge the gangway to the
deck and let its far end slide on the ground. Keep the ramp supported
during normal passage. Build the scene with simple geometry and the
existing case. Use the same rig, route, start time and load for each
comparison.

1. Walk from uneven ground to the deck carrying the case. Start with
   all supports stationary. Repeat with the deck pitching and rolling.
   Pause with one boot on each side of the upper seam. Reverse the roll
   while both feet bear weight. Each boot must follow its own support.
2. Once both feet are on deck, brake the platform over a short, finite
   interval. Keep both hands on the handles and lower the stance.
   Once stable, place the case at a clear target on the deck.
   Verify that it follows the deck after release. Cross back empty-handed
   and repeat the disturbance with a reachable rail, then at an opening.
3. Put a barrier beside the landing. Permit the empty-handed passage
   when it fits. If the case would strike the barrier on the turn, stop
   before committing the step and report the obstruction to the caller.
   Repeat with a wider opening to demonstrate a successful loaded turn.

### Division of responsibility

Titans already schedules deck traffic, reserves cargo and directs people
to shelter. Its character system adjusts sampled poses for deck tilt and
blends that correction out on the ramp. In a future integration, give
BTBodies the support frames, gravity direction, available rail segments,
clearances and requested task. Apply the resulting pose once. Do not add
the game's existing tilt correction to that pose.

| Host game | BTBodies |
| --- | --- |
| Choose a route, reserve space and assign work | Check the next step, body and carried load against the supplied geometry |
| Supply transforms and surface samples at known times | Track each support, solve the planted contacts and adapt the stance |
| Reserve a rail or mark it unavailable | Check reach and occupancy of the hand, then grip or brace without a rail |
| Request a slower pace, a stop, shelter or resumption | Finish a safe transfer, report blocked motion or support loss and expose the held state |
| Keep cargo reservations and authorize placement | Preserve the grip through a supported stop and report the transfer once |

Use the game's tilt policy as a **workshop input sequence**. Slow from
8° combined tilt, request shelter at 12° and brace at 16°. Ease out of
the brace below 14°. Resume ordinary duties after three continuous
seconds below 9°. Test a brief return to level that ends just before
the timer expires. The game supplies these decisions. Leave the angles
and timers out of the library's default motion rules.

### Build

1. Accept optional support samples in the caller's starting frame. Each
   sample supplies time, stable support ID, rigid transform, local surface
   point and normal, usable extent and optional rail segment. A Godot
   example can query physics on the physics thread and pass the results
   to the library. Provide analytic fixtures for tests and scrubbing.
   With no provider, use existing planned supports.
2. Probe the next heel, ball and toe and the path between them. Validate
   support width, slope, riser clearance, leg reach and an unobstructed
   swing. Sweep the body and carried case through turns against the
   caller's obstacle bounds. Try deterministic changes to step height,
   length, lateral location and timing before reporting a blocked route.
   Leave route finding to the game.
3. Store a planted point in support-local coordinates. At sample time map
   it through the current support transform. Roll from heel to toe around
   the active contact. Blend ankle pitch, roll, knee bend and pelvis height
   while preserving segment lengths. Allow two feet on different supports.
   Use the same surface plane for the visible skin, shoes and mechanical feet.
4. Estimate acceleration from fixed-time support samples. Use the projected
   load and stance to limit lean. Widen the next stance, take a recovery
   step or reach for a rail with a free hand. Keep the rail grip local to
   its support until release. Add bounded reactions to sudden acceleration,
   impact and a lost foothold. Avoid live unbounded ragdoll simulation.
5. If no reachable support remains, finish a safe committed contact when
   possible. Otherwise report support loss once with the last valid prop
   frame, release only unsupported loads and enter a supported pause or
   return control to the host. Reject invalid transforms, missing sample
   intervals and unreachable targets explicitly. Prevent duplicate
   displacement when the actor is already parented to a moving platform.

### Acceptance and review

Capture the [first trial](#first-trial-for-titans) for all 25 identities.
Show the support ID and active pivot of each foot, both grip errors and
the case owner at the crossing, stop and placement. Compare a world-rooted
actor with one parented to the moving deck. Given the same world inputs,
the resulting world contacts must agree within the [contact tolerances](#completion-checks).
Include a constant-velocity pass to distinguish travel from acceleration.
Repeat a seek just before and after transfer and switch detail levels
mid-step. Verify one release event at placement during forward playback
and that a seek restores the correct owner silently.

Build a workshop course with flat ground, a cross slope, uneven steps,
a low obstacle, a gap and a narrow bridge onto a moving deck. Drive
a repeatable ten-second deck loop with ±6° roll, ±3° pitch and ±0.12 m
heave at different phases. Add a sudden lateral stop, a disappearing
support and an out-of-reach rail. Expose the sample time, current support,
footprints, contact normals and balance target.

Run every identity unloaded and carrying a case. Repeat with and without
a rail. With one disabled arm, verify a free-hand brace on the usable
side and a clear refusal of the two-handed pickup. Film at deck level
and from overhead, including a fixed world camera. Show the same route
on a stationary deck.
Measure planted drift in the supporting object's local frame, sole
penetration, foot clearance, rail error and recovery timing. Test a
stationary deck under different world transforms, reversal, a seek during
double support, dropped updates and explicit rejection of a gap wider
than the reachable step. Confirm that no hand simultaneously claims a rail
and a case handle.

## 2. Procedural garments

**Goal.** Derive cut, construction and movement from body measurements and
fabric. Extend the [existing fitted layers and split coat](../spec/BEHAVIOR.md#clothing-and-equipment).

### Build

- Resolve named choices under `clothing/pattern`, `clothing/fabric` and
  `clothing/wear` per garment and panel. Keep recipe and dye independent.
  Begin with a shirt and trousers, then a jacket, split coat and scarf.
  Retain the existing boots, hats, gloves, belts and equipment.
- Draft front, back, sleeve, collar, cuff, waistband, leg and pocket panels
  from measured circumferences, lengths and ease. Give paired seams a
  shared direction and explicit correspondence along their lengths.
  Validate winding, positive area, matched endpoints and the intended
  openings. Close a sleeve around its armhole before adding trim.
- Bind fitted panels to the existing skin or joint frames. Use the same
  design at lower detail with fewer samples, retaining openings, seam
  endpoints, pins and contact edges. Generate rolls, fastening locations,
  reinforced knees, pockets, hems, seams and stitches from the pattern.
  A rolled cuff changes coverage, thickness and free length together.
- Give light cloth, canvas and heavy leather distinct mass, bend resistance,
  damping, thickness and stretch bounds. Derive a small set of moving
  strips for loose sections. Pin the attached edge, constrain extension
  and clear limbs, seats, lower layers, packs and rails. Use bounded
  fixed-time samples for motion, with a settled fallback for discontinuities.
- Order layers from skin outward. Reject incompatible combinations
  atomically. Preserve coverage on human sections of mixed limbs. Keep
  grasp pads, soles, socket covers and equipment anchors clear. Place
  abrasion, dirt, fading, patches and repairs in pattern coordinates so
  they follow the fabric across detail changes and refits.
- Add pattern, seam, clearance and cutaway views to **Outfits**. Compare
  the same pattern on two bodies or the same cut in two fabrics. Expose
  ease, sleeve roll, fastening, wear and secondary motion separately.

### Acceptance and review

Render all 25 people at rest, walking, running, squatting, lifting, seated,
turning and climbing. Show close views of both wrists, armpits, belt,
knees and the seat. Repeat the same coat in light and heavy fabric through
a sudden stop and a deck disturbance. Include fresh and repaired versions.

Check seam correspondence and tension, uncovered gaps, inversions,
sampled skin and layer clearance, pinned edge drift, free hem extension
and settlement after stopping. Test cuffs through maximum flexion, a
mechanical replacement, a pack over the coat and a repeatable scrub after
a teleport. Measure both simulation nodes and rendered cloth. Distinguish
intentional overlaps at plackets and tucked seams from unintended clipping.
Report the worst visible intersection and correct persistent intrusions.

## 3. Mechanical construction grammar

**Goal.** Infer a machine's work from its silhouette and the way it takes
a load. Keep the [three drive families and common sockets](../spec/BEHAVIOR.md#mechanical-and-skeletal-assemblies)
as building blocks. The present resolver chooses compatible parts. Extend
it to derive dimensions, limits and motion from the work those parts do.

### Build

Begin with the following six purposes. Treat each as a range of requirements
with visible consequences. Permit a user to specify key constraints directly.

| Purpose | Driving constraint | Structural and motion consequences |
| --- | --- | --- |
| Industrial | Repeated work under load | Cast housings, oversized hydraulics, reinforced feet, measured power strokes |
| Precision | Small placement error | Compact actuators, fine manipulators, protected bearings, controlled final approach |
| Agricultural | Reach over soft ground | Long limbs, exposed serviceable linkages, broad foot contact and high clearance on return |
| Expedition | Operation far from service | Sealed joints, guards, redundant runs and continued limited motion after a fault |
| Salvage | Available replacement parts | Mismatched housings, visible adaptors, repaired lines and a pace limited by the weakest compatible side |
| Heavy labor | High peak lifting moment | Massive shoulder yoke, reinforced spine, rear counterweight and a deliberate braced stance |

1. Extend [structure](../addons/btbodies/structure.gd) with a small set of
   typed rules. Resolve purpose, load, reach, precision, exposure and
   serviceability first. Derive the supporting frame, footprint, mass
   distribution and joint ranges, then drives, guards, lines and tools.
   A larger load can require a wider stance, stronger spine and larger
   actuators. A larger actuator can rule out a housing or reduce flexion.
   A second feed is available only with room for two clear routes.
2. Propagate explicit constraints before drawing eligible alternatives
   from named children of `body/machine`. Enumerate candidates in a stable
   order. Check dependent clearances through the full required range.
   Backtrack only within the finite candidate set. Return the conflicting
   requirements when it is empty. Retain the last working assembly.
3. Supply [mechanism](../addons/btbodies/mechanism.gd) with the resolved
   pins, axes, strokes, stops, speed limits and cable anchors. Derive
   approximate load capacity from lever arms and drive limits. Check
   cylinder engagement, bearing alignment and linkage singularities.
   Route hoses around the swept volume with a minimum bend radius and
   enough service slack. Carry loads through visible mounts.
4. Apply acceleration, braking, take-up on reversal, bounded backlash and
   settling to **planned** joint travel. Slow or reject tasks beyond the
   machine's limits. Keep locks on planted feet and held objects. Changing
   the drive must affect travel time or range in a directed trial.
   Expose the feasible range to the planner. Report approximations
   as animation limits, without implying engineering load certification.
5. Reuse rigid geometry and the shared finish palette. Keep neck, eye
   alignment, hands, soles and limb interfaces compatible with the existing
   forms. Check the swept head envelope at the shoulder. Keep optics and
   head mechanisms in BTFaces. Make the purpose legible with a bare mount.
6. Extend **Structure** with a choice trace, excluded parts and reasons,
   load path, mass estimate, swept volumes, drive travel and cable guides.
   Let the user lock one subassembly and regenerate the remaining choices.

### Acceptance and review

Render the 25 seeds for each of the six purposes with a fixed finish,
camera and task. Include a single seed in six columns, with and without
heads. Show a loaded lift, precise placement, reversal, a step on the deck
and a failed or replaced actuator. Inspect close views of a shoulder,
elbow, hip, foot, manipulator and cable at both travel limits.

Sweep at least 256 seeds per purpose. Record distinct structural choices
excluding color, and closest silhouettes. Each purpose must admit multiple
working assemblies. Exercise every supported drive and socket, an
impossible requested combination, a fault with and without redundancy,
and a replacement on one side. Verify actual travel, rod engagement,
clearances, hose length and bend, foot support and load limits over the
whole action. A part that cannot reach a grip must cause replanning or a
clear failure before transfer. Repeat with all ten BTFaces layouts across
the cast and with a custom head.

## 4. Physical condition and aging

**Goal.** Follow one individual through years of change and short periods
of exertion, injury and recovery. Keep their identity recognizable. The
caller decides what happens to the character and when.

### Build

- Preserve the original [physical profile](../spec/BEHAVIOR.md#physical-profiles),
  gait settings and machine construction. Resolve the effective
  shape, capacity and movement from these plus a caller-supplied condition
  at a given time. Use the existing initial age once. Clamp edited age
  to the supported adult range shared by the two generators. Expose it
  to the caller for coordinated face generation.
- Accept absolute samples or a starting state plus timed changes. Use
  elapsed seconds within a task and a separate age in years. Validate
  ordering, finite values, side, affected joint and available component.
  Define tie breaking by input order. Replay from a known state on seek.
  Do not infer elapsed years or recovery from wall time, visibility or
  frame count. Keep persistence and game rules with the host.
- Separate slow changes in muscle development, disuse, tissue distribution,
  weight and posture from temporary breathing, effort and fatigue. Apply
  the existing age response once. Preserve bone lengths for adult weight
  changes. Vary endurance and recovery independently of age. Show a tired
  version of the same gait through altered cadence, reach and rest timing.
- Let a localized injury limit load, range or support duration on its side.
  Favor the other leg, guard the arm, shorten a step or use a rail. Redistribute
  work only when the remaining contacts can support it. If a required grip
  fails, use the existing release policy and publish the prop frame once.
  Show gradual recovery and allow persistent limitations.
- Support replacing a limb through the existing sockets, refitting the
  surrounding garment and adapting the action to the new range. Model
  rehabilitation with an adjustable return of coordination and capacity.
  For machines, express wear as play, reduced travel or a slower drive.
  Repair or replace one component without regenerating the rest. Preserve
  the replacement's identity through later condition changes.
- Prepare shape and wardrobe changes together outside the animation loop.
  Swap them at a safe boundary with the same root, support, attachment
  and prop transforms. Revalidate the remaining route. Apply urgent loss
  of function immediately, even if the replacement mesh is still loading.
  Share only immutable prepared resources. Keep fatigue and injury local
  to each instance.
- Add a timeline to the workshop with baseline, current and recovered
  states. Scrub, replay, reset and copy the same sequence. Display effective
  age, measurements, side, available actions and the limiting factor.

### Acceptance and review

For each of 25 identities show the same person as a younger adult, at
midlife and later in life. Hold grooming and camera fixed. Separately
show training, disuse and weight change at fixed age. Compare a rested
walk and lift with exertion, a guarded step, recovery, a prosthetic and
retraining. Repeat an analogous wear, fault, repair and replacement
sequence for 25 machines. Show one combined timeline on the moving deck
in layered clothing with a matching head.

Compare direct sampling with continuous playback, pause, reverse scrub
and offscreen return. Test simultaneous events, a change during a loaded
step, a failed refit and independent instances sharing the same initial
resources. Recovery to baseline inputs must reproduce baseline measurements
and motion unless an explicit lasting change remains. Check the collar,
grip, shoe and garment fit at every refit. Verify that a repair to one
component leaves unaffected choices intact.

## 5. Movement personalities

**Goal.** Give recognizable timing and carriage to people with identical
proportions. Preserve the physical differences already produced by
[profiles](../spec/BEHAVIOR.md#physical-profiles) and [gait](../spec/BEHAVIOR.md#pelvic-proportions-and-gait).

### Build

- Add an independently selectable movement profile. Default it from
  `body/movement/<trait>`. Support copying the resolved profile to another
  rig and a neutral setting for controlled comparisons. Keep stature, joint
  lengths, base stride and physical cadence in the existing profile.
- Use bounded continuous controls for assurance, restlessness, stiffness,
  coordination, weight transfer timing, hand preference and left/right bias.
  Treat military, practiced manual work and relaxed carriage as editable
  combinations. Let the player author any combination for any build.
- Map assurance to gaze lead, chest carriage and the time spent preparing
  to step. Map restlessness to the interval and size of idle shifts.
  Stiffness changes the distribution of trunk and shoulder rotation.
  Coordination shifts phase between opposing limbs. Limit asymmetry
  around a common mean so the route finishes on target.
- Sample longer gestures by named event index. Ease into and out of them.
  Keep a consistent dominant side through idle, reaching and recovery.
  Reassign a free-hand gesture when that hand is occupied or missing.
  Both grips stay on the case. Never add random displacement to a planted foot.
- Apply preferences in [Motion](../addons/btbodies/motion.gd) and the
  [action pose solver](../addons/btbodies/action_pose.gd). Reconcile stride
  and cadence with requested speed before fixing footprints. Recheck
  clearance and joint reach. Respect the fatigue and injury limits from
  [physical condition](#4-physical-condition-and-aging) and the travel limits
  of [mechanical assemblies](#3-mechanical-construction-grammar). Keep
  preferences stable through exertion, recovery and changes of equipment.
- In the workshop, independently lock body, outfit and movement identity.
  Show the effective period, preferred hand, hand swing, torso turn and
  weight transfer. Offer normal speed, shared phase and silhouette views.

### Acceptance and review

Render 25 movement seeds on the very same Balanced `port/11` rig, fixed
pelvis, head, base outfit and camera. Use the same actual shape for every
column. Hide face, color and labels in a second silhouette pass. Show
30 seconds of idle, start, walk, speed change, turn, reach, lift, carry,
place and stop. Include side and rear views. Repeat on the ordinary
generated cast to check anatomical adaptation.

Measure step intervals, arm excursion, trunk counter-rotation, time between
idle shifts and left/right phase offsets. At fixed speed and equal phase,
inspect the closest five pairs after aligning the pelvis. Compare repeated
takes with different tasks. At least two independent timing or carriage
features must distinguish each directed contrast at fixed anatomy. Report
ambiguous pairs and the cues visible in the blind pass. Metrics alone cannot
establish recognizability. Test neutral, opposite endpoints, both hands
busy, missing limbs, interrupted gestures and replay at different update rates.

## Rendered comparisons

Use [the current cast procedure](development.md#review-the-cast) as the
starting point. Extend the drivers for each new trial. A prior revision
may lack the new input. In that case capture the closest supported action,
label the difference, and add a controlled comparison within the new build.

1. Capture the accepted baseline before editing. Use the same Godot build,
   renderer, resolution, lights, lens, floor marks, camera distance and
   sampling times on both sides. Save revision, dependencies, commands,
   effective inputs and any capture-only changes with the output.
2. Use `Seedpath.create(2857927792).child("person", "port/%02d" % i)`
   for indices 0 through 24. Preserve row order. Render the standard walk
   and lift and the tranche's directed trials. Include the full generated
   cast even for the fixed-body personality experiment.
3. Provide paired 5 × 5 sheets, full-size pairs for each identity and
   synchronized 24 fps clips. Show both equal phase and real elapsed time
   for timing changes. Include contact close-ups, failures and the closest
   pairs. Show the unmarked render alongside any diagnostic overlay.
4. Review all 25 at normal speed and step through contact changes,
   reversals and detail switches. Inspect the most difficult cases from a
   second angle. Record the defect, seed, time, correction and repeated
   capture. Recheck earlier trials affected by a shared solver change.
5. Deliver an offline index with relative links to frames, clips, metrics,
   conclusions and remaining limits. Keep these files outside the repository.
   After tranche 5 link the original baseline and all five accepted stages.

## Completion checks

**Correctness.** Add positive tests for supported combinations, rejection
and recovery. Exercise all six builds, both pelvis presets, generated
proportions, extreme edits, all forms and representative mixed limbs.
Sample contacts at 120 Hz and at exact boundaries. Compare playback at
30, 60 and 120 Hz with irregular updates and seeks. Check finite transforms,
joint limits, segment lengths, event order, prop ownership and deterministic
choices. Preserve the existing [behavior contract](../spec/BEHAVIOR.md).

Use 1 mm as the initial maximum error for a locked contact marker in its
support frame and 2 mm for penetration of an intended support by the
visible sole. Measure relative to the active pivot during roll. Exclude
free swing from lock measurements. Keep tighter existing checks. Report
maxima with seed, side, time and frame. For cloth and moving mechanisms
set explicit allowances from thickness, designed overlap and clearance
before the trial. Document any revised bound with measurements and
rendered evidence. Fix persistent clipping, foot skating and grip jumps
even when a sparse measurement misses them.

**Performance.** Repeat the [loading and crowd measurements](development.md#runtime-skinning)
before and after each tranche for 1, 8, 32 and 64 independently timed
actors. Compare a simple scene with the new workload. Include `--mixed`,
`--assemblies` and runs with and without `--heads` where applicable.
Measure cold generation, warm reuse, first visible frame, median and
95th percentile frame time, peak memory, draw calls and retained resources
after churn. Separate simulation, rendering and readback. Measure at
least three warmed runs of equal duration. Investigate a repeatable
increase above 10% in unchanged workloads. Fix or explicitly justify the
cost and record the chosen quality tradeoff before accepting it. Reject
unbounded resource growth. Record hardware, OS, renderer and driver.
Repeat on real Apple Silicon when available. Mark missing hardware results
as unmeasured. Software rendering cannot establish a Mac GPU budget.

**Handoff.** Follow [check and package](development.md#check-and-package).
Run `python3 tools/setup.py` for a fresh checkout, preserving installed
dependencies. Run `python3 tools/check.py --output dist` and verify the
exported consumer with Seedpath alone and the workshop with BTFaces.
Update the public guide, contract, architecture, workshop, reproducible
review commands and [index](README.md) in the same change. Remove delivered
items from [future work](future.md). Record the revision, checks, evidence
and remaining limitations for each tranche. When all five pass, mark this
design completed and move its index entry to history.
