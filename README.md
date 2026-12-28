# BTBodies

![BTBodies skeleton and hydraulic robot](.github/social%20preview/btbodies_social_preview.jpg)

BTBodies generates humanoids and animates them in Godot 4.8 or later.
Give a skeleton and a robot the same [Seedpath](https://github.com/btfranklin/seedpath)
identity to see the same gait expressed by bones and hydraulic linkages.
Use the joint guide to inspect the motion underneath.

The project is experimental. You can use the three rigid forms in a game
today. In the workshop, [Full body](docs/workshop.md#full-body) pairs
each human figure with a [BTFaces](https://github.com/btfranklin/btfaces)
portrait from the same identity. The individual labs let you examine
each joint up close.

## Run the workshop

From the project directory, run the following commands, or open
`project.godot` and press F5 after installing Seedpath and BTFaces with the setup script.

```sh
python3 tools/setup.py
godot --headless --import
godot
```

![Workshop comparing two bodies at the same point in a stride](docs/images/workshop.jpg)

Choose a build or let the seed pick one. Pause and drag the timeline to
inspect planted feet or watch the pistons retract. **Copy example** gives
you GDScript for the current selection. **Elbow lab** compares ordinary
skinning with five corrective poses. **Shoulder lab** shows a lateral
raise from the front and back. Press **2** there to see how the collarbone
and shoulder blade move the socket. **Reach lab** shows a forward reach,
a sweep across the chest and upper arm rotation. **Hip & knee** uses
your selected body to show how the leg deforms in a squat and stride.
Press **4** there to compare two pelvic proportions in motion.
Open **Wrist & hand** and press **2** to watch the fingers wrap around
a case handle. Press **3** to inspect contact along the bar.
Open **Ankle & foot** for the roll from heel to toe. Press **3** to
see contact from below or **4** to watch both feet during a stride.

Change **Person ID** in **Body motion** to generate a different face and
gait. The same ID keeps its face when you change the build.

![Four generated people in the workshop comparison](docs/images/people.jpg)

Choose **Full body** for a slow stride and a walk at the selected
person's pace. Press **3** or **4** for the two views of the case lift.
Scroll over a joint to zoom both panes together.

![Full body at the start of the lift](docs/images/lift-body.jpg)

## Use the library

Install Seedpath for Godot 0.1.0 or later and copy
[`addons/btbodies`](addons/btbodies/README.md) into your project's
`addons` folder. The library works without the workshop, Python or BTFaces.
No autoload or editor plugin is required.

```gdscript
var person := Seedpath.create(2857927792).child("person", "port/00")
var body := BTBodies.new().generate(person, BTBodies.Form.SKELETON)
add_child(body)
body.walk()
```

To try a [custom head](addons/btbodies/README.md#head-attachments),
open [the head example](examples/heads/heads.tscn) and press F6. Three
robots walk in step with a built-in head, a single-lens head and an
exposed neck. The [single-lens scene](examples/heads/surveyor.tscn)
uses one marker and needs no script.

See the [guides](docs/README.md) for controls, tests, source geometry
and packaging. BTBodies is available under the [MIT license](LICENSE).

The workshop uses the [BTFaces add-on and its notices](docs/development.md#btfaces-and-the-workshop).
