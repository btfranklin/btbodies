# How BTHumanoids works

A character has one pose at any instant. Its body, replacement limbs,
clothes and head all use landmarks from that pose. To diagnose a sliding
foot, compare **Joint guide** and the rendered body at the same time in
[Body motion](workshop.md#body-motion). If the guide slides too, check
the planned footprint and the transform applied by the game. If only the
shoe slides, check the shoe binding and support height.

## From a person to a rig

Seedpath provides a stable person seed. BTFaces resolves one snapshot
of the seed, head type, age, appearance and life history. It works on
its own. The [generator](../addons/bthumanoids/bthumanoids.gd) consumes
that snapshot through `from_identity`. Its `generate` shortcut performs
the same steps from a seed. Each actor gets its own rig and head.
A generated build selects one of six sets of proportions. The
[profile](../addons/bthumanoids/profile.gd) resolves individual dimensions
and gait values. [Motion](../addons/bthumanoids/motion.gd) derives lengths,
stride, period and reach from the result. Inspect requested values that
hit limits alongside the [effective measurements](../addons/bthumanoids/README.md#physical-profiles).

| Input | What it controls |
| --- | --- |
| Person | The root shared by the head, body and clothing. Keep the same world, path and exact ID. |
| Build and pelvis | The proportional starting point and hip spacing. Gait responds to the resulting dimensions. |
| Profile overrides | Individual measurements, age, posture and gait. Changing one can affect dependent measurements. |
| [Movement preferences](../spec/BEHAVIOR.md#movement-personalities) | Timing, carriage, arm phase, preferred hand and gestures. Copy them independently of the skeleton. |
| Form and limb sockets | Which surfaces follow the rig and which tasks the available contacts support. |
| Activity and time | The current pose, route displacement, contacts and case frame. |

A person ID alone cannot reproduce an edited character. Keep the build,
pelvis, overrides, movement, machine constraints, limb choices, outfit and head edits
with the identity. The [workshop](workshop.md#character-presets) can save
these inputs or copy a runnable example. [Character](../examples/workshop/character.gd)
captures and validates the inputs. [Presets](../examples/workshop/presets.gd)
manages names and writes a temporary JSON file before replacing the library.
[Head settings](../examples/workshop/heads.gd) translate the saved choices
into BTFaces controls when the workshop rebuilds the body.

[Movement](../addons/bthumanoids/movement.gd) resolves preferences once.
The rig records the physical measurements before applying the tempo
change. The step planner then has the effective period when it places
feet. The pose solver can shift weight, move the shoulders or reassign a
gesture without rewriting those contacts. A change of condition refits
the same preferences to the new physical limits.

## From time to contacts

Use [walk and lift cycles](../addons/bthumanoids/README.md#controls) for
repeating motion. A walk spans two steps and a lift takes four seconds.
Use [an activity](../addons/bthumanoids/README.md#plan-an-activity) for a
sequence with starts, stops, travel and transfers. Build it for the actor's
rig. An interruption changes that plan, so independently directed actors
need separate plans.

1. [Steps](../addons/bthumanoids/steps.gd) schedules footprints in route space.
   [Activity](../addons/bthumanoids/activity.gd) keeps the clips, event times and route frames.
   Adjacent clips share a [transition](../addons/bthumanoids/transition.gd)
   that schedules gaze, reach and weight transfer around their boundary.
   A turn and the walk that follows also share a foot placement and the
   start of the walking curve. The solver reads the plan clock so a seek
   and continuous playback agree.
2. [Action poses](../addons/bthumanoids/action_pose.gd) combine balance, breathing
   and gaze with the leg, wrist and grip constraints. The solver faces +Z.
   The public node faces Godot's −Z. Both use metres and +Y up.
3. [Body](../addons/bthumanoids/body.gd) exposes the pose and the displacement
   from the start. Multiply the saved start transform by that displacement
   once. Use the same start frame with the prop transform for a sibling case.
4. Advancing emits crossed events. Seeking samples silently. After a seek,
   read the current held state to place the prop. See [activity limits](../spec/BEHAVIOR.md#activities)
   for supported seats, uniform stairs, aligned ladders and interruptions.

### Moving supports

The game supplies the environment and moves scene nodes. Build the
route first, then [ground it](../addons/bthumanoids/README.md#moving-supports).
[Supports](../addons/bthumanoids/supports.gd) records the host's surface
transforms and brace requests for the whole plan. It fits each footprint
to a named patch, checks transfers and clearance, then stores the footprint
in that patch's coordinates. Sampling at a different display rate or
seeking backward uses the same recording.

The [pose solver](../addons/bthumanoids/action_pose.gd) resolves both feet before
adjusting the trunk, load and free hands. Footwear, skin and rigid limbs
use the same pivot and surface normal. To trace a slip, first inspect
the pivot in the support frame, then the visible sole. Keep the actor's
world start fixed when parenting to a moving object. Applying a second tilt
or travel correction moves the body away from the solved contacts.

The [gangway example](../examples/gangway/course.gd) owns deck motion,
shelter timing and the case before pickup and after release. The library
has no scene queries, traffic reservations or game-specific tilt thresholds.

## From the pose to the surface

- **Human.** The [connected surface](../spec/BEHAVIOR.md#full-body-surface)
  includes webbed fingers and toes and an open collar. The CPU studies
  let you inspect corrective shapes. During loading the runtime can
  [prepare and reuse](../spec/BEHAVIOR.md#runtime-skinning) that geometry.
  The cycle shader interpolates local samples. Planned actions use the
  neutral sample and weighted joint transforms. A fix to a study needs
  verification on the corresponding runtime path.
- **Skeleton.** Rigid bones and [articulated hands and feet](../addons/bthumanoids/extremities.gd)
  follow the same wrist, finger, ankle and toe landmarks. The skull is a
  separate attachment.
- **Robot.** The [resolver](../addons/bthumanoids/structure.gd) filters three
  families by the requested parts and operating requirements. A
  [machine plan](../addons/bthumanoids/machine_plan.gd) owns the estimated
  limits, timing and reach adjustment for a purpose-built robot. It
  works on the sampled pose and leaves the shared rig and activity intact.
  Hydraulic rods slide, rotary outputs turn against their stators and
  four-bar linkages follow the hinge. The [renderer](../addons/bthumanoids/machine.gd)
  shares rigid meshes at each detail level. The [drive solver](../addons/bthumanoids/mechanism.gd)
  computes pin positions and cable loops from the posed segments.
- **Mixed limbs.** A socket can retain its native form or use a human,
  skeletal or mechanical limb. Missing, locked and damaged parts have
  different consequences. Check [action support and prop release](../addons/bthumanoids/README.md#machine-frames-and-limb-sockets)
  when changing a limb during playback.

## Clothes, heads and distance

The [wardrobe](../spec/BEHAVIOR.md#clothing-and-equipment) adapts the human
to the garment system. It gathers measurements once and supplies local poses,
a short history sampler and nearby equipment and rail frames during playback.
The workshop uses the same dress, equip and tailor calls as a game.

- [Patterns](../addons/bthumanoids/wear/patterns.gd) drafts flat pieces in metres
  from an identity, measurements and controls. It can check the fit without
  instantiating a body, a scene or a material.
- [Fitted](../addons/bthumanoids/wear/fitted.gd) maps pattern distances to the
  existing skin's section coordinates. A different skin layout would need a
  corresponding mapping. Boots, hats and equipment use separate mounts.
- [Cloth](../addons/bthumanoids/wear/cloth.gd) supplies the shared grid,
  local motion and contact projections. Coat tails and scarf ends place
  their own pins and set their own constraints. All history samples expire
  at the end of a pose update.

The runtime uses the [generated head](../addons/bthumanoids/README.md#generated-heads)
from the identity. BTHumanoids matches skin color, positions the eyes and
supplies a collar to the portrait. The game controls the head's animation
clock. The actor keeps the resolved age and form for the lifetime of
the attachment. Detaching transfers ownership to the caller and clears
`body.identity`. Use `generate_body` for rig studies or a
[custom head](../addons/bthumanoids/README.md#custom-scenes).

Each visible workshop pane uses the same `from_identity` path as the
copied game example. Changing the age or form creates a new actor. The
guide uses a bare rig. BTFaces resolves the default age, pigment response
and robot finish. The body applies these colors to its own materials.
Replacement parts draw paint from their serial seed. Frame and optics
choices remain independent.

Body detail follows projected standing height. A human portrait uses
its own projected head height. A nearby face can therefore keep features
that distant bodies omit. Robot and skull heads each have one level.
See [head fitting](../spec/BEHAVIOR.md#head-and-neck) and
[performance measurements](development.md#runtime-skinning).

## Condition and refitting

The [task timeline](../addons/bthumanoids/condition.gd) uses a separate
track per field and socket. Reading a track starts at the latest applicable
edit. The body retains its original rig, explicit inputs and baseline
socket selections. A short-term sample changes only instance state,
[pose corrections](../addons/bthumanoids/condition_pose.gd) and drive
limits. The motion solver continues to own the contact targets.

A [prepared fitting](../addons/bthumanoids/README.md#prepare-a-shape-change)
holds the next rig, machine plan, skin and fitted panels off the scene tree. It checks
the owning body and current fit again at handoff. Discarding a fitting
releases its unused nodes. The caller owns the next route and any new
portrait. The [workshop editor](../examples/workshop/condition_editor.gd)
rebuilds the preview at shape changes and stores the sequence alongside
the original inputs so reverse scrubbing can restore them.

## Fitted headwear

The [wardrobe](../addons/bthumanoids/wear/wardrobe.gd) manages visibility.
The [catalog](../addons/bthumanoids/wear/headwear.gd) asks a compatible
head for a block and passes the ordered constraints back for inspection.
[Millinery](../addons/bthumanoids/wear/millinery.gd) works in item space.
It builds nine courses of fabric with shaped edges, piping, overlap
and loose ends. Goggles use the eye spacing and ear supports. The dust
cover reserves depth from the nose, beard and jaw excursion. All pieces
mount under the same rigid frame, including items drafted at other
markers. A pose update moves this frame without another fitting pass.

## Life history

The [adapter](../addons/bthumanoids/history.gd) accepts one sample from
the host and returns a condition dictionary, reasons for clamping and
an error string. The [workshop bridge](../examples/workshop/life.gd)
samples the optional BTFaces calendar for both panes. It applies a
condition key for age, weight or training to both representations.
Task fatigue and recovery use seconds. Facial recovery follows years.
Shape changes regenerate the fit, while a change in effort can use the
existing pose solver. Both views take color from their own attached
portrait. Keep [preset settings](workshop.md#life-history) separate from
derived state so a scrub in either direction has the same result.
