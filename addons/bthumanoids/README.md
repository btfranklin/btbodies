# BTHumanoids for Godot

Generate people, skeletons, articulated robots and joint guides in Godot 4.8 or
later. Extract the package into your project. It includes
`addons/seedpath`, `addons/btfaces` and `addons/bthumanoids`. Keep one copy
of each. When working from source, run `python3 tools/setup.py` in the
BTHumanoids checkout and copy all three folders. Open the project in Godot
to register the classes.

Attach this script to a Node3D in a lit scene. Place a camera at
`(0, 1, -3)` looking at `(0, 1, 0)`.

```gdscript
extends Node3D

func _ready():
    var person := Seedpath.create(2857927792).child("person", "port/00")
    var body := BTHumanoids.new().generate(person, BTHumanoids.Form.ROBOT)
    add_child(body)
    body.walk()
```

## Resolved identities

[Seedpath](https://github.com/btfranklin/seedpath) supplies the person seed.
[BTFaces](https://github.com/btfranklin/btfaces) resolves the head type, age
and appearance before BTHumanoids builds the rig. Use the same snapshot
for a portrait and one or more independent actors.

```gdscript
var people := BTHumanoids.new()
var seed := Seedpath.create(2857927792).child("person", "port/11")
var controls := BTFaces.Controls.new()
controls.age_years = 42.
var identity := people.faces.resolve(seed, controls)
var actor := people.from_identity(identity, BTHumanoids.Build.TALL)
add_child(actor)
actor.walk()
```

`from_identity(identity, build, pelvis, overrides, movement, level)` infers
the form. Set age in the BTFaces controls. A second age in the body
overrides is rejected. The initial human portrait level defaults to 1.
Each actor owns its own head and pose. Reuse `actor.identity` for another
actor or call `people.faces.generate_resolved(actor.identity)` for a
separate head. Read `actor.rig.identity` for the original seed.

## Controls

- `generate(person, form, build, pelvis, overrides, movement)` resolves the
  identity and returns a new node owned by the caller. It defaults to
  `Form.HUMAN`. `Form.SKELETON` gets a skull and `Form.ROBOT` gets an
  articulated head. `Form.GUIDES` shows the pivot alone. Check `last_error`
  if identity resolution or assembly returns null.
- `generate_body` takes the same arguments and defaults to `Form.SKELETON`.
  It leaves the neck free for rig studies and custom attachments. Its
  `identity` is null. All three add-ons are required for this path too.
- Use `BTHumanoids.Build.GENERATED` for a seeded build, the default. Override
  it with `BALANCED`, `LONG_LEGS`, `LONG_TORSO`, `BROAD`, `COMPACT` or `TALL`.
- The optional fourth argument defaults to `BTHumanoids.Pelvis.GENERATED`.
  Use `BTHumanoids.Pelvis.MALE` or `BTHumanoids.Pelvis.FEMALE` to bias hip joint
  spacing toward narrower or wider proportions and coordinate the adult
  shoulder span and soft tissue. The ranges overlap.
  Spacing affects foot placement and pelvic roll. The presets describe
  geometry only and do not assign gender. Read `body.rig.width` for the
  distance between the hip joints in metres.
- Call `body.walk()` or `body.lift()` to start a looping action at phase zero.
  Both actions move the shoulder sockets with the collarbones and shoulder
  blades. Lift assumes a two-handed grip already in place. Supply your own
  prop and place its center at `body.figure.to_global(body.pose.box)`
  during the lift. Each handle lies `0.246` metres to the side and `0.06`
  metres above the center, scaled by `body.rig.height / 1.74`.
  Apply the same scale to the prop. The reference case measures
  0.40 × 0.32 × 0.29 metres. Each cylindrical bar runs along Z and
  measures 0.18 metres long and 0.025 metres across. The fingers fit
  the resulting 0.0335 metre gap between the bar and the case wall.
  Read `body.pose.sides[i].hand` for the grip center in solver space
  and `body.pose.sides[i].wrist` for the wrist joint.
- Set `body.playing = false` to pause. Use `body.seek(0.25)` for a quarter
  cycle. Use `body.set_form(BTHumanoids.Form.SKELETON)` on a bare rig.
  A complete actor keeps its form and age until you detach the head.
- The body faces local −Z, with +Y up and distances in metres. Walk in
  place or move the parent forward at `body.rig.stride / body.rig.period`
  metres per second. The body has no collision or pathfinding component.

The runtime uses GDScript, Godot shaders and the included mesh resources. Keep the
MIT licenses for all three add-ons and the ICT license and credits in BTFaces.

## Machine frames and limb sockets

Every body has a read-only `machine` description. The same identity uses
the same parts on a robot and on a replacement limb. To see which parts
fit each frame, inspect `BTHumanoids.Structure.FAMILIES`.

The robot head and frame share a person seed and match their enamel,
metal trim and signal lights. Changing the
frame keeps those finishes. For a studio scene, give the camera an
environment with sky reflections so the steel bearings reflect light.
The add-on also works with a bare mount or a custom head.

```gdscript
var person := Seedpath.create(2857927792).child("person", "port/11")
var worker := BTHumanoids.new().generate(person, BTHumanoids.Form.HUMAN)
add_child(worker)
worker.dress("coat")
worker.configure_machine({"frame": "linkage", "hand": "claw"})
worker.set_limb("left_arm", "mechanical")
worker.set_limb("right_leg", "mechanical")
worker.lift()
```

Pass a complete set of constraints to `configure_machine(parts)` on
each call. For example, request `{"drive": "hub"}` to select a rotary
frame with a hub drive. Use `{}` to restore the seeded choices. The
other frames are `hydraulic` and `linkage`. A request for a piston on
a rotary frame returns `false`, sets `last_error` and keeps the previous
configuration. Read `machine` for the resolved frame, spine, chest,
shoulder, hip, arm, leg, drive, hand and foot.

### Build a robot for a job

```gdscript
var person := Seedpath.create(2857927792).child("person", "port/11")
var loader := BTHumanoids.new().generate(person, BTHumanoids.Form.ROBOT)
add_child(loader)
if loader.configure_machine({"purpose": "heavy_labor", "load": .93}):
    print(loader.machine_limits().path)
    if not loader.lift(10.):
        print(loader.last_error)
```

Choose `industrial`, `precision`, `agricultural`, `expedition`, `salvage` or
`heavy_labor`. Each has a seeded range for `load`, `reach`, `precision`,
`exposure` and `serviceability`. Override any of these with a value from
0 to 1. The load control sizes the frame. The optional argument to
`lift(payload_kg)` or `follow(plan, payload_kg)` specifies the actual
payload in kilograms. An impossible request leaves the current motion
or construction intact. Read `last_error` for the conflict.

Keep a part across a reroll by including it in the next request, for
example `{"purpose": "industrial", "variant": 3, "drive": "piston"}`.
Variants range from 0 to 999 and leave the person's seed and finish
alone. Save the inputs to repeat an edit. A resolved part list includes
dependent dimensions that cannot be changed independently.

`machine_limits()` returns an empty dictionary without a purpose.
Otherwise it describes estimated mass, two-arm capacity, reach, travel,
stroke, joint clearance, speed, load path and the reasons for exclusions.
Use these estimates for animation only. An impaired drive reduces capacity
and speed. A second feed allows more of each to remain available.

On robots, `motion_duration()` gives the playback duration in seconds.
`seek_motion(fraction)` samples that clock. A powered lift takes up play,
accelerates and brakes at each reversal. Route events remain in authored
plan seconds. Use `seek(phase)` or `seek_time(seconds)` for direct comparisons
at the same pose or plan time. For a shared moving platform, sample the
platform and actor at the same plan time.

### Replace a limb

Call `set_limb(socket, kind, state)`. The sockets are `right_arm`,
`left_arm`, `right_leg` and `left_leg`, in that order, from the
character's perspective. Use `human`, `skeletal`, `mechanical` or
`native`. Native follows the current body form. Explicit choices and
conditions survive a form change. The guide shows the remaining
joints. Read `limbs[socket].kind` and `limbs[socket].state` for each
selection. Invalid combinations return `false` and leave the body alone.
Use `set_limb(socket, "native")` to restore a socket.

| State | Appearance and available tasks |
| --- | --- |
| `intact` (default) | Full movement and contacts |
| `damaged` | A splint and repair bands preserve the working joint |
| `locked` | Elbow fixed at 52 degrees or leg held in a supported stance |
| `missing_hand` or `missing_foot` | Capped wrist or ankle with no end contact |
| `missing` | Covered shoulder or hip mount with the whole limb removed |

Use `limb_frame(socket, site)` for a transform in body-local metres.
The default `mount` is the shoulder or hip. The `hinge` is the elbow
or knee. The `tip` is the grip center or the ball of the foot. Multiply
by `global_transform` for world space. A removed site or unknown
name returns `null`. The mount remains available for a replacement.
Raw solver landmarks are retained for fitting. Use the socket API
to decide whether to display attachments.

Check `supports(action)` before starting an action. Both arms and
hands are required for `lift`, `pick`, `carry`, `place` and `ladder`.
Without them the body can still walk, run, turn, sit and use stairs
with working legs. A locked or incomplete leg sets `supported_only`.
Supply a seat or stand for that body. It can use `park()` or an idle
plan. The workshop provides a stand. The add-on leaves the scenery
and props to the caller. `walk()`, `lift()`, `seek(phase)` and
`follow(plan)` return `false` for unavailable tasks. A plan must
be possible all the way through, including any loaded steps.

If a socket change invalidates the current task, the body stops in a
supported pose, preserving its displacement. The signal
`support_lost(socket, released_prop)` supplies the last held case
transform relative to the starting frame, or `null` for an empty grip.
Use the transform to leave the case in place or transfer it to a physics
body. Restoring a limb leaves playback stopped until you start a task.

A human torso can wear an outfit with replacement limbs. Only the
remaining human sections wear fitted sleeves, trouser legs, shoes and
gloves. A human limb on another form uses the underlying human surface
and its preparation cost. Call `prepare_human` during loading for such
characters. Close robots show fasteners, service markings and machined
edges. Medium detail simplifies the hardware and retains the moving
cables. Far detail drops the loops and simplifies the vents and bearings. All levels retain the same contact frames.

## Plan an activity

Create a separate plan for each body. Distances are metres, angles are
radians and time is in seconds. All targets use the body's starting
frame with −Z forward. A plan may include as many actions as needed.

```gdscript
var plan := BTHumanoids.Activity.new(body.rig)
plan.idle(3., Vector3(.7, 1.6, -1.))
plan.turn(PI / 4.)
plan.travel([.8, 1.25, 2.4, 2.4, 1.15, .8], -.6)
var offset := Vector3(0., .43, -.445) * (body.rig.height / 1.74)
plan.pick_up(plan.end_frame.translated_local(offset))
plan.travel([.65, .92, .72])
plan.place(plan.end_frame.translated_local(offset))
body.follow(plan)
body.playing = false
```

Save the original `body.transform` as `start`. For in-place playback
leave that transform alone. To move a body and a sibling case from a
game's own clock, keep automatic playback paused and do this each frame.

```gdscript
body.advance(delta)
body.transform = start * body.displacement
if body.pose.has_prop:
    crate.transform = start * body.prop_transform
```

The two transforms are absolute from the start. Applying a stride as
well would double the travel. Supply your own prop at the reference
dimensions above. The body publishes the desired frame and never
reparents the prop. Use `body.pose.held` for ownership after a seek.
Keep the case at the placement target when the next action takes over.

- `body.follow(plan)` starts playback at zero and returns false for an
  empty plan or a different rig. Set `playing` to pause or resume.
  `body.elapsed` stops at `plan.duration`. Calling `walk`, `lift` or the
  cycle control `seek` switches back to looping motion.
- `body.seek_time(seconds)` samples silently. `plan.sample(seconds)`
  returns a pose without updating the body. `pose.action` identifies
  the current task. As in the cycle solver, the landmarks inside
  `pose.sides` use +Z forward under `body.figure`.
- Automatic playback and positive `advance` calls emit
  `contact(kind, side, time)` once per event crossed, in chronological
  order. Side 0 is the character's right and 1 is the left. Both hands
  share a single `grasp` or `release` event with side −1. Other events
  are `plant`, `toe_off`, `grip`, `ungrip`, `sit` and `stand`.
  Event times are relative to the plan start. Rewinding and playing
  again replays the events. Use `plan.events` to inspect the schedule.

Plan connected actions together before playback. For example, call
`pick_up`, `turn`, `travel` and `place` in sequence. The worker looks into
the turn as the load rises, steps forward during the last part of the
pivot and looks down before placing the case. The last turning step is
also the first walking step. Use the sampled displacement during the
turn because the worker can already be moving when `travel` starts.
Insert `idle(seconds)` where you want a distinct pause.
Appending a connected action can change
the final poses of the preceding action. Use the completed plan's
event times for contact cues.

Each method below appends to the plan and returns a boolean. Check it
when using variable inputs. A rejected request leaves the plan intact.

| Method | Inputs and behavior |
| --- | --- |
| `idle(seconds, look_at)` | Optional fixed point in start space. The head turns toward it and returns to neutral. |
| `turn(radians)` | Turn in place in either direction, up to one revolution. The hips arc over the planted leg. Allow two steps through a half turn and four beyond it. Carrying a case slows the turn. |
| `travel(speeds, radians)` | One target speed per intermediate step, 0.1–3.4 m/s, up to 1.5 m/s loaded. Optional total yaw, at most 0.50 rad per interval. A preceding turn can supply the first step. Ends at rest. |
| `pick_up(frame)`, `place(frame)` | A level case aligned with `plan.end_frame`. In reference dimensions, center it at (0, 0.43, −0.445) from that frame, within 12, 26 and 31 mm on each axis. Scale the offset and tolerance by height divided by 1.74. |
| `sit(frame, hold)` | Aligned point on the seat surface 0.36–0.53 m above the ground, within 25 mm of the centerline and 32–53% of leg length behind the ankles. The body rises after the hold. |
| `stairs(count, rise, depth)` | 2–128 uniform steps. Use a positive rise to ascend or negative to descend, magnitude 0.04–0.20 m. Depth must fit the foot and be between 0.25 and 0.40 m. |
| `ladder(rungs, count, hold)` | An array of aligned rung center transforms from the ground up, followed by the number of foot levels to climb. Include bars for the hands above the last foothold. The body pauses at the top and climbs back down. |

For a ladder example, use this after the placement in the first snippet.

```gdscript
var bars: Array[Transform3D] = []
for i in range(1, 13):
    bars.append(plan.end_frame.translated_local(
        Vector3(0., .26 * i, -.224 * body.rig.height)))
plan.ladder(bars, 3)
```

Keep each bar within 10 mm of the centerline and 20.6–24.2% of
stature forward. Spacing from the ground and between bars must be
0.214–0.306 m. Rung radius is 12.5 mm scaled by stature, as for the case.
Seat and ladder work require free hands. The solver expects the specified
support surfaces. It does not query the game's collision world.

Call `plan.interrupt(body.elapsed)` to cancel pending tasks. The actor
finishes committed foot placements, returns down the ladder, rises from
a seat or completes a loaded transfer. An interrupted carrier keeps
the case until you append a valid placement. If the case disappears
during an unladen reach, call `plan.interrupt(body.elapsed, true)`.
This retracts the hands and cancels the pickup. Once grasped, the prop
must remain available until release. Interruptions edit the future of
that plan. Keep a separate plan for replaying an unmodified route.

## Moving supports

Build a finite activity and call `ground` once before playback. The
sampler receives seconds since the plan began. Here the deck rolls
about Z. A free hand can grip its rail during the stop.

```gdscript
func deck(t: float) -> Array:
    var frame := Transform3D(Basis(Vector3.BACK, .10 * sin(t)), Vector3.ZERO)
    return [{"id": "deck", "frame": frame, "size": Vector2(3., 12.),
        "rail": PackedVector3Array([Vector3(.41, 1.08, 0.), Vector3(.41, 1.08, -4.)]),
        "brace": smoothstep(2., 3., t)}]

func cross(body: BTHumanoids.Body) -> bool:
    var plan := BTHumanoids.Activity.new(body.rig)
    if not plan.travel([.8, .95, .8]) or not plan.idle(3.):
        return false
    if not plan.ground(deck):
        push_warning(plan.last_error)
        return false
    return body.follow(plan)
```

Return an array of dictionaries. Distances are metres. Use the same
saved starting frame for the route, transforms and gravity (+Y up).
The first sample describes the route layout. Put each planned footprint
over its intended patch at time zero. Later samples move those patches.

| Key | Meaning |
| --- | --- |
| `id` | Distinct, nonempty String, stable across samples. |
| `frame` | Rigid Transform3D. Its origin is the middle of the top surface. Local Y points out of the surface, with at least 0.70 vertical component. |
| `size` | Positive Vector2 with the full local X and Z dimensions. |
| `rail` | Optional PackedVector3Array of two distinct support-local endpoints. Omit unavailable rails. |
| `obstacles` | Optional Array of local AABBs, such as a low beam or landing barrier. |
| `brace` | Optional demand from 0 to 1. A pulse can cue the expected stop before deceleration. |

Supply `id` and `frame` at every sample. Geometry is read at time zero.
Transforms and brace demand are recorded at approximately 30 Hz, including
both endpoints. Supply a deterministic function or a recording. The
sampler runs synchronously during planning. Playback and seeking do not
call it. Keep routes short enough for the available planning time and
memory. There is no physics query or pathfinding in the library.

For a planned pause, pass a zero-based swing index and a positive hold
in seconds, for example `plan.travel([.8, .9, .85], 0., 1, 1.25)`.
The pause needs an interval with both feet planted. The support clock
keeps running. Use walking, turning, stairs, idle, pickup and placement.
Seats and ladders have separate fixed fixtures. Grounding seals the
activity. Make edits and interruptions before grounding. If grounding
fails, read `plan.last_error` and revise the route or finish at an earlier
safe stop. The original plan remains available.

To remove a support, omit its ID from that sample onward. A missing
interval followed by reappearance is invalid. Loss of a required support
ends playback at the last safe sample. Forward playback emits
`support_lost("ground", released_prop)` and a `support_lost` contact.
The signal carries the last held case transform, or null for free hands.
The host decides what happens next. Seeking to the end sets
`pose.support_lost` without emitting an event.

For moving parents, save `start_world` **once** before the activity.
Set `body.global_transform = start_world * body.displacement` after
updating the parent. Do not add the parent's motion again. For a held
case use `start_world * body.prop_transform`. At release, store its
transform relative to the destination support and let that support
carry it. Use the recorded release time when an update skips the event.

`body.pose.balance` is the normalized brace response. The hips shift
and the trunk leans into acceleration and uphill. A free arm opens
to counterbalance. A `brace` cue on a stationary, level deck softens
the knees and opens the free arms without favoring a side.

During idle and planned travel pauses with both feet on one surface,
a worker can take a stabilizing step and return to the original stance.
Sideways motion widens the stance. Braking brings one foot forward.
A case prompts earlier, longer steps. Supply a `brace` cue ahead of a
known stop to allow preparation. Leave room for a step or supply bounds
and obstacles to shorten it or keep the worker in place. Split supports
and brief pauses retain the planted stance.

Read `plan.events` after successful grounding to include the extra
`toe_off` and `plant` contacts. They fit inside the existing pause.

Each side gives `support` (empty during swing), `pivot`, `support_normal`, `rail`
and `grip_error` in metres for a fully engaged grip. Convert landmarks
with `body.figure.to_global(side.pivot)`. Transform normals with the
figure's global basis. A free, working hand can take a reachable rail
during idle. A held case occupies both hands.

## Movement personalities

The optional last argument to `generate` selects how the character moves.
Omit it to generate individual preferences from the person seed. To direct
the performance, start with `Neutral`, `Military`, `Practiced` or `Relaxed`.
Duplicate the chosen preset before editing it.

```gdscript
var people := Seedpath.create(2857927792).child("person")
var cast := BTHumanoids.new()
var style := BTHumanoids.Movement.PRESETS.Practiced.duplicate()
style.handedness = 1.
var worker := cast.generate(people.child("port/11"), BTHumanoids.Form.HUMAN,
    BTHumanoids.Build.BALANCED, BTHumanoids.Pelvis.GENERATED, {}, style)
add_child(worker)
worker.walk()
var partner := cast.generate(people.child("port/12"), BTHumanoids.Form.SKELETON,
    BTHumanoids.Build.TALL, BTHumanoids.Pelvis.GENERATED, {}, worker.rig.movement.values)
add_child(partner)
partner.position.x = 1.
partner.walk()
```

Pass any subset of the following keys. Each accepts a finite number from
−1 to +1. Unspecified controls keep their seeded values. An unknown key or
invalid value makes generation return null.

| Key | Toward −1 | Toward +1 |
| --- | --- | --- |
| `assurance` | Forward lean, longer preparation | Upright, earlier gaze into a turn |
| `restlessness` | Small, infrequent shifts | Larger, quicker shifts and more elbow bend |
| `stiffness` | More torso rotation | More of the turn at the shoulders |
| `coordination` | Arms trail the step | Arms anticipate the step |
| `transfer` | Weight shifts early | Weight shifts late |
| `handedness` | Left leads | Right leads |
| `bias` | Earlier, stronger right swing | Earlier, stronger left swing |

Read `rig.movement.values` for the complete read-only selection,
`rig.movement.preferred_hand()` for the leading side (right at zero)
and `rig.period` for the effective walk cycle in seconds. Copying a style
preserves the preferences. Different legs and physical condition still
affect timing and reach. Plan each route on its own rig. The same list of
speeds can cover different distances as the duration of each step changes.

## Physical profiles

Pass an optional dictionary to change individual traits. Unknown names,
non-numeric values and non-finite numbers reject the request. Age accepts 6 to 85 years, including fractions. For other controls use −1 to +1. Zero selects
the reference value. Omit a key to keep that person's seeded choice.

```gdscript
var generator := BTHumanoids.new()
var person := Seedpath.create(2857927792).child("person", "port/11")
var traits := {"age_years": 44, "shoulder_breadth": -0.45, "thigh": 0.3}
var build := BTHumanoids.Build.BALANCED
var pelvis := BTHumanoids.Pelvis.FEMALE
generator.prepare_human(person, build, pelvis, traits)
var body := generator.generate(person, BTHumanoids.Form.HUMAN, build, pelvis, traits)
print(body.rig.profile.measurements)
add_child(body)
body.walk()
```

| Region | Keys |
| --- | --- |
| Whole body | `age_years`, `muscle`, `body_fat` |
| Torso | `shoulder_breadth`, `shoulder_slope`, `rib_width`, `rib_depth`, `chest_fullness`, `waist`, `abdomen`, `pelvis`, `hip_fullness` |
| Limbs | `upper_arm`, `forearm`, `thigh`, `calf`, `taper` |
| Hands and feet | `hand_span`, `finger_length`, `finger_taper`, `foot_length`, `foot_breadth`, `arch`, `toe_taper` |
| Posture and gait | `posture`, `head_carriage`, `stance`, `step_width`, `weight_transfer`, `cadence`, `stride`, `arm_swing` |

Read `body.rig.profile.values` for resolved inputs and `limited` for the
original requests that reached a limit. The profile records the final
joint spans, bone lengths, foot length, step width, stride, wrist reach
and collar radii in metres under `measurements`. Cadence is in steps per
minute. Generate another body to change a trait. Use `body.rig.stand()`
for a static pose dictionary in a custom renderer.

The pelvis selector sets a starting frame. With the same build and
controls, the female preset places the adult hip sockets farther apart and
shoulders closer together than the male preset. It also favors a fuller
chest and hips, a narrower waist and slimmer arms. The generated preset
keeps a central shoulder span and lets the seed drive chest fullness.
Use `shoulder_breadth`, `shoulder_slope` and the local girth controls to
vary the shape within each preset. The selection leaves the face and
movement preferences alone. For an explicit age,
pass `age_years` in the overrides to `generate` or in the controls to
`BTFaces.resolve`. Both paths use one age for the head and body.

### Childhood and adolescence

Set `age_years` explicitly for ages 6–17. Omitting it generates an adult.
Keep the seed and build fixed to grow the same character. A balanced
build stands about 116 cm at 6 and reaches 174 cm at 18. Younger
characters have shorter legs relative to the torso, shorter strides
and quicker steps. The pelvis choices share the same geometry and gait
through 13. Adult traits emerge gradually between 13 and 18.

```gdscript
var person := Seedpath.create(2857927792).child("person", "port/11")
var body := BTHumanoids.new().generate(person, BTHumanoids.Form.HUMAN,
    BTHumanoids.Build.BALANCED, BTHumanoids.Pelvis.GENERATED, {"age_years": 9})
body.dress("fitted")
add_child(body)
body.walk()
```

BTHumanoids sizes the head and fits the collar. BTFaces shapes the
features and selects grooming. To advance a complete actor to another
age, resolve the same seed at that age between activities and recreate
the actor with its outfit.

## Physical condition

Use `body.set_condition(state)` for an absolute snapshot. Use
`BTHumanoids.Condition` when several changes share a task clock. The game
owns that clock and decides when a person ages, rests or receives care.

```gdscript
var task := BTHumanoids.Condition.new({"endurance": .7}, [
    {"time": 2., "duration": 4., "effort": .9, "fatigue": .8},
    {"time": 5., "limbs": {"left_arm": {"joint": "elbow", "injury": .55}}},
    {"time": 9., "duration": 3., "recovery": .8,
        "limbs": {"left_arm": {"injury": .1}}},
])
if task.error.is_empty() and body.set_condition(task.sample(6.)):
    print(body.condition_limits())
    body.walk()
```

Supply changes in ascending order of nonnegative seconds. Ties use input
order. Each change edits only the named properties, including individual
properties on a socket. A positive `duration` interpolates numeric task
values from the value at that instant. Age, training, weight and strings
switch at the start. Sample again at any time, including an earlier time.
Check `task.error` before sampling. Invalid or negative times yield `{}`,
which resets the body to its original profile and socket choices.

| Field | Meaning |
| --- | --- |
| `age_years` | Absolute age clamped to 6–85 for a bare rig. Omit this field for complete actors, which inherit age from their identity. |
| `training`, `weight` | Offsets from −1 to 1 for disuse through training and weight loss through gain. Neutral is zero. |
| `effort`, `fatigue`, `endurance`, `recovery` | Values from 0 to 1. Effort affects breathing. Endurance moderates fatigue. Recovery subtracts from it. Endurance defaults to 0.5 and the others to zero. |
| `limbs` | Map each affected socket to a partial edit. Use `left_arm`, `right_arm`, `left_leg` or `right_leg`. |
| `joint`, `injury` | Shoulder, elbow, wrist or hand for an arm. Hip, knee, ankle or foot for a leg. Use lowercase names. Injury runs from 0 to 1. At 1 the joint loses function. |
| `kind`, `state` | The same values as [set_limb](#replace-a-limb). Specify both when restoring a missing limb. |
| `replacement`, `coordination`, `wear` | A nonempty component ID, coordination from 0 to 1 (default 1) and wear from 0 to 1 (default 0). Choose `mechanical` for a prosthesis. Keep the ID stable through rehabilitation or repair. |

Read `body.condition` for a copy of the current input. Check
`body.condition_limits()` for effective age, fatigue, speed, capacity in
kilograms and the limiting factor. Check `body.supports(action)` before
starting an action. A required contact or payload failure parks the actor
and emits `support_lost` with the last held prop frame. Let the game take
over the case. Scrubbing the condition alone cannot resume an interrupted
activity. Restore the plan and its time explicitly.

Use `body.motion_duration()` and `body.seek_motion(fraction)` to play a
cycle or route at the current rate. `seek_time` takes authored plan seconds.
A direct sample changes the condition at the current pose. It does not
integrate historical speed changes. Save the action clock separately if
the game changes the rate during a task.

### Prepare a shape change

Build a new shape between activities. To spread work across loading and
handoff, call `var fit := body.prepare_condition(state)` on the main thread
while the old outfit is visible. Check for an empty result and read
`body.last_error` on failure. Finish the current task, park the body and
call `body.apply_condition(fit)`. The fitting belongs to one body and can
be applied once. Discard and prepare again after changing the rig, sockets,
machine design or outfit. A robot switches to the new reach, drive travel
and payload limits when the new rig takes effect. Create the next activity with the new `body.rig`.

For a loss of grip during loading, apply the injury immediately with
the current shape values. Prepare the later fitting with any lasting
injury included. Keep the attached head or replace it with a matching
portrait at the handoff.

## Human bodies

Use the same generator for preparation and creation. This example
assumes a lit scene with a camera, as above.

```gdscript
var bodies := BTHumanoids.new()
var person := Seedpath.create(2857927792).child("person", "port/11")

func _ready():
    var identity := bodies.faces.resolve(person)
    if not bodies.prepare_identity(identity, BTHumanoids.Build.BALANCED):
        push_error(bodies.last_error)
        return
    var body := bodies.from_identity(identity, BTHumanoids.Build.BALANCED)
    add_child(body)
    body.walk()
```

- `prepare_identity(identity, build, pelvis, overrides, movement, level)` loads a
  human body and its starting portrait synchronously. Pass the same arguments
  to `from_identity`. Both default to portrait level 1. Loading uses the
  effective shape after life history. Check `last_error` if loading fails.
- Each generator has a `portrait_cache` with room for 16 portrait levels.
  Assign a `BTFaces.PortraitCache` to share it with a portrait screen or
  change its capacity. To stage another level over several frames, use
  `bodies.faces.prepare_resolved(bodies.portrait_cache, identity, level)`
  and call the returned job's `advance()` once per frame until it returns true.
  Eviction leaves attached heads, expressions and materials intact.
- For a body alone, call `prepare_human(person, build, pelvis, overrides, movement)`. It runs
  synchronously and returns false for invalid inputs. The first use of a
  new body can take several seconds. Generating a human or switching to
  the form on a cache miss does this work immediately.
- Each generator keeps the four most recently used sets of geometry.
  One set includes about 10.7 MiB of pose data and three meshes. Use
  matching person, build, pelvis, physical traits and movement values. For a larger cast, create
  each body as you prepare it and keep the nodes. Eviction leaves live
  characters intact. Release the generator to drop the cache.
- A complete actor inherits its portrait skin color. For a custom
  attachment, set `body.skin_color` to match its neck.
- Read `body.active_detail` to see the current human mesh. With
  `BTHumanoids.Detail.AUTO`, the initial selection is close at 320 projected
  pixels and above, medium at 100–319 pixels and far below 100 pixels.
  The switch points move by 10% with direction to avoid flicker. With
  no active camera, automatic selection uses close detail.
- Use `body.set_detail(BTHumanoids.Detail.MEDIUM)` to lock a level. The
  other choices are `CLOSE`, `FAR` and `AUTO`. A portrait with its own
  projection and detail controls follows its own size on screen.
- The GPU moves the visible surface. Use pose landmarks for interactions.
  The stored mesh positions describe the first walk sample. The supplied
  shirt and shorts are part of the surface material.

### Prepare a skin during play

Use `motion_for_identity(identity, build, pelvis, overrides, movement)` to
obtain the same rig, including life history, without creating a node or
baking a human skin. A distant figure can use this rig to start walking
while the detailed body is loading.

`prepare_skin` takes those same five arguments. It accepts a human
identity and returns a `BTHumanoids.SkinPreparation` or null with
`last_error`. Each cold request starts one worker. Keep one job active
at a time for a crowd. Start and advance jobs on the main thread. The
last advance creates meshes and uploads the texture, so budget for the
upload. A cache hit is ready immediately.

```gdscript
var skin := people.prepare_skin(identity)
if not skin:
    push_error(people.last_error)
    return
while not skin.advance():
    await get_tree().process_frame
```

Prepare the portrait separately with `faces.prepare_resolved`. Once both
jobs finish, call `from_identity` with the matching inputs before the
entries can be evicted. On departure, use `skin.request_cancel()` to
discard the result and keep polling `skin.advance()` until it returns true.
This signals completion of cancellation, with no new geometry. Cancel
any pending portrait separately. During teardown, `skin.cancel()` or
dropping the last reference waits for the worker to stop at a sample
boundary. Existing bodies keep their own geometry.

### Display a host pose

Begin with a fresh `body.rig.stand()` or `body.rig.walk(cycle)` sample.
Adjust its joint positions and frames in rig metres, +Y up and +Z
forward. The body turns that space to Godot's −Z forward. For example,
a host can supply a specific gaze and hand closure during a walk.

```gdscript
var sample := body.rig.walk(cycle)
sample.look = Basis(Vector3.UP, .24)
sample.sides[0].curl = .8
if not body.apply_pose(sample, seconds):
    push_error(body.last_error)
```

Supply a complete, physically valid pose. Preserve the solved segment
lengths, joint frames and shoulder girdles. A planted foot with
`support_normal` needs a `pivot` on the support. The method copies the
sample, pauses playback and updates skin, clothing, head attachment
and joint locks at the supplied time. The host moves the root, owns
contact events and samples facial expressions. An isolated pose has no
motion history, so hair and fabric respond to pose, gravity and wind
without estimating inertia from a walk cycle.

### Pose human hands

Set the hand controls on each side before calling `apply_pose`. The
following pose opens the index finger while the other fingers curl.

```gdscript
var sample := body.rig.stand()
var hand: Dictionary = sample.sides[1]
hand.curl = .6
hand.closure = PackedFloat32Array([.55, .04, .62, .7, .75])
hand.spread = .22
body.apply_pose(sample, seconds)
```

Use `curl` for the whole hand, from 0 for open to 1 for closed.
The default is 0.4 for a free hand and 1 for a solved grip. An optional `closure` overrides the five digits in
thumb, index, middle, ring and little finger order. Use `spread` from
0 to 1 to fan the open fingers. It fades as the grip closes.

Supply a rotation in `hand_basis` to orient the palm. Keep `hand`
consistent with the rotated wrist offset. The body limits combined wrist
bend and side tilt for free human hands and moves the hand about the wrist.
Read the resulting frame from `body.pose.sides`. A case, rail or rung
keeps its solved contact. Set `grip_weight` from 0 to 1 to blend in
the handle fit during a reach. A free hand can close without cupping
around a handle. The host still owns elbow placement, forearm
roll and clearance from other hands and props.

## Clothing and equipment

Dress a human at any time. The node keeps its rig, head, motion and clock.

```gdscript
func _ready():
    var seed := Seedpath.create(2857927792).child("person", "port/11")
    var wearer := BTHumanoids.new().generate(seed, BTHumanoids.Form.HUMAN)
    add_child(wearer)
    wearer.dress("coat")
    wearer.equip("pack", false)
    wearer.equip("footwear", "shoes")
    wearer.tailor({"pattern": 11, "fabric": "canvas", "roll": .6, "wear": .85})
    wearer.lift()
```

| Recipe | Contents |
| --- | --- |
| `base` | Starting jersey and shorts, bare feet |
| `fitted` | Shirt, trousers and shoes |
| `gear` | Shirt, trousers, boots, gloves, hat, belt, holster, strap and pack |
| `jacket` | Gear with a long-sleeved jacket |
| `coat` | Gear with sleeves, moving coat tails and a scarf |
| `seeded` | One of fitted, gear, jacket or coat from the person's clothing seed |

Read the current slots in `body.outfit`. Replace them with
`body.dress(recipe)`. Pass a second person seed to `body.dress(recipe, clothing_identity)`
to keep the clothing choices while fitting them to another wearer. Edit one with `body.equip(slot, value)`.
Both methods return false and leave the outfit intact on invalid input
or another form. Switching away from Human hides the outfit. Switching
back restores it. A new body needs its own outfit.

For a complete outfit, pass slot and tailoring dictionaries together.
For example, `body.dress("fitted", seed, {"belt": true, "holster": true}, {"roll": .4})`
fits the final combination once. The recipe supplies the starting cut.
Slot order does not matter. Invalid layers or tailoring leave the wearer unchanged.

- Use booleans for `shirt`, `trousers`, `gloves`, `hat`, `belt`,
  `holster`, `strap`, `scarf` and `pack`.
- Choose `bare`, `shoes` or `boots` for `footwear` and `none`,
  `jacket` or `coat` for `outer`.
- Put trousers on before the belt, then attach the holster. Put the shirt
  on before the outer layer, scarf or strap. A pack needs a strap. Remove pieces
  in reverse order. Missing garments expose the base surface.
- A hat appears when a head is attached. To customize the fit, add a
  direct child Marker3D named `HatAnchor` at the center of the hat band
  in the head's frame. Give it a rigid local transform and optional
  `hat_size` metadata of type Vector2 with positive X and Z radii in
  metres. A malformed marker blocks equipping the hat or attaching the
  head with a hat selected. Read `body.last_error` for the reason.
  Without a marker the hat uses the head's eye frame.
  Check the fit against hair and unusual silhouettes.
- Read `body.equipment_frame("belt")`, `"holster"` or `"pack"` after
  posing for a body-local Transform3D even when that item is off. Multiply
  by `body.global_transform` to place a world object. Unsupported slots,
  other forms and bodies that have never been dressed return null.
- `body.wardrobe.measurements` gives read-only sizing data after dressing.
  Chest, waist, belt and hips are circumferences in metres. The moving
  mounts follow the pose independently of these reference measurements.
- Set `body.coat_motion = false` for a simple joint-driven drape.
  The default uses bounded motion for coat tails and scarf ends.
  Set `body.cutaway = true` to expose half the shirt under the outer
  layer and hide the pack for inspection. Reset it to false for play.

### Tailoring

After dressing a human, read `body.tailoring` for the effective settings.
Pass any subset to `body.tailor(edits)`. It returns false and keeps the
entire previous fit if a value or key is invalid. Equipping a layer keeps
these settings. Dressing again restores the seeded defaults.

| Key | Values and effect |
| --- | --- |
| `pattern` | Integer seed for a shared cut, or −1 to use the wearer. Supply the same ease, roll and fastening to reproduce a cut on another body. Dye and repair locations follow the wearer. |
| `fabric` | `light`, `canvas` or `leather` for thickness, finish and motion |
| `ease` | 0 to 1 for close to loose fit |
| `roll` | 0 to 1 for full sleeves through a thick roll near the elbow |
| `fastening` | `buttons`, `zip` or `open`. The open outer layer reveals a strip of shirt. |
| `wear` | 0 to 1 for clean through faded, scuffed and repaired |
| `view` | `normal`, `pattern`, `seams` or `clearance` |

Fitted clothes share the skin surface. The coat and scarf use a small
grid with local contact constraints. Check unusually bulky layers and
props in motion. They can cross between samples.

## Head attachments

Complete actors start with a [generated head](#generated-heads).
Use `generate_body` for a custom scene, or call `detach_head()` and
keep or free the returned node. Detaching clears the resolved identity
and releases its age and form constraints. The rig retains the seed.

The BTFaces human portrait supplies a live `HatAnchor`. A custom head
can emit `fittings_changed` when an independent turn moves that marker.
The body refits the field hat and disconnects the listener on detachment.
A portrait that implements the fitting interface also arranges the hair.

### Fitted headwear

To sew the layers during loading, pass a successful
`BTHumanoids.Headwear.plan(head, choice, restyle)` to
`BTHumanoids.Headwear.prepare(head, plan)`. Poll the returned job with
`advance()` once per frame. On completion, call `equip_headwear` on the
wearer or `Headwear.mount(parent, head, plan)` for a portrait. The head
keeps one prepared set. Changed layers or measurements trigger a fresh fit.
Use `request_cancel()` and keep polling, or `cancel()` to join on shutdown.
Prepare covered hair separately with the BTFaces portrait before sewing.

Attach a human portrait to a human body before selecting a pattern.

```gdscript
var answer := body.equip_headwear("helmet", false, ["cap"])
if answer.decision == "incompatible":
    print(answer.section, " · ", answer.reason)
else:
    print(answer.choice, " · ", answer.reason)
```

`BTHumanoids.Headwear.plan(head, choice, restyle, alternatives)` previews
the result. The second argument to `body.equip_headwear` permits a
temporary restyle. It defaults to false. The third is an optional array
of alternatives to try in order. Read `body.get_headwear()` for the
applied fit. Pass `"none"` to restore free hair. A refusal changes
neither the outfit nor the attached head.

| Patterns | Fit |
| --- | --- |
| `desert_hat`, `cap`, `closed_cap`, `helmet` | Felt brim, visor with or without a rear opening, rigid shell |
| `hood`, `shawl` | Draped fabric with enclosed nape |
| `desert_wrap`, `turban`, `bandana`, `braid_wrap` | Wrapped panels with side knot, deep pocket, short binding or rear exit |
| `dust_cover` | Lower face with room for beard and jaw travel |
| `goggles_over_wrap`, `hat_over_scarf` | Goggles over a desert wrap or a felt hat over a bandana |

Recipe hats and `equip("hat", true)` use a desert hat with restyling
enabled on measured heads. Other heads keep the marker-based field hat.
A custom head can opt in by providing `get_head_fit`, `headwear_block`,
`inspect_headwear` and `fit_headwear` with the BTFaces headwear contract.

Long hair can use optional `fit_back(chest, depth)` and `clear_back()`
methods. The body supplies a rigid frame at the base of the neck,
with +Z back, and approximate depth to the clothed back in head-local
meters. This leaves clearance over the shirt. Large equipment such as
a pack needs a separate contact check.

### Custom scenes

A rigid head needs only a Godot `Node3D`. You choose the mesh, materials,
topology, face rig and animation. BTHumanoids controls the root transform.
Animate its children for expressions or moving parts.

1. Model in metres for a 1.74 m body. Use +Y up and −Z forward.
2. Put the root origin midway between the eyes, or at the center of a
   single lens. To keep an existing pivot, add a direct `Marker3D` child
   named `HeadAnchor` there. Its −Z axis points out of the face. Keep its
   axes perpendicular, unscaled and unmirrored. BTHumanoids reads it once
   at attachment. Keep **Top Level** off for the root and marker.
3. Pass the unparented root to the body. The optional positive size
   multiplier scales the head about the eyes. The body already scales
   it by `body.rig.height / 1.74 * body.rig.profile.head_scale`.

```gdscript
var body := BTHumanoids.new().generate_body(person, BTHumanoids.Form.ROBOT)
var head := preload("res://my_head.tscn").instantiate() as Node3D
if not body.attach_head(head, 1.0):
    head.free()
```

On success the body takes the node and keeps it through walks, lifts,
seeks and form changes. An invalid node, marker or size, or an occupied
attachment, returns `false` and leaves ownership unchanged.

Call `body.get_head()` to inspect the attached node without taking it.
Call `body.detach_head()` to return it unparented with its original
transform restored. Reuse it or free it. Both methods return `null`
when the neck is bare.

### Generated heads

The robot in the first example already has a head. To animate it,
call `body.get_head().play()`. To select a specific layout, use
[resolved identities](#resolved-identities) with `BTFaces.HeadType.ROBOT`
and a layout as the third and fourth arguments to `resolve`.

BTFaces owns the jaw and mechanical joints. The body positions the
attachment as a whole. To drive a shared clock, leave the head paused
and call `head.sample_at(seconds)` when you seek the body.

For a skeleton, choose `BTFaces.HeadType.SKULL`. To change heads,
detach the current head before attaching the new one. The workshop
makes this choice for you when you switch between robot and skeleton.

### Optional neck fitting

A rigid head keeps the body's upper neck. To supply your own neck,
implement this method on the root.

```gdscript
func fit_neck(collar: Transform3D, radii: Vector2) -> bool:
    # Fit the lower edge of your neck here.
    return true
```

Every pose supplies an orthonormal frame in head-local coordinates.
Its origin is the center of the opening, +Y points up the neck and
−Z points toward the front. The radii are half-width and half-depth
in local metres. A point on the rim is
`collar * Vector3(radii.x * cos(t), 0, radii.y * sin(t))`.
Return `true` when your neck fills the opening or `false` to retain the
body's upper neck. An optional `clear_collar() -> void` runs on detach.

Human portraits from BTFaces implement this interface. With a complete
human actor, call `body.get_head().prewarm_levels()` during loading if
the camera will change distances.

For an older face, try `controls.cheek_descent = 0.8` before generating
the portrait. BTFaces handles the volume change and tapers it above
the collar. Use the same age for both generators.

With a BTFaces portrait you can also set `controls.crow_feet = 0.9`
before generation, then call `portrait.set_pose("smile")` after
attachment. At full detail the lines deepen as the cheeks lift.
Call `portrait.reset_pose()` to return the face to rest.

By default the body supplies the projected head height for automatic
detail. To keep a fixed portrait level while the body changes detail,
set `body.auto_head_detail = false` and call `portrait.set_detail(1)`
for Medium. Restore `body.auto_head_detail = true` to follow the camera.
Read `portrait.hair_cost()` for the scalp triangle and strand counts.

A portrait normally builds each detail level when it first appears.
Calling `prewarm_levels()` stores all four on that head. This can reduce
hitches on a camera move at the cost of extra loading time and memory.

### Custom body renderers

For a renderer that already owns its nodes in the solver's +Z forward
space, use `BTHumanoids.HeadAttachment.create(head, size)` directly. Check
for `null`, then call `attachment.apply(pose, unit)` after each pose,
where `unit` is the height divided by 1.74. It returns whether the head
supplied a fitted neck. Use `BTHumanoids.HeadAttachment.collar(pose)` for
the torso opening. Call `attachment.release()` to clear the fit and
restore the transform. The renderer handles parenting and disposal.

A head may expose a `skin_color` property of type `Color`. Call
`attachment.skin_color(fallback)` to choose a matching body material.
The renderer controls expressions and detail levels independently.

### Wind and garment motion

```gdscript
body.set_weather({"wind": Vector3.RIGHT * 9.0, "gusts": 0.6})
body.seek_time(1.25)
var sample := body.get_air_sample()
body.set_weather({"enabled": false})  # Compare with the original cloth inertia.
body.set_weather({})  # Restore motion in still air.
```

Set complete weather inputs in the route's initial frame, with forward
along −Z. Rotate world vectors into that frame once. The body accounts
for its displacement. Wind points downwind in m/s. Gravity defaults to
9.81 m/s² down. Each vector must be finite with magnitude at most 100.
`gusts` is a fraction from zero to one. Omit `time` to use route seconds
or cycle phase times duration. Supply seconds from a continuous host
clock for gusts across repeated cycles. Keep the same value on pause.
Set `reset` true for a teleported sample to suppress inertial history.
Omitted booleans default to enabled and no reset. A rejected dictionary
leaves settings intact. `get_weather()` returns a copy.

`get_air_sample()` gives diagnostic data in figure space (+Z forward).
Contact balls use XYZ for center and W for radius in metres. Each fabric
entry has a local frame, local contacts and control lines. Multiply a
point by the entry frame to put it in figure space. Optional portrait
methods `sample_hair_motion`, `scalp_frame` and `get_hair_motion` let
a custom head receive the same forces and expose moving hair to cloth.
The body clears its sample on detachment. No external solver is required.

The workshop can hold hair pigment and density at separate ages while
keeping a shared anatomical age. Reapply the chosen headwear to the
new fitting profile after changing age.

## Life history

Supply a history sample once when resolving the identity. BTFaces
applies the sample to the portrait and BTHumanoids uses it to set the
initial human condition. Task inputs can override individual effects.

```gdscript
var person := Seedpath.create(2857927792).child("person", "port/00")
var controls := BTFaces.Controls.new()
controls.age_years = 55.
controls.history = {"sun": .7, "hardship": .4, "nutrition": .9, "training": .35}
var people := BTHumanoids.new()
var body := people.from_identity(people.faces.resolve(person, controls))
add_child(body)
body.walk()
```

Use finite values from 0 to 1 for `sun`, `hardship`, `nutrition`, `health`
and `recovery`. Nutrition and health default to 1, the others to zero.
Signed `weight` and `training` range from −1 to 1 and default to zero.
The host keeps cumulative exposures and supplies the age. For bare rigs, call
`BTHumanoids.History.resolve(person, history, task)`. The optional
third argument takes explicit condition values, including zero. Check
`result.error` before using `result.condition`. Inspect `result.limits`
for a combined weight clamp and `body.condition_limits()` for task limits.

Pass the original skin color on every evaluation. With a BTFaces
portrait, use its final `skin_color` directly instead of applying the tint
again. Use the same identity, age and sample on both sides. Pass each
condition to the original body once and refit clothing and headwear
when measurements change. Keep the original inputs for future samples.
