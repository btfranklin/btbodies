# BTBodies for Godot

Generate people, skeletons, articulated robots and joint guides in Godot 4.8 or
later. Install [Seedpath for Godot](https://github.com/btfranklin/seedpath/releases)
0.1.0 or later in `addons/seedpath` and place this folder at
`addons/btbodies`. Open the project in the editor to register both classes.

Attach this script to a Node3D in a lit scene. Place a camera at
`(0, 1, -3)` looking at `(0, 1, 0)`.

```gdscript
extends Node3D

func _ready():
    var person := Seedpath.create(2857927792).child("person", "port/00")
    var body := BTBodies.new().generate(person, BTBodies.Form.ROBOT)
    add_child(body)
    body.walk()
```

## Controls

- `generate(person, form, build, pelvis, overrides)` returns a new node owned by the caller.
  The default form is `Form.SKELETON`. Other choices are `Form.HUMAN`, `Form.ROBOT`
  and `Form.GUIDES`. A null person or unknown selection returns null.
- Read `body.rig.identity` to pass the original person seed to another
  generator such as [BTFaces](https://github.com/btfranklin/btfaces).
  Every form can carry a custom head.
- Use `BTBodies.Build.GENERATED` for a seeded build, the default. Override
  it with `BALANCED`, `LONG_LEGS`, `LONG_TORSO`, `BROAD`, `COMPACT` or `TALL`.
- The optional fourth argument defaults to `BTBodies.Pelvis.GENERATED`.
  Use `BTBodies.Pelvis.MALE` or `BTBodies.Pelvis.FEMALE` to bias hip joint
  spacing toward narrower or wider proportions. The ranges overlap.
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
  cycle or `body.set_form(BTBodies.Form.SKELETON)` to change the assembly.
- The body faces local −Z, with +Y up and distances in metres. Walk in
  place or move the parent forward at `body.rig.stride / body.rig.period`
  metres per second. The body has no collision or pathfinding component.

The runtime uses GDScript, Godot shaders and the included mesh resources. Keep the
MIT license with copies. Seedpath has its own MIT notice.

## Physical profiles

Pass an optional dictionary to change individual traits. Unknown names,
non-numeric values and non-finite numbers reject the request. Adult age
accepts 18 to 85 years. For other controls use −1 to +1. Zero selects
the reference value. Omit a key to keep that person's seeded choice.

```gdscript
var generator := BTBodies.new()
var person := Seedpath.create(2857927792).child("person", "port/11")
var traits := {"age_years": 44, "shoulder_breadth": -0.45, "thigh": 0.3}
var build := BTBodies.Build.BALANCED
var pelvis := BTBodies.Pelvis.FEMALE
generator.prepare_human(person, build, pelvis, traits)
var body := generator.generate(person, BTBodies.Form.HUMAN, build, pelvis, traits)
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

The pelvis selector shifts the center of the `pelvis` control. Torso
shape, muscle, age and gait have their own settings. When attaching a
BTFaces portrait, both libraries use the same seeded age. For an explicit
age, set `controls.age_years = body.rig.profile.values.age_years` on a
`BTFaces.Controls` instance before generating the portrait. A custom
head remains under the caller's control.

## Human bodies

Use the same generator for preparation and creation. This example
assumes a lit scene with a camera, as above.

```gdscript
var bodies := BTBodies.new()
var person := Seedpath.create(2857927792).child("person", "port/11")

func _ready():
    bodies.prepare_human(person, BTBodies.Build.BALANCED)
    var body := bodies.generate(person, BTBodies.Form.HUMAN, BTBodies.Build.BALANCED)
    body.skin_color = Color("a76e54")
    add_child(body)
    body.walk()
```

- Call `prepare_human(person, build, pelvis, overrides)` during loading. It runs
  synchronously and returns false for invalid inputs. The first use of a
  new body can take several seconds. Generating a human or switching to
  the form on a cache miss does this work immediately.
- Each generator keeps the four most recently used sets of geometry.
  One set includes about 10.4 MiB of pose data and three meshes. Use
  matching person, build, pelvis and resolved traits. For a larger cast, create
  each body as you prepare it and keep the nodes. Eviction leaves live
  characters intact. Release the generator to drop the cache.
- Set `body.skin_color` independently. For a BTFaces portrait, assign
  `body.skin_color = portrait.skin_color` to match its neck.
- Read `body.active_detail` to see the current human mesh. With
  `BTBodies.Detail.AUTO`, the initial selection is close at 320 projected
  pixels and above, medium at 100–319 pixels and far below 100 pixels.
  The switch points move by 10% with direction to avoid flicker. With
  no active camera, automatic selection uses close detail.
- Use `body.set_detail(BTBodies.Detail.MEDIUM)` to lock a level. The
  other choices are `CLOSE`, `FAR` and `AUTO`. A portrait with its own
  projection and detail controls follows its own size on screen.
- The GPU moves the visible surface. Use pose landmarks for interactions.
  The stored mesh positions describe the first walk sample. The supplied
  shirt and shorts are part of the surface material.

## Head attachments

All forms start with a bare neck. BTBodies places the head and
moves it with the rig. You can [generate one with BTFaces](#generated-heads)
or attach a scene of your own.

### Custom scenes

A rigid head needs only a Godot `Node3D`. You choose the mesh, materials,
topology, face rig and animation. BTBodies controls the root transform.
Animate its children for expressions or moving parts.

1. Model in metres for a 1.74 m body. Use +Y up and −Z forward.
2. Put the root origin midway between the eyes, or at the center of a
   single lens. To keep an existing pivot, add a direct `Marker3D` child
   named `HeadAnchor` there. Its −Z axis points out of the face. Keep its
   axes perpendicular, unscaled and unmirrored. BTBodies reads it once
   at attachment. Keep **Top Level** off for the root and marker.
3. Pass the unparented root to the body. The optional positive size
   multiplier scales the head about the eyes. The body already scales
   it by `body.rig.height / 1.74`.

```gdscript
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

Install [BTFaces](https://github.com/btfranklin/btfaces) to generate a
head from the body's identity. For the robot in the first example,
add these lines inside `_ready()` after generating the body.

```gdscript
var head := BTFaces.new().generate_head(body.rig.identity, BTFaces.HeadType.ROBOT)
body.attach_head(head)
head.play()
```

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

Human portraits from BTFaces implement this interface. The full-body
workshop uses this identity and head size.

```gdscript
var portrait := BTFaces.new().generate_portrait(body.rig.identity)
# Optional during loading, when the camera will change distances.
portrait.prewarm_levels()
body.skin_color = portrait.skin_color
if not body.attach_head(portrait, 0.91):
    portrait.free()
```

A portrait normally builds each detail level when it first appears.
Calling `prewarm_levels()` stores all four on that head. This can reduce
hitches on a camera move at the cost of extra loading time and memory.

### Custom body renderers

For a renderer that already owns its nodes in the solver's +Z forward
space, use `BTBodies.HeadAttachment.create(head, size)` directly. Check
for `null`, then call `attachment.apply(pose, unit)` after each pose,
where `unit` is the height divided by 1.74. It returns whether the head
supplied a fitted neck. Use `BTBodies.HeadAttachment.collar(pose)` for
the torso opening. Call `attachment.release()` to clear the fit and
restore the transform. The renderer handles parenting and disposal.

A head may expose a `skin_color` property of type `Color`. Call
`attachment.skin_color(fallback)` to choose a matching body material.
The renderer controls expressions and detail levels independently.
