# Identity and motion

See [how BTHumanoids works](../docs/architecture.md) for the path from a
person to a pose, rendered body and attached head.

[BTFaces](https://github.com/btfranklin/btfaces) resolves a Seedpath person
into a snapshot of the head type, age, history and appearance. BTHumanoids
extends that snapshot with proportions, limb construction and movement.
`from_identity` uses the snapshot directly. It rejects age overrides.
`generate` resolves the snapshot first and defaults to a human. The
snapshot can be shared, while each actor has independent nodes.
The workshop defaults to world `2857927792` and starts at `port/00`. Its Balanced
selection fixes the build. Choose **From seed** for the library default.
A person's identity, build, pelvis selection and overrides reproduce the body.

The runtime samples the person's `body` child. Separate keys select the
build, femur fraction, pelvis width, arm length, stride, tempo and arm swing.
Each key uses its own stream. Drawing facial traits, sampling a different
person or changing the body form leaves the motion unchanged.
There are six proportional presets. The height and shoulder span fields
are rig dimensions, so a robot antenna can extend beyond the nominal height.

## Workshop presets

[Character presets](../docs/workshop.md#character-presets) store the
world seed, person ID, form (including Compare), build, pelvis and explicit
body, gait, movement and [head edits](../docs/workshop.md#head-settings). Age is
shared. The head's four regional aging curves follow this age.
Presets keep the human facial profile alongside the head edits.
Presets store explicit onset, duration, strength and facial volume edits.
Seven signed fullness fields and cheek descent use the corresponding
eye, midface or lower face progress from BTFaces. The other
values come from the same identity on load. The preset keeps a zero override distinct from a seeded choice.
The same identity drives skin tone, head generation and machine finish.

The workshop can pin the body, outfit and movement to independent identities.
The preset records these locks, the comparison style, shared phase and
silhouette display. A preset includes the machine request, variant and lock, socket replacements
and damage, outfit recipe, layer changes in application order, tailoring and
cloth motion. The preview stores body and portrait detail settings, action,
route targets, cycle count, phase, speed, pause, orbit and zoom. Study labs,
drafts, temporary garment inspection and comparison panes are separate
from the character. Generated meshes and scene nodes stay out of the file.

The workshop validates saved inputs before replacing the current character.
An unreadable library blocks writes. An update or deletion requires
confirmation. Loading or editing one entry leaves the other entries intact.
The add-on has no dependency on the workshop or its local storage.

## Physical condition

The optional workshop preset entry stores initial inputs, changes,
task seconds and the interrupted action when applicable. An absent entry
selects the unmodified character. A preset restores the playhead paused.

[Condition](../addons/bthumanoids/condition.gd) compiles independent tracks
for the [supported fields](../addons/bthumanoids/README.md#physical-condition).
A later edit starts at the sampled value of the preceding segment, even
inside a ramp. The body checks socket availability against its original
limbs. Unsupported properties, invalid times, nonfinite numbers, impossible
joints and out-of-range normalized inputs fail before applying a pose.

Training and weight modify the original seeded measurements and posture.
Reconstruction uses the original build, pelvis and gait overrides, including
the requested stride before its reach limit. Age enters the profile once.
The existing adult limb lengths and foot dimensions survive a refit.
Each instance owns its materials, wardrobe, state and motion clock.
A refit prepares the drive plan for the new rig alongside the skin and
wardrobe. A change of machine design invalidates a pending shape change.
A successful handoff updates the reach, stroke and payload together.

Effective fatigue is the input multiplied by `1.3 - 0.6 * endurance`,
less recovery, clamped to 0–1. The greater of injury and 85% of lost
coordination sets the affected side's strain. The greatest strain or 70%
of wear sets the additional speed and load reduction. The human load
estimate starts at `24 + 9 * muscle - 3 * age_response` kilograms.
Multiply by `1 - 0.78 * youth` to reduce the limit for smaller bodies.
A powered machine starts from its available drive limits. These values
are gameplay estimates. They do not predict medical or engineering limits.

[Temporary pose changes](../addons/bthumanoids/condition_pose.gd) shift
weight within the remaining reach, protect a free arm and alter breathing.
The lift keeps the case and wrist targets. Grounded routes, turns,
stairs, ladders and seats retain the solver's contact solution. The
action clock follows the available rate. A disabled limb or excess load
uses the same release policy as a socket change. A mechanical replacement
derives its coating from the person's `robot/replacement` child, socket
and ID. Repair preserves the ID unless a new one is supplied.

## Physical profiles

[Profile](../addons/bthumanoids/profile.gd) resolves one set of
[controls](../addons/bthumanoids/README.md#physical-profiles) per rig.
Profile traits draw from individual children of `body/profile`. The pelvis,
stride, cadence and arm swing use separate streams directly under `body`. Age
uses `BTFaces.seeded_age` on `face/age/years` unless specified.
Overriding one draw leaves the other draws
intact. Related *measurements* can change. For example, longer feet move
the ankle and limit the allowable stride on short legs.

Explicit ages clamp to 6–85 years. The profile uses two continuous
curves. `youth` falls from one at 6 to zero at 18. `maturity` rises from
zero at 13 to one at 18. Both use smoothstep. The first changes relative
leg length, foot length, stance, shoulder height, head fit and cadence.
The second introduces adult shoulder breadth, hip shape, chest volume
and pelvic differences. With the same build, identity and edits, both
pelvis choices give identical poses through 13.

For adult build height H in metres the starting height is
`1.16 + 0.42 * (H - 1.74)`. The fraction of growth remaining is
`max(0, (18 - years) / 12) ^ 1.25`. Height reaches H at 18 and stays
there. These are artistic proportions. Age changes refit clothing, bones
and contact targets from the original seed. The caller regenerates any
attached portrait with the resolved age.

Muscle and soft tissue influence the arms, neck, ribs, waist and legs
in different amounts. The independent controls refine local girths.
The adult frame sets the center of the shoulder span to 19.8% of height
for generated bodies, 20.8% for the male preset and 18.8% for the female
preset. Add 54% of the difference between the individually adjusted build
ratio and 21.7%. These are joint centers. The deltoid and sleeve add their
own width. All forms share the resulting rig. The human surface also
uses the frame to distribute volume around the chest, waist, hips and arms.
Shoulder breadth shifts both sockets. Slope rotates each collarbone
about its sternum attachment. The jersey curves from the waist around the lower ribs. Chest fullness
displaces the surface sideways and forward. It has a longer slope above
the fullest point and a shorter return underneath. Fabric spans the center.
The upper arm angles out when a narrow frame needs room for a wider arm.
The waist widens gradually over the hips.
The calf keeps a bony core as the muscle narrows toward the Achilles.
Age biases the abdomen, shoulders, head carriage, step length and timing.
These artistic ranges allow overlap and make no assumption about ability
or gender. The standing pose shifts weight and staggers the feet.

## Pelvic proportions and gait

Hip span measures the distance between the socket centers. The default
is 10.5% of height with a seeded variation of up to 0.8 percentage points
in either direction. The male and female presets center that same
variation on 10% and 11% respectively. These are illustrative design
values with overlapping ranges. They do not determine gender or predict
an individual's gait.

The distance between heel tracks starts at 6.7% of height and takes up
a quarter of the change in hip span from the default center. The
step width control adds up to one percentage point in either direction. The angle
from half the remaining difference and thigh length drives the amplitude
of pelvic roll, scaled by 0.62 to 0.82 with weight transfer. The knee solver connects each moving
socket to the ankle. Changing the pelvis keeps the person's stride length,
period and arm swing settings intact. As the weight shifts, the solver
measures the lateral distance from each hip socket to the shoulder.
It angles the upper arm and forearm outward together to give the relaxed
fingers room to pass the thigh. This estimate uses a wrist clearance of
at least 7.8% of height plus space for fuller hips, thighs and hands.
The solver preserves both arm lengths.

## Movement personalities

[Movement](../addons/bthumanoids/movement.gd) resolves each
[control](../addons/bthumanoids/README.md#movement-personalities) from
`body/movement/<key>` unless supplied explicitly. The resolved set travels
with the rig through changes in age, condition, equipment and form.
The physical cadence in `profile.measurements` remains in steps per minute.
The effective walk period multiplies the physical cycle by
`1 − 0.068 × assurance − 0.058 × restlessness + 0.024 × stiffness`.
The plan uses this period before limiting each step by speed, reach and
curvature. Bias advances one arm and delays the other by up to 0.17 radians.
The weight transfer offset is at most 0.26 radians. Neither moves a footprint.

The head leads a turn while the chest follows. Arm swing and trunk rotation
share the same step clock. Shoulder retraction eases to its travel limit.
The four-second lift changes the timing of extension and descent together.
For a pickup the preferred wrist leads during approach. Both wrists arrive
before closing and both handles remain locked during transport.

A sustained idle shifts between sides every 1.46 to 3.70 seconds.
Pauses shorter than 1.8 seconds scale the shift down, so the person can
stop briefly without transferring their full weight or swinging the coat.
The free hand
moves on a slower clock. Its peak time and size use an indexed
`gesture` child of a seed derived from resolved restlessness, so copying
the preferences or seeking to a different time reproduces the gesture.
As the leading arm takes a rail, the other available hand takes over.
A missing or disabled arm cannot take the gesture. Both hands stay on a
held case. Interruptions ease the gesture down with the idle envelope.
The pose exposes `sides[i].gesture` from zero to one during activities.

## Activities

The [plan](../addons/bthumanoids/activity.gd) compiles requests into timed
actions, route frames and ordered contacts. Its clock is absolute.
[Playback](../addons/bthumanoids/body.gd) emits events in the interval
after the old time through the new time, including when a single update
crosses several actions. A seek evaluates the same function without
callbacks. The caller owns world transforms. Convert between the public
−Z frame and the solver's +Z frame by a half turn about Y. See the
[API and limits](../addons/bthumanoids/README.md#plan-an-activity).

[Steps](../addons/bthumanoids/steps.gd) fixes each footprint in route space.
A standing start and a full stop have zero root velocity. A cubic curve visits each
stance center with a tangent along the planned heading. Short legs and
tighter turns shorten the time available per step. As speed rises relative
to the individual's natural pace, the fraction of each stride spent
swinging grows. Overlapping swings create flight. The supporting heel
or toe stays fixed as the foot rotates. Ascending feet lift before they
move across the riser. Descending feet move across the edge before they
drop. The public trajectory follows the route surface. Pelvis bob and
balance shifts stay in the pose.

In-place turns use a pair of steps for up to 180° in either direction.
The head leads the chest. The pelvis arcs around the supporting hip
while the inside foot lifts and turns toward the new heading. The
rear sole stays flat for the opening quarter of the turn. The heel
then lifts as the legs exchange weight. Above 45° the rear boot also
turns around its planted toe to give the landing foot room. The lead
foot lands facing the exit and keeps its whole sole planted while the
other leg swings through. The knees follow the boot headings.

A standalone turn finishes with both feet flat around the original
center. A longer rotation uses two equal pairs. Turn time depends on
angle and cadence. Carrying a case adds 20% to the duration. On a
moving surface each planted contact stays fixed relative to its support.

[Transitions](../addons/bthumanoids/transition.gd) connect turns to travel,
pickup and placement in either order. They also connect travel directly
to handling a case. Travel includes loaded and empty-handed movement.
Gaze and shoulder rotation can start before a lift finishes. The legs
can finish extending during a pivot. In a turn followed by travel, the trailing foot
swings directly to the first walking footprint. It plants before the
turn finishes. The inside foot supports the pivot and takes the next
step. The two actions share a single landing and its contact event.
The turn samples the start of the walk's cubic position and heading
curves during its final swing. The solver expresses the feet relative
to that moving root before solving the knees. The same footprint
anchors the stance on a moving support across both actions.

The worker crosses the action boundary in motion and still ends
the route at the requested frame. A cancellation before the
forward swing can finish on the spot. Once the outgoing step starts,
the character takes the remaining steps needed to stop. The hands
retain their grasp and release times relative to the handling actions.

The movement profile sets the preparation time. Each side of the
transition occupies less than half its clip, so a short intermediate
action can connect to both neighbours. Explicit idles, seats, stairs and
ladders keep separate starts and stops. Cancelling a pending action
lets its preparation ease out. A withdrawn reach retraces the hands
while the gaze returns to face forward.

The [pose solver](../addons/bthumanoids/action_pose.gd) combines weight,
breathing, lean and arm swing before solving for leg length and wrist
reach. It turns the head toward a fixed point up to 1.18 radians to
either side of the chest and between 0.51 radians up and 0.61 down.
The mount eases home, leaving each head's local animation clock intact.
A reach opens the hands and closes the fingers in sequence. Grasp
transfers the case once at 54% of pickup. Placement releases at 46%.
Both wrists derive from the same case frame throughout the loaded move.

A seat supports the hips 108 mm above its surface at reference stature.
The example top extends from 185 mm behind the target to 135 mm in front.
On a ladder the actor establishes both handholds, then moves one limb
at a time. Hand targets lie on the bars. The balls of the feet rest on
the crowns. The knee swings out to clear the plane of the rungs.
The actor pauses and reverses the sequence back to the original floor.
This exercise does not cross a landing at the top.

Interruption preserves earlier motion. A walk or run shortens beyond
the committed swing. A turn or stair flight finishes on both feet.
A seated actor rises after a supported pause. On ascent the last transfer
finishes before descent. A withdrawn target before grasp cancels transfer
and reverses the reach. After pickup the load remains attached until
a placement. Each independently interrupted body needs its own plan.

The [route survey](../tools/measure_route.gd) sampled all 25 reference
people at 120 Hz. Planted points drifted at most 0.0021 mm. A separate
GL Compatibility readback of six builds at all three
detail levels found maximum surface errors of 0.463 mm underfoot,
0.381 mm at the case and 0.425 mm at the ladder grips. The closest
seat vertices met the support within the 1/16 mm readback resolution.
These figures describe the sampled poses and reference props. The
solver does not check arbitrary obstacles or garment collisions.

## Moving supports

[Grounding a route](../addons/bthumanoids/README.md#moving-supports) is
optional. The [recorder](../addons/bthumanoids/supports.gd) divides its
duration into equal intervals no longer than 1/30 s. Support IDs bind
each foot to a local footprint. Translation interpolates linearly and
rotation follows the shortest arc. The rig stays upright about gravity.
The feet take support pitch and roll independently. The stance shifts
the pelvis and the two-link solve retains segment lengths.

The planner probes heel, ankle projection, ball and toe with a 45 mm
lateral allowance. It tries offsets up to 125 mm along the path and
45 mm sideways. A transfer may rise or fall up to 45% of leg length.
The swing lifts early to climb and delays descent onto a lower step.
Low bounds can increase swing height. The planner checks split stances
against moving samples and sweeps torso and load bounds through sampled
turns in the initial layout. The host must reserve the route and keep
it clear of new hazards. Use planar patches and local bounds. These
checks do not model arbitrary mesh collisions, sliding cargo or dynamic
traffic.

Balance combines the surface slope, a host cue and acceleration at the
footprints. Each estimate spans up to six recording intervals on each
side. Playback interpolates adjacent estimates. Steady translation alone
does not trigger a brace.

The hips shift and the trunk leans into horizontal acceleration and
uphill. A cue increases the response. With a fixed stance, the brace
adds up to 0.18 radians of lean. At reference height it shifts the pelvis
horizontally by up to 68.4 mm and lowers it by up to 22 mm. A free arm
opens opposite the shift. During idle a reachable rail takes priority
and holds the hand in support coordinates. Both grips take priority
during case work. The load follows a stagger and comes closer to the
chest when the worker leans back.

The [balance planner](../addons/bthumanoids/balance_steps.gd) examines
idle intervals and planted travel pauses on a single patch. It projects
gravity minus the acceleration of the stance midpoint onto the deck.
Nearby peaks form one disturbance. A host warning can prompt a step
ahead of the peak. Without a warning the worker reacts after onset.
A case lowers the threshold for stepping and increases the stride.

The worker steps toward the projected fall, widening sideways or
staggering along the direction of travel. A strong disturbance prompts
a longer, faster catch. The planner checks both ends of the sole against
the deck edges and sweeps the foot past local obstacles and rail posts.
It tries shorter steps and can lead a stagger with the other foot.
If space or time runs out, the worker braces in place.

One foot stays planted. The hips shift over that foot before lift,
then follow the stride as the wider stance takes the load. The stepping
foot returns to its original mark before the next action. Grounding
adds two toe-off and plant pairs per excursion to the contact timeline.
The route duration, displacement and prop handoff times stay unchanged.
Ownership changes at the exact scheduled transfer in plan time.
A disappearing required patch ends the plan and leaves recovery to the
host. A rejected fit leaves the original route intact.

In the [gangway trial](../examples/gangway/course.gd) the upper hinge
follows the deck. The lower edge slides along a 3.5% grade. A ten-second
loop combines 6° roll, 3° pitch and 120 mm heave with two lateral stops.
During the 1.25 s pause the feet straddle the hinge through the reversal.
The workshop drill slows at 8°, shelters at 12° and braces at 16°.
It relaxes the brace below 14° and waits three full seconds below 9°
before clearing shelter. The exercise scripts the pause and return.
The library has no built-in ship policy.

The [25-person survey](../tools/measure_supports.gd) compares the pose
with the analytic surfaces at 120 Hz. Across 84,076 samples the largest
planted drift was 0.292 mm, the largest rail error 0.313 mm and the
largest case grip error below 0.001 mm. The separate
[sole readback](../tools/verify_support_skin.gd) covers six builds,
three detail levels and four foot angles. The greatest penetration was
0.573 mm and the largest gap was 0.871 mm, rounded up. These bounds
describe the measured fixtures. Recheck new geometry and motion using
the [review procedure](../docs/development.md#gangway-review).

## Motion

A cycle goes from 0 up to 1 and wraps at 1. Walking takes two steps per
cycle. The motion solver places heel, ball and toe relative to a moving
origin. It solves the knee and elbow as two-link chains. Five spine
segments distribute trunk motion. The four-second lift uses an explicit
case path and scale-adjusted grip locations.

The upper spine sets the chest orientation. The resting shoulder span
sets the width of the rib cage. Each side uses the [reach calculation](#reach-and-twist)
in the chest frame, scaled to the build and mirrored for the opposite
side. The clavicle pivots at the sternum and the scapula carries the
socket. The skeleton draws them as separate rigid pieces. The robot
connects the same socket to the selected frame.

During a walk the arm swing drives the two shoulders in opposite
directions. For a lift the solver measures the forward angle from the
collar to the midpoint of the grips relative to the leaning torso. It
moves both shoulders together, then solves each elbow from its socket
to the wrist. The grip fixes the wrist offset in the case frame. The
case path is independent of the shoulders.
Each side exposes its `clavicle` and `scapula` transforms in solver space.
They include mesh scale and mirroring. The scapula origin is the
`shoulder` position.

The public Node3D faces −Z with +Y up. Internally the motion solver and
piece geometry face +Z. The figure turns 180 degrees about Y to convert
from solver space to body space. For example, a prop beside the body can
use `body.figure.to_global(body.pose.box)` for the case center during a lift.
The case, contact marks and floor belong to the workshop.

## Mechanical and skeletal assemblies

The [structure resolver](../addons/bthumanoids/structure.gd) starts at
`body/machine`. It filters the available frame families against all
explicit choices. It selects a compatible frame on the `frame` stream,
then each available part on its own named stream under that family.
An empty candidate set fails before changing the instance. Across
`port/00` through `port/255` in world 2857927792, forcing each family
produced 199 hydraulic, 213 rotary and 203 linkage configurations.
This count uses the structural dictionaries alone. Some differences,
such as pin placement, are easier to see in motion than in silhouette.

With a [purpose](../addons/bthumanoids/README.md#build-a-robot-for-a-job),
the resolver adds the job and variant below `body/machine`. Each of five
normalized requirements has a named stream with a spread of ±0.09 around
its job center. Edits apply before selection. The section grows with
load and reach. High moments require hydraulics. The largest bores need
open booms, and peak loads require rams, a yoke and a through axle.
Tight placement tolerances require a rotary drive and fingers. Long
field-serviceable arms require a linkage. Exposure at or above 0.84
requires guarded dual feeds, which exclude a return crank or peak-load
yoke. Each family has independent choices after these intersections.
The resolver draws only among the survivors.

Industrial frames carry paired reservoirs. Precision machines have a
cartridge bank, agricultural ones carry outboard service booms and use
broad foot pads. Expedition packs protect their supply lines. Salvage
frames adapt one side to a replacement casing. Heavy lifters carry
a stack of counterweights. Sole expansion extends outboard. In a
standalone lift the stance widens with load. Route contacts retain
the authored footprint. Longer mechanical arms solve the elbow again
while holding the wrist at the target.

The [machine plan](../addons/bthumanoids/machine_plan.gd) estimates working
moment from the drive rating, section squared and body scale cubed.
Two-arm capacity divides twice that moment by gravity and extended arm
length. The salvage transmission derates both sides. A damaged limb
retains 32% of capacity and 46% of speed, or 65% and 76% with a reserve
feed. An overload or unreachable case transfer is refused before
starting the requested plan. A fault under an excessive load parks the
body and signals loss of support. These are animation estimates.
They do not predict real equipment safety.

The playback clock slows with the payload fraction. During a lift or
a pick or place clip, a monotonic curve takes up drive play, accelerates
and settles at each stroke boundary. Both hands and the case sample
the same time. The event clock crosses the corresponding interval in
plan seconds. A direct seek is silent. The planning estimates describe
elbow travel and sweep, not collision tests against arbitrary scenery.

The person seed supplies `robot/enamel`, `robot/metal` and `robot/signal`
independently of the frame. These choices match the BTFaces robot
palette. BTHumanoids reads the streams directly, including for individual
replacement limbs. It shares each rigid mesh across identities and
assigns a [finish material](../addons/bthumanoids/machine.gdshader) per
body. The material follows the local coordinates of the moving part.
A pooled node receives the active material whenever it changes use.

Hydraulic frames pair a radiator or twin tanks with telescoping barrels.
Rotary frames have a turbine or capsule and separate stator and output
meshes. Linkage frames leave open space between the rails and carry a
lattice or bridge. All six chest assemblies share the collar and lower
spine mounts. At close range a single mesh includes the covers, vents,
recessed fasteners and markings on each rigid part. Medium detail omits
small fittings and simplifies rounded sections. Far detail uses simpler
bearing stacks and solid vent recesses. All three follow the same joints.

The [machine renderer](../addons/bthumanoids/machine.gd) follows the
shoulders, spine, pelvis and limb lengths of the same pose. The
[hinge solver](../addons/bthumanoids/mechanism.gd) uses the cross product
of the two segments with opposite signs for knees and elbows.
Hydraulic pins are fixed in their respective segment frames. The
barrel and rod retain their lengths while their overlap changes.
Rotary stators share the pivot with their output discs. The marks on
the discs follow the lower segment. On the open frame a pair of equal
cranks drives a tie parallel to the two bearings on the upper rail.

A hose joins two fittings beyond the moving drive. The chord changes
as the hinge folds. A bisection solve sets the angle of a 182 mm arc
from the ratio of chord to arc length. The loop bows away from the
hardware. A reserve feed uses ports 28 mm farther along each segment,
a guide 44 mm farther out and a 228 mm arc. The 5.5 mm tube radius,
offsets and length scale with
height relative to 1.74 m. Close detail uses twelve segments, medium
uses six and far omits the line. The plate and contact motion remains
the same. The [form sweep](../tests/forms_check.gd) samples 93,312
drive poses on the route and lift with both pelvic presets, both
sides, six builds and six drives. Maximum sampled flexion was 156.26°
at the elbow and 106.79° at the knee. Minimum piston overlap was
28.32 mm, compression reserve 18.38 mm and signed lever arm 11.88 mm.
A separate sweep at one-degree intervals covers 0° through 164° at
the elbow and 0° through 140° at the knee. Including these cases
lowers the minima to 26.28 mm overlap, 16.55 mm reserve and 4.37 mm
lever arm. At reference scale the minimum bend radius on the route
and lift was 62.57 mm.
The close polyline lost at most 0.45 mm of length. Its outer surface
cleared the moving drive's outboard plane by at least 9.5 mm within
rounding. This local clearance check does not cover contact with
the other limb, gear or scenery. No forces are simulated.

The [extremities](../addons/bthumanoids/extremities.gd) use four shared
bone profiles with independent rigid placements. Each hand has eight
carpals, five metacarpals and fourteen phalanges, including the opposing
thumb. Each foot has seven tarsals, five metatarsals and fourteen
phalanges. The heel supports the arch and the toes follow the ball
through roll. In the [contact checks](../tests/check_extremities.gd)
closed finger clearance was 0.27–0.50 mm and sole clearance was
0.12–0.49 mm at reference scale. Far skeletons retain the hands and
feet and simplify the small spinal processes.

The [socket API](../addons/bthumanoids/README.md#machine-frames-and-limb-sockets)
uses the same joint frames as the skin. The material masks replaced or
missing sections per side. Socket covers and end caps close the visible
interface. Each instance owns its choices, playback state and pooled
mesh nodes. Immutable geometry is shared. A splint preserves movement.
A lock limits the joint and available tasks. With leg support the
idle solver holds the pelvis fixed while the upper body moves.
The [assembly checks](../tests/check_structure.gd) exercise mirrored
replacements, equipment, form and detail changes, contact loss,
independent instances and all ten moving BTFaces layouts.

## Workshop skin studies

The [elbow, shoulder and reach labs](../docs/workshop.md) use the selected
rig in the workshop and Balanced `port/00` when opened directly. Each compares linear blend skinning
with and without corrective shapes.

The shoulder study raises the right arm sideways from 0° to 150°. A
fixed sternum anchors the clavicle. The shoulder blade turns around the
outer end of the clavicle and carries the upper arm socket with it.
The blade starts gradually over the first 30° and reaches 48° of
upward rotation, including 16.32° of clavicle elevation. At the top,
the upper arm has turned 102° relative to the blade. The fixed-socket
comparison holds both supporting bones still at the same absolute
arm angle. These angles describe one prescribed motion in one plane.

The shoulder patch has 121 rings of 80 vertices. A cubic spline joins
the chest and upper arm along each strip. Six poses, 30° apart, shape
the deltoid, armpit, collarbone and shoulder blade. Each pose adjusts
chest depth to recover the resting volume, measured by closing the
open ends with triangle fans. The lab interpolates the differences
from ordinary skinning with cubic curves and applies them after
skinning. The chest boundary stays fixed and the arm boundary follows
the humerus. The elbow instead stores its offsets in bind space.

## Reach and twist

The [Reach lab](../docs/workshop.md#reach-lab) uses the lateral study's
rest surface, weights and arm length. The first half of the scale lifts
the upper arm 90° forward. The second half holds the arm horizontal and
turns it 45° across the chest. The twist view holds the arm straight
ahead and turns it about its own axis from −60° to +60°.

The collarbone pivots at the sternum. Its outer end carries the shoulder
blade. The lower tip of the blade follows an ellipse in a horizontal
section of the rib cage. The solver finds the tip height from the fixed
length to the collarbone joint, then rotates the blade as a rigid piece.
The upper arm socket moves with the blade. The fixed-socket comparison
uses the same absolute arm orientation with the supporting bones at rest.

Three sets of five corrective poses share the straight-ahead pose.
The generator fits cross sections around the chest and arm, distributes
twist along the upper arm and adjusts chest depth to recover resting
volume at each key. It interpolates offsets after skinning separately
for lift, sweep and twist. The study does not combine arbitrary rotations
or simulate contact between the arm and chest.

## Leg surface

The [hip and knee study](../docs/workshop.md#hip-and-knee) generates
197 rings of 64 vertices from waist to calf. The thigh length sets the
distance between joint rings. Hip breadth follows the selected socket
span. The waistband tilts with the hip axis and takes half the lean of
the lower spine. The thigh and shin use the runtime hinge frames. The
displayed angles measure the bends between these adjacent frames.

Both panes start with the same profiles, skin weights and pose. The
correction follows the plane bisecting each bend and distributes twist
between the two bones. It wraps the outer contour and limits how far
the inner surfaces can squeeze together. A final width adjustment along
the thigh's lateral axis restores the volume measured with the ends
capped. It leaves the joint rings and end rings in place. The fitted
shorts are a material on the same surface. The study runs on the CPU
in the workshop and does not simulate cloth, muscle forces or collisions.

## Case grip

The lift starts with both hands closed. Each bar runs along Z, 246 mm
to either side of the case center and 60 mm above it. The reference
bar has a 12.5 mm radius. A 400 mm wide case leaves 33.5 mm of clear
space behind it. The reference wrist lies 38 mm outward, 63.78 mm up and 27 mm
back from the grip center. Finger length changes the vertical offset
and hand span changes the rear offset. The knuckles and tips slide
along contact tangents while the handle stays fixed. Mirror the lateral offsets for the other
arm. Multiply all distances by the body's height divided by 1.74 m.

The four fingers use three links each. The generator locates joints
where successive tangents to a cylinder padded by the finger radius
meet. The thumb approaches from across the palm. The skeleton uses
all five chains. Robot hands use two to four fingers and a thumb. The
[workshop](../docs/workshop.md#wrist-and-hand) also animates the
approach, staggered curl and release with fixed segment lengths.

The skin study uses one forearm and palm patch and five digit patches.
The left pane blends rigid transforms. The right rotates the wrist
sections, rounds the finger joints along tangent arcs and shapes the
pads against the bar. The cutaway colors measure radial distance to
the full cylinder even where the drawing omits the near end. The
two-handed view mirrors the skin across the case and follows the
runtime wrist and elbow positions. The hand fits this handle shape. It does not predict pressure, solve grasping for
arbitrary props or resolve collisions between fingers.

## Foot roll

Each foot follows the same stride half a cycle apart. The reference
length is 14.8% of height with up to 6.5% relative variation.
Breadth, arch height and lateral toe taper vary independently. The ankle sits 24.6% of that length forward
from the heel and 32.2% above the sole. The ball divides the foot at
75.8% of its length. The walk and the planted case lift use the same
dimensions.

At the start of a stride the foot lands heel first, pitched up 16°.
The sole settles by 11.5% and remains flat until 35%. The heel rises
around the ball while the toes stay level. From 50% the foot rolls onto
the toes. The bend between the two segments peaks at 26° at 55%. The
toe pivot stays planted through 60%, then swings forward. The solver
accounts for the shortening of the horizontal footprint as each segment
rotates. Ground motion cancels body travel during each planted interval.

The [ankle and foot study](../docs/workshop.md#ankle-and-foot) samples
the knee, ankle, heel, ball and toe directly from the walk. It scales
one reference surface to the selected build. A continuous patch runs
from calf to forefoot. Five toe patches share the toe pivot and differ
in length, width and height. The far leg mirrors the lateral geometry.
Both panes use the same rest points and weights. Standard skinning blends
the transformed positions. The correction interpolates rotations, shapes
the front ankle crease during forward lean and spreads and flattens the
pads as they approach the floor. The inner arch retains clearance.

The bottom view colors the surface by height. The stride readouts sample
the lowest vertex in each region. This isolated view runs in the workshop.
Its open calf boundary and toe seams may show when orbiting. The model
uses a flat floor and does not simulate forces or independent toe joints.

## Full body surface

The [full-body study](../docs/workshop.md#full-body) evaluates the
selected rig once per frame. Both panes share its pose, camera, case
and floor. The torso follows the chest and pelvis. Its armholes and
lower edge share vertices with both sleeves and the upper legs.
A shared inseam connects the legs. The calf blends into the ankle
along the shin, and the forearm turns into the wrist around the
elbow-to-wrist axis. Normals span the joins.

The collar and the top of the shirt follow the clavicles and shoulder
blades. On the corrected side, the rounded armhole opens into a curved
deltoid section. When the arm hangs down, two cubic curves with a shared
tangent trace the outside of the shoulder from the trapezius over the
socket. As the arm rises, the moving section takes over. The upper arm
continues the sleeve ellipse into the elbow bend plane. Its frame
carries part of the upper arm twist. The
remaining twist spreads down the arm before the elbow. The elbow and knee
follow their respective bend planes. The shin carries the upper calf
contour into the Achilles with a cubic curve per column. Its two tangents
come from the muscle above and the ankle below.

The back curves inward above the belt. Each upper leg blends from the
waist and inseam to the moving thigh. A symmetric average along each
limb softens changes in slope while preserving both end rings, so palm
and ankle attachment points stay fixed. The runtime skin bakes these
contours during preparation.

The palm divides into four finger sockets. The thumb branches from a
separate opening on the side of the palm. Five sockets span the forefoot.
Adjacent sockets share the vertices along the web between them. Each
web follows both digit bases as they move apart. The fingertips and toes
close over their pads. Nail beds use the person's skin tone with a lighter
tint. The assembled surface has one connected component and one boundary
at the collar. The isolated hand and foot studies still use open patches.

The hands curl loosely during the walk and close around the bars throughout
the lift. The feet follow the heel, ball and toe pivots. Corrections change
the surface while the joint positions stay fixed. The
[anatomy capture](../docs/development.md#review-the-cast) also exercises
spread, thumb opposition, release, lateral elevation, reach and twist.
These are controlled study poses.

The CPU diagnostic uses vertex colors for the shirt and shorts. The
[public human](../addons/bthumanoids/README.md#human-bodies) uses the same
surface to prepare a pose texture and uses interpolated material coordinates
for the fabric edges.

## Runtime skinning

The [baker](../addons/bthumanoids/human/bake.gd) evaluates the corrected
surface once at each of 24 walking phases and 11 points on the upward
lift. The descent reverses that path. The first sample supplies the
reference positions and fixed topology. Each vertex belongs to one of
[19 local frames](../addons/bthumanoids/human/binding.gd). Each sample stores
the position in metres and the area-weighted unit normal relative to that
posed frame. This includes the corrected folds and changes of volume.
The texture uses half floats, two strips per sample, with 1,024 columns
and 19 rows per strip. It belongs to one resolved rig.

Activities use one additional neutral sample and two adjacent bone
weights per vertex. The [action skin](../addons/bthumanoids/human/action_skin.gd)
blends joint transforms as dual quaternions and uses an independent
support height for each foot. It accounts
for the seated surface and expands the chest during breathing. Wrist flexion
spans the last 29 mm of the forearm and the first 26 mm of the palm at
reference stature. The base of the thumb follows the hand. This adds
311,296 bytes per unique shape to the shared texture. The three detail
levels use the same bindings.

Each arm has a frame that follows the palm's roll while keeping the
forearm axis fixed. Roll builds from 56 mm below the elbow to 87 mm
above the wrist at reference stature. The wrist then takes the bend.
For free [host poses](../addons/bthumanoids/README.md#pose-human-hands),
flexion and extension share an elliptical limit with side bend. The
semi-axes are 62 degrees of flexion or extension and 22 degrees toward
the thumb or 34 toward the little finger. These are animation limits.
A solved case, rail or rung takes priority.

Each human hand adds three wrist-relative transforms per digit. The
open mesh stores each vertex's digit and position along the chain.
The knuckle controls spread, the little finger leads the curl and
the terminal joint follows the middle joint. The thumb opposes the
fingers along its own arc. The shader blends adjacent links around
each joint and eases the thumb into its socket.

On a free hand, wrist to knuckle distances follow an arc of 85, 90,
84 and 74 mm from index to little finger at reference stature. Curling a
finger keeps its root on that arc. The reference middle knuckle lies
about halfway from wrist to fingertip. During a supported grasp the
whole palm cups against the handle. The target weight scales this
correction from 0.45 to full closure. These transforms use
the existing neutral and lift samples at every detail level. Each
renderer reuses a hand’s local transforms while its spread and five
digit controls stay the same, even as the wrist moves.

For the two cycles the motion solver runs at the requested time. The
vertex shader interpolates four local samples with cubic weights and transforms the result by the
live frame. It applies the flat floor limit to the feet in posed space.
The collar, grip and prop use the same full pose at every distance.
The three surfaces contain 38,352, 4,794 and 1,198 triangles. Lower levels
keep a subset of the original vertex addresses. Near the camera use the
close surface to see individual digits.

Automatic detail measures the projection of the standing height parallel
to the camera's up axis at the body's midpoint. This keeps a crouch from
changing the level. On approach, the thresholds are 110 and 352 pixels.
On retreat they are 288 and 90 pixels. A cut can cross both at once.
Outside a conservative screen margin the clock and pose continue while
visual updates wait for the next visible frame. Contact events continue.
An offscreen actor skips portrait detail selection. On return it fits the
head to the current pose before selecting a level. A camera change also
updates a paused human. Attached portraits measure their own projected
height independently.

`prepare_identity` and `from_identity` resolve history against the same
base rig before the first skin bake. The generator retains up to 16
portrait levels by default. Each head keeps its own pose and materials.
The generator caches four exact matches by body seed, build, hip span
and the full set of resolved physical and movement values. Walk and
lift corrections are baked against those specific shoulder and hip poses.
Each instance keeps its own material, skin tone, head and clock. A form
change retains the prepared mesh on the node until it is freed. See the
[measurement procedure](../docs/development.md#runtime-skinning).

The [streaming check](../tests/check_streaming.gd) compares a standalone
`motion_for_identity` rig to the fully dressed actor. Both include the
same history and movement inputs. [Skin preparation](../addons/bthumanoids/README.md#prepare-a-skin-during-play)
uses a private rig and a worker for CPU sampling and mesh array reduction.
Only `advance()` can publish finished geometry to the generator's cache.
`request_cancel()` suppresses publication immediately. Subsequent
`advance()` calls return true once the worker has joined. Explicit
`cancel()` and last-reference release wait for the worker. Repeated
advances of a completed job return true without another upload. Cache
eviction follows the same rules as synchronous preparation.

A [host pose](../addons/bthumanoids/README.md#display-a-host-pose)
uses the action skin and stores an independent copy of the sample.
It interrupts playback without sending contacts. The elapsed time drives
condition and weather. Unspecified hands use a relaxed curl of 0.4.
An unmarked foot uses the lowest of its heel, ball and toe as the sole
height. Paused camera and detail updates keep this pose and clock.

## Clothing and equipment

A single `dress` call can apply a recipe, slot changes and tailoring.
Validate dependencies on the final set of layers. Preserve the recipe's
pattern defaults when replacing the outer garment. An invalid combination
leaves both the current equipment and pattern unchanged.

The [wardrobe](../addons/bthumanoids/wear/wardrobe.gd) belongs to a human
instance. [Recipes](../addons/bthumanoids/wear/outfit.gd) validate changes
before replacing the read-only outfit. The person's `clothing/outfit` and
`clothing/dye` Seedpath children choose the recipe and swatch independently
of anatomy, gait and view distance. A build change creates a newly fitted
body. Apply the recipe and any slot edits to it. See the
[slot rules](../addons/bthumanoids/README.md#clothing-and-equipment).

The first walk sample supplies chest, waist, belt, hip, upper arm,
wrist and thigh rings. [Patterns](../addons/bthumanoids/wear/patterns.gd)
uses circumference and limb length to draft tapered pieces in metres.
The sleeve and leg use mirrored templates. The two halves of the sleeve
cap share the front and back armhole lengths. Seam segments run in matching
directions, with the same fractional distance along each segment. The fit
checks winding, positive area, paired lengths within 0.01 mm and nonzero
opening lengths before replacing the active pattern.

The independent `clothing/pattern`, `clothing/fabric` and `clothing/wear`
paths supply cut details, cloth choice and condition. A pattern seed
overrides cut details only. Pocket, knee, cuff and repair coordinates
move with the panels across poses and detail changes. Wear darkens cuffs,
knees and hems. A fade value above 0.56 adds stitched repairs. The optional
scarf requires a shirt. See [tailoring](../addons/bthumanoids/README.md#tailoring)
for the public controls.

The wardrobe combines these circumferences with the resolved collar,
shoulder, hand, wrist, inseam, ankle and sole dimensions. The
[fitted panels](../addons/bthumanoids/wear/panels.gdshaderinc) share the
corrected body's indices. Each vertex stores a circumferential direction,
section number and side in four bytes. All three levels keep the same
coordinates for retained vertices. The shader interpolates coverage and
panel coordinates separately across armholes, cuffs and hems.

A single exposed surface combines the base, shirt, trousers, gloves,
outer fabric, strap and belt. Flexion adds room at the shoulder, elbow,
seat and knee. The glove tapers to the finger pads at contact. Taking
a layer off restores the covered surface in the same draw. This gives
close-fitting clothes. Loose sleeves, fabric self-collision and separate
layers visible inside an open coat are outside this model.

The [accessories](../addons/bthumanoids/wear/accessories.gd) fit a hat to
the head or its supplied band marker and shoes to the heel, ball, toe
and shin frames. The sole occupies the first 16 mm above support at the
reference foot length. Its thickness scales with the foot. The upper
bends over the ball, the shaft follows the shin and the shoe replaces
the covered foot. Rigid pack and holster parts use chest and belt mounts.
The belt follows the hip line and lower spine. The small fasteners
disappear below close detail and the holster disappears at far detail.
The generic hat, shoe and hardware patterns share geometry. Measured
headwear is local to the wearer. The head owns its live markers, bare
sections and groom. The [pattern catalog](../addons/bthumanoids/wear/headwear.gd)
declares garment clearances, stretch and allowed stacks. The [panel builder](../addons/bthumanoids/wear/millinery.gd)
uses the resolved sections to sew the fabric, hems, knots and brims.
A dust cover follows the nose at the upper binding. Extra room for the
beard and open jaw goes below the binding. The hem turns under the chin.

A requested stack must fit as a whole. A rigid helmet has zero stretch.
Try alternatives only in the requested order. A failed request leaves the
current mesh, hair and choice in place. A form change suspends the fit
outside the human form. Detachment releases the groom. The workshop
checks the requested outfit against a candidate head before applying
identity, head, age or preset edits. Preserve the recipe and requested
policy, never the generated triangles or temporary tie.

A supplied `HatAnchor` must be a local rigid Marker3D with positive
handedness and finite coordinates. Its optional `hat_size` holds positive
finite X and Z radii. The body validates it before accepting a hat or
attaching a head with the hat selected. A marker alone suffices.
The live hat frame follows body poses and optional `fittings_changed`
events. Detaching disconnects the listener, hides the hat and releases
the collar and back contacts. A head with no accessory marker retains
the eye-frame estimate. The optional back frame uses the current chest
pose and a depth allowance for the ribs and outer layer.

The [coat](../addons/bthumanoids/wear/tails.gd) pins two panels to the belt.
The [scarf](../addons/bthumanoids/wear/scarf.gd) has a neck wrap and two
unequal ends. Each uses 96, 48 or 32 grid nodes at close, medium or
far detail. Both sample leg and turn motion 160 ms earlier. On a route
they also sample at 80 ms to estimate acceleration. Both garments share
the earlier poses for one update. History uses the same leg solution as
the full pose, including changes of support and load. It skips the spine,
arm and grip solves. The current pose still includes all joints.
An abrupt discontinuity
settles the cloth. A fixed pose settles within the history interval.
Walk and lift wrap at the loop boundary. Planned activity clamps at its
start. Disabling cloth motion keeps the pose and contact projections.

| Fabric | Mass per square metre | Thickness | Bend | Damping | Maximum extension |
| --- | --- | --- | --- | --- | --- |
| Light | 150 g | 0.7 mm | 0.16 | 0.25 | 5.5% |
| Canvas | 390 g | 1.6 mm | 0.48 | 0.55 | 3% |
| Leather | 780 g | 3.2 mm | 0.84 | 0.83 | 1.2% |

Bend and damping are response controls. The model approximates the
clothed thighs with tapered capsules and the chest, seat and bottom of
the pack with local surfaces. A hanging hand presses the flap inward.
The pressure fades as the hand swings away. Flexible cloth reserves
extra room at the seat for stretch between links. A support rail supplies
a segment in pose space. Contact projection preserves link length where reachable. Pins
and tucked edges deliberately touch their supports. The clearance view
shows fitted offsets along the skin normal and local clearance samples
on the moving strips. These samples cannot guarantee separation between
triangles, from every finger, hair or arbitrary props. Use the
[fit survey and renders](../docs/development.md#clothing-review) together.

## Head and neck

BTHumanoids depends on BTFaces and Seedpath. `generate` and `from_identity`
attach one portrait, skull or robot head for the corresponding form.
`body.identity` holds the resolved identity and fixes the form and age.
Detaching releases the [head](../addons/bthumanoids/README.md#head-attachments)
to the caller and clears that snapshot. The rig keeps its seed.
`generate_body` leaves the neck free. The joint guide marks the pivot.

The body supplies projected height to an attached head that supports
`projected_height(camera)` and `select_detail(pixels)`. Set
`body.auto_head_detail = false` to leave selection to the caller.
The workshop uses that setting for a forced portrait level and keeps
automatic selection for the default. Presets store the requested choice.

The workshop and its copied examples use the same complete actor path.
A change of form or age rebuilds the actor from the matching identity. The joint
guide shows the pivot on its own. Both **Compare** panes share the
same identity and retain their heads through changes of motion.
For humans the workshop stores explicit hair choices, including bare
scalp, separately from identity locks. Validate length against the
selected style and the resolved body identity before replacing a preset.
Only choices are persisted. The head rebuilds paths and fitted frames.
The workshop passes the seven crease edits to BTFaces.
The preset stores explicit strengths, including zero, independently
of the expression channels. BTFaces derives paths and their depth
from the shared person and age. The runtime needs only the fitted head.

The workshop samples the BTFaces demonstration at the number of
completed cycles plus the current phase, multiplied by stride time,
the four-second lift duration or the route duration. Pause, slow motion
and scrubbing
therefore apply to both heads. The runtime leaves the attachment's
own animation clock under the caller's control.

The eye midpoint lies 18 mm above and 65 mm forward of the skull
landmark at 1.74 m height. Both distances and head geometry scale with
`height / 1.74 * (1 + 0.10 * youth)`. The offsets rotate with head pitch. The optional head size changes the geometry
around that midpoint. A static `HeadAnchor` marker maps a model's own
pivot and facing to this frame. A rigid head uses the body's neck.
When `fit_neck` succeeds the head supplies the upper neck. The collar
has a half-width of 54 mm and half-depth of 50 mm at reference height.
Both scale with the body independently of head size.

The rig retains the original person as `rig.identity`. The [full-body
workshop](../docs/workshop.md#full-body) passes that node to BTFaces.
The face and body sample independent children of the same person.
Changing build or pelvic proportions preserves facial geometry, hair,
facial hair and pigmentation. Exposed body skin uses the portrait's
base color. Both views share a portrait mesh for each detail level.
They sample separate materials at the same point in the four-second
timeline so blinking, glances and resting expression stay in sync.

The rig faces +Z and BTFaces faces −Z. The head and collar both turn
half a revolution about local Y. The head follows the skull and pitches
down during the lift. The opening follows the torso between the collar
and neck landmarks. The portrait fits its lower neck to that opening
in head space, with the edge tucked inside the shirt. The neck overlaps
the shirt at the collar. The meshes remain separate.

Each pane selects head detail from the projected crown-to-chin height.
Zooming in can load a finer mesh. Scrubbing, walking and lifting reuse
the loaded levels.

## Wind

[Air](../addons/bthumanoids/wear/air.gd) evaluates one [weather input](../addons/bthumanoids/README.md#wind-and-garment-motion)
for each visible pose. Pose, rigid attachments and equipment establish
contact shapes first. Independent coat tails and the chest scarf use
the same force as the portrait. Exposed hair settles against shoulder,
chest, back, collar, pack and case balls. Wrap ends and draped panels
then sample the body and hair. Each free tip moves to
the closest clear point on its fixed-length link sphere. Where surfaces
meet, the solver checks the intersection of their boundaries.
The seam, trim and knot share the panel coordinates. The final shader
slides the hem around the folded collar. There is no feedback into
the skeleton, supports, hands, face or case.

The body samples previous pelvis and displacement at 80 ms intervals,
at most six times and three at far detail. It shares the per-pose
samples with the garment solver. A damped sum of velocity changes and
yaw yields lag. The first route pose repeats its start. Cycles wrap.
Missing samples, a displacement jump beyond 56 cm at reference scale
or a turn beyond 1.45 radians in one interval discard the hair impulse.
Parking and explicit reset suppress history. The result uses the
current pose clock on return from culling. Compare direct seek and
playback within 0.001 mm at a common time and detail. The
[replay test](../tests/check_wind.gd) samples 24, 60 and 120 fps.

The sleeve and torso surfaces are richer than their obstacle samples.
Measure overlap at free controls and inspect actual hems at full scale.
The solver does not guarantee triangle-level separation.

## Hair aging in the workshop

The [head editor](../examples/workshop/head_editor.gd) resolves its draft
against the current person's profile age. The [field list](../examples/workshop/heads.gd)
uses the BTFaces hair aging options and limits. Saving retains only the
explicit head edits, including any pinned pigment and density ages,
regional fractions and pattern. Loading regenerates the current portrait
and fits the saved outfit in order. Age changes leave the saved cut and
time holds intact. The runtime body accepts fitted heads independently
of the generator used to create them.

## Life history

[BTHumanoids.History](../addons/bthumanoids/README.md#life-history) maps a
validated sample onto the existing [condition](#physical-condition).
The seed controls pigment, mass and stamina sensitivity. The host
chooses experiences. BTFaces validates the shared inputs. Complete humans inherit
the sample when created and when a task supplies new condition inputs. Omitted inputs produce the original condition.
Training, weight and nutrition influence the profile. Low health,
hardship and poor nutrition can increase exertion and fatigue or reduce
endurance. Recovery enters the existing fatigue calculation once.

Explicit task fields take priority. The adapter preserves movement
preferences, identity, adult bone lengths and contact constraints.
Existing weight, joint, load and action limits still apply. A caller
must check the result of `body.set_condition()`. Repeated samples use
the original rig and cannot accumulate changes by replay.
