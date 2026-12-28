# BTBodies for Godot

Generate skeletons, articulated robots and joint guides in Godot 4.8 or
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

- `generate(person, form, build, pelvis)` returns a new node owned by the caller.
  The default form is `Form.SKELETON`. Other choices are `Form.ROBOT`
  and `Form.GUIDES`. A null person or unknown selection returns null.
- Read `body.rig.identity` to pass the original person seed to another
  generator such as [BTFaces](https://github.com/btfranklin/btfaces).
  The full human figure and portrait comparison run in the workshop.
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

The runtime uses GDScript and the included mesh resource. Keep the
MIT license with copies. Seedpath has its own MIT notice.
