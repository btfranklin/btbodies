# BTBodies guides

## Use BTBodies

[Run the workshop](../README.md#run-the-workshop) or
[install the add-on](../addons/btbodies/README.md). The
[architecture guide](architecture.md) follows one person from seed to screen.
The [generation contract](../spec/BEHAVIOR.md) defines the behavior, measurements
and limits of the current implementation.

| Task | Game code | Workshop | How it works |
| --- | --- | --- | --- |
| Change proportions and gait | [Profiles](../addons/btbodies/README.md#physical-profiles) | [Proportions](workshop.md#proportions) | [Pelvis and gait](../spec/BEHAVIOR.md#pelvic-proportions-and-gait) |
| Walk, turn, climb or carry | [Activities](../addons/btbodies/README.md#plan-an-activity) | [Routes](workshop.md#routes) | [Contacts and interruption](../spec/BEHAVIOR.md#activities) |
| Prepare a human for rendering | [Human bodies](../addons/btbodies/README.md#human-bodies) | [Body motion](workshop.md#body-motion) | [Runtime skinning](../spec/BEHAVIOR.md#runtime-skinning) |
| Fit layers and equipment | [Clothing](../addons/btbodies/README.md#clothing-and-equipment) | [Outfits](workshop.md#outfits) | [Panels and coat motion](../spec/BEHAVIOR.md#clothing-and-equipment) |
| Choose a machine or replace a limb | [Frames and sockets](../addons/btbodies/README.md#machine-frames-and-limb-sockets) | [Structure](workshop.md#structure) | [Mechanical and skeletal assemblies](../spec/BEHAVIOR.md#mechanical-and-skeletal-assemblies) |
| Attach a head | [Custom heads](../addons/btbodies/README.md#head-attachments) or [BTFaces](../addons/btbodies/README.md#generated-heads) | [Three robots](../examples/heads/heads.tscn) | [Head and neck](../spec/BEHAVIOR.md#head-and-neck) |

## Inspect and maintain the library

- [Workshop guide](workshop.md) covers the [full body](workshop.md#full-body),
  [elbow](workshop.md#elbow-lab), [shoulder](workshop.md#shoulder-lab),
  [reach](workshop.md#reach-lab), [hip and knee](workshop.md#hip-and-knee),
  [grip](workshop.md#wrist-and-hand) and [foot roll](workshop.md#ankle-and-foot).
- [Development](development.md) covers checks, packaging, releases,
  [source geometry](development.md#source-geometry) and [workshop dependencies](development.md#btfaces-and-the-workshop).
- [Review the 25-person cast](development.md#review-the-cast), [measure variation](development.md#individual-variation)
  and [profile loading and crowds](development.md#runtime-skinning).
- Run the [movement](development.md#movement-review), [clothing](development.md#clothing-review)
  or [mechanical](development.md#mechanical-review) comparisons.

## Plans and history

- **First priority** · [Environmental interaction](BTBODIES_EVOLUTION.md#1-environmental-interaction)
  starts with a loaded crossing from a gangway onto a moving deck.
- **Proposed** · [Future work](future.md) summarizes the [five-tranche design](BTBODIES_EVOLUTION.md).
- **Completed** · [Original six-tranche design](BTBODIES_DESIGN.md) preserves the initial goals and acceptance criteria.
