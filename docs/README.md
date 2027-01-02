# BTHumanoids guides

## Use BTHumanoids

[Run the workshop](../README.md#run-the-workshop) or
[install the add-on](../addons/bthumanoids/README.md). The
[architecture guide](architecture.md) follows one person from seed to screen.
Start with [resolved identities](../addons/bthumanoids/README.md#resolved-identities)
and [prepare a cast](../addons/bthumanoids/README.md#human-bodies) to reuse
geometry across independent actors. The [generation contract](../spec/BEHAVIOR.md) defines the behavior, measurements
and limits of the current implementation.

| Task | Game code | Workshop | How it works |
| --- | --- | --- | --- |
| Compare life histories | [Optional samples](../addons/bthumanoids/README.md#life-history) | [Life history](workshop.md#life-history) | [Condition and recovery](../spec/BEHAVIOR.md#life-history) |
| Save and edit a complete character | [Identity and motion](../spec/BEHAVIOR.md#identity-and-motion) | [Character presets](workshop.md#character-presets) and [head settings and facial profile](workshop.md#head-settings) | [Preset storage](../spec/BEHAVIOR.md#workshop-presets) |
| Generate a child or teenager | [Childhood and adolescence](../addons/bthumanoids/README.md#childhood-and-adolescence) | [Age and height](workshop.md#proportions) | [Growth](../spec/BEHAVIOR.md#physical-profiles) |
| Age a character, recover or repair a limb | [Condition samples](../addons/bthumanoids/README.md#physical-condition) | [Timeline](workshop.md#physical-condition) | [Condition and limits](../spec/BEHAVIOR.md#physical-condition) |
| Direct timing and carriage | [Movement personalities](../addons/bthumanoids/README.md#movement-personalities) | [Personality](workshop.md#movement-personalities) | [Movement and contact rules](../spec/BEHAVIOR.md#movement-personalities) |
| Shape shoulders, torso and limbs | [Physical profiles](../addons/bthumanoids/README.md#physical-profiles) | [Full body](workshop.md#full-body) | [Surface and joints](../spec/BEHAVIOR.md#full-body-surface) |
| Change proportions and gait | [Profiles](../addons/bthumanoids/README.md#physical-profiles) | [Proportions](workshop.md#proportions) | [Pelvis and gait](../spec/BEHAVIOR.md#pelvic-proportions-and-gait) |
| Walk, turn on a planted leg, climb or carry | [Activities](../addons/bthumanoids/README.md#plan-an-activity) | [Routes](workshop.md#routes) | [Contacts and interruption](../spec/BEHAVIOR.md#activities) |
| Cross uneven ground or take a recovery step on deck | [Moving supports](../addons/bthumanoids/README.md#moving-supports) | [Gangway](workshop.md#gangway) | [Footprints and handoffs](../spec/BEHAVIOR.md#moving-supports) |
| Pose a hand or wrap fingers around a handle | [Hand controls](../addons/bthumanoids/README.md#pose-human-hands) | [Wrist and hand](workshop.md#wrist-and-hand) | [Case grip](../spec/BEHAVIOR.md#case-grip) and [runtime skinning](../spec/BEHAVIOR.md#runtime-skinning) |
| Prepare and pose a human during play | [Skin preparation](../addons/bthumanoids/README.md#prepare-a-skin-during-play) and [host poses](../addons/bthumanoids/README.md#display-a-host-pose) | [Body motion](workshop.md#body-motion) | [Runtime skinning](../spec/BEHAVIOR.md#runtime-skinning) |
| Fit an outfit in one pass or edit equipment | [Clothing](../addons/bthumanoids/README.md#clothing-and-equipment) | [Outfits](workshop.md#outfits) | [Patterns and fabric motion](../spec/BEHAVIOR.md#clothing-and-equipment) |
| Choose a machine or replace a limb | [Frames and sockets](../addons/bthumanoids/README.md#machine-frames-and-limb-sockets) | [Structure](workshop.md#structure) | [Mechanical and skeletal assemblies](../spec/BEHAVIOR.md#mechanical-and-skeletal-assemblies) |
| Apply wind | [Weather](../addons/bthumanoids/README.md#wind-and-garment-motion) | [Workshop](workshop.md#wind) | [Motion review](development.md#wind-review) |
| Try headwear and layers | [Headwear](../addons/bthumanoids/README.md#fitted-headwear) | [Fitting mode](workshop.md#headwear) | [Review](development.md#headwear-review) |
| Fit hats, inspect hair costs and set portrait detail | [Attachment points](../addons/bthumanoids/README.md#head-attachments) | [Grooming](workshop.md#head-settings) and [hair aging](workshop.md#hair-aging) | [Head and neck](../spec/BEHAVIOR.md#head-and-neck) |
| Attach a head | [Custom heads](../addons/bthumanoids/README.md#head-attachments) or [BTFaces](../addons/bthumanoids/README.md#generated-heads) | [Three robots](../examples/heads/heads.tscn) | [Head and neck](../spec/BEHAVIOR.md#head-and-neck) |

## Inspect and maintain the library

- [Workshop guide](workshop.md) covers the [full body](workshop.md#full-body),
  [elbow](workshop.md#elbow-lab), [shoulder](workshop.md#shoulder-lab),
  [reach](workshop.md#reach-lab), [hip and knee](workshop.md#hip-and-knee),
  [grip](workshop.md#wrist-and-hand) and [foot roll](workshop.md#ankle-and-foot).
- [Development](development.md) covers checks, packaging, releases,
  [source geometry](development.md#source-geometry) and [workshop dependencies](development.md#btfaces-and-the-workshop).
- [Review the 25-person cast](development.md#review-the-cast), [measure variation](development.md#individual-variation)
  and [profile loading and crowds](development.md#runtime-skinning).
- [Review movement personalities](development.md#movement-personalities) on one fixed body and the generated cast.
- [Edit facial volume and creases](workshop.md#head-settings) and [review a clothed lift](development.md#collar-review).
- [Compare aging, recovery and repairs](development.md#condition-review) across the cast.
- [Compare machine purposes](development.md#compare-machine-purposes) across the cast.
- [Measure moving garments](development.md#measure-moving-garments) in isolation.
- Run the [movement](development.md#movement-review), [clothing](development.md#clothing-review),
  [mechanical](development.md#mechanical-review) or [gangway](development.md#gangway-review) comparisons.

## Plans and history

- **Completed** · [Individual aging, hair and headwear](https://github.com/btfranklin/btfaces/blob/main/docs/aging-hair-headwear.md)
  records the nine joint stages with BTFaces. See [life history review](development.md#life-history-review).
- [Future work](future.md) tracks outstanding proposals.

- **Completed** · [Evolution design](BTHUMANOIDS_EVOLUTION.md) records the
  [environmental interaction](BTHUMANOIDS_EVOLUTION.md#1-environmental-interaction), [procedural garment](BTHUMANOIDS_EVOLUTION.md#2-procedural-garments),
  [mechanical construction](BTHUMANOIDS_EVOLUTION.md#3-mechanical-construction-grammar),
  [physical condition](BTHUMANOIDS_EVOLUTION.md#4-physical-condition-and-aging)
  and [movement personality](BTHUMANOIDS_EVOLUTION.md#5-movement-personalities) trials.
- **Completed** · [Original six-tranche design](BTHUMANOIDS_DESIGN.md) preserves the initial goals and acceptance criteria.
