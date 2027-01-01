# BTHumanoids

![BTHumanoids — A person in a blue coat, a skeleton and a copper robot walk in step](.github/social%20preview/bthumanoids_social_preview.jpg)

BTHumanoids generates humanoids and animates them in Godot 4.8 or later.
Give a skeleton and a robot the same [Seedpath](https://github.com/btfranklin/seedpath)
identity to compare the same stride on articulated bones, hydraulic
cylinders, rotary drives and four-bar linkages.
Use [Structure](docs/workshop.md#structure) to swap an arm or leg,
fit a brace or inspect how losing a contact changes the available actions.
Use the joint guide to inspect the motion underneath. Adjust
[proportions](docs/workshop.md#proportions), posture and gait for each
person, or let the seed choose them. Try [Personality](docs/workshop.md#movement-personalities)
to compare two ways of moving on the same body. Switch to silhouettes
and watch the first step, arm swing and turn.

Use [Life history](docs/workshop.md#life-history) to see how one person at
a fixed age moves and looks after different experiences.

The library also generates [human bodies](addons/bthumanoids/README.md#human-bodies)
with three levels of detail. Prepare a person during loading, then use
the same [activity plan](addons/bthumanoids/README.md#plan-an-activity) for all forms.
Direct a walk, a run or a turn. Pick up and carry a case, sit, climb stairs
and use ladders. Inspect each contact in the [workshop](docs/workshop.md#routes). [BTFaces](https://github.com/btfranklin/btfaces) resolves the identity
first. BTHumanoids builds the matching body and mounts the portrait,
skull or robot head. The [Full body](docs/workshop.md#full-body)
study lets you compare the underlying joint corrections.

Try the [gangway](docs/workshop.md#gangway) to carry a case from a slope onto
a moving deck, set it down and take the rail. Use [moving supports](addons/bthumanoids/README.md#moving-supports)
to supply your own surfaces and motion.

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
inspect planted feet, jaw movement or steering optics. **Copy example** gives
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

Change **Person ID** in **Body motion** to generate a different skull,
robot head, human portrait and gait. Changing the build keeps the
same heads. Use **Head** to edit a portrait, robot layout or skull jaw.
Open [Presets](docs/workshop.md#character-presets) to save the character,
its pose and the camera view under a name.

![Four generated people in the workshop comparison](docs/images/people.jpg)

Choose **Full body** for a slow stride and a walk at the selected
person's pace. Press **3** or **4** for the two views of the case lift.
Scroll over a joint to zoom both panes together.

![Full body at the start of the lift](docs/images/lift-body.jpg)

In **Body motion**, choose [Outfits](docs/workshop.md#outfits) and try
**Coat**. Switch between walking and lifting to see the sleeves bend and
the tails swing behind the legs. Change layers during playback and copy
the [outfit](addons/bthumanoids/README.md#clothing-and-equipment) into a game.

![The outfitted wearer lifting a case](docs/images/outfit.jpg)

## Use the library

Extract the verified Godot ZIP into your project, or run
`python3 tools/setup.py` in this checkout and copy `addons/seedpath`,
`addons/btfaces` and [`addons/bthumanoids`](addons/bthumanoids/README.md)
together. Keep a single copy of each add-on. The game needs no workshop,
Python, autoload or editor plugin.

`generate` builds a complete human by default. Choose another form as
shown below, or [reuse a resolved BTFaces identity](addons/bthumanoids/README.md#resolved-identities)
to carry edits from a portrait into a full actor.

```gdscript
var person := Seedpath.create(2857927792).child("person", "port/00")
var body := BTHumanoids.new().generate(person, BTHumanoids.Form.SKELETON)
add_child(body)
body.walk()
```

To try a [custom head](addons/bthumanoids/README.md#head-attachments),
open [the head example](examples/heads/heads.tscn) and press F6. Three
robots walk in step. Press Space to move the [single-lens head](examples/heads/surveyor.tscn)
between the first two robots. The third wears a larger copy. The example uses
`generate_body` to leave room for custom attachments.

Read [how BTHumanoids works](docs/architecture.md) or browse the
[guides](docs/README.md) for controls, tests, packaging and [future work](docs/future.md).

BTHumanoids is available under the [MIT license](LICENSE).

Keep the Seedpath license and the [BTFaces add-on and its notices](docs/development.md#btfaces-and-the-workshop).
