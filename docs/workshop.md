# Workshop

## Physical condition

Select **Condition** above the preview. Choose **Load a demo** to try
aging, training and weight, exertion and recovery, injury and prosthetic
fitting, or machine service. Use **Human** for age and clothing changes.
Choose a robot with a purpose to see drive limits during service.

1. Select **Baseline** to edit the starting state, or **Add change** to
   insert a change. Set the time and ramp length in seconds and press
   **Set time**. Changes at the same instant follow their list order.
2. Select **Whole Body** or a limb, then a field. Use **Set** to record
   the value and **Clear** to remove just that edit. Removing a change
   leaves the other times intact.
3. Drag the timeline or use **Start**, **Play** and **End**. Pause the
   action separately to inspect one pose through the changes. Watch the
   stride, available actions, capacity and limiting side under the editor.
   Shape changes can pause the preview while the new skin and outfit load.
4. Use **Copy example** for the sequence and current sample. A
   [character preset](#character-presets) records both clocks and the
   original profile. **Reset timeline** restores the unmodified character.

See the [condition controls](../addons/bthumanoids/README.md#physical-condition)
for ranges and the distinction between task seconds and age.

## Body motion

The two figures in **Compare** share identity, build, profile and phase. Enter a
person ID and press Enter, or click **Next** to advance through port IDs.
The six named builds fix proportions while allowing seeded variation.
Use **From seed** to generate the build too. The **Pelvis** selector
sets hip joint spacing and the adult frame independently of the build. Leave it at **From
seed** for the natural range of the generator or choose **Male** or
**Female** to shift that range. Read **Hip joint span** to see the
distance between the sockets. Change forms at any time.

Select **Human** to see the installed [runtime surface](../addons/bthumanoids/README.md#human-bodies).
The first selection prepares the skin and may pause for several seconds.
Choose a fixed detail level to inspect the surface or leave it on automatic.
The label under the figure shows the active mesh. The separate **Full body**
study compares the CPU reference with and without joint corrections.

![Runtime human walking with automatic detail](images/human.jpg)

BTFaces resolves the ID and age before BTHumanoids builds the rig.
The two panes use matching portraits, skulls or robot heads. **Next**
changes both heads. Changing the build or pelvis preserves their
designs and fits them to the new body size. **Joint guide** shows
the skull pivot on the upper neck. Pause or scrub to inspect jaw opening
and mechanical motion at the same instant as the stride or lift.
The copied example starts each head's own clock for live playback
unless you choose **Park**.

- Drag horizontally to orbit. Scroll to zoom. Home resets the view.
- Press Space to pause or resume and S to toggle quarter speed.
- Drag the slider or tap an arrow key to pause and inspect a pose.
- Choose **Lift case** to inspect hand contact and knee flexion.
- **Copy example** copies statements to paste inside a Node3D method.
  They recreate the identity, build, pelvis, traits, form, head, limb choices,
  machine frame, outfit, movement personality and action.
  The human, robot and skeleton examples use BTFaces. Supply a camera,
  lighting and, for the two cycles, world translation and any case or floor.

To inspect the shoulders, choose **Skeleton** or **Joint guide**,
orbit behind the figure and press S. The gold collarbones and teal
shoulder blades in the guide meet above the arm sockets. Follow the
lower tip of each blade as the arms swing. Switch to **Lift case** to
see both shoulders reach forward together as the case lowers.

![Skeleton and robot lifting matching cases](images/lift.jpg)

## Movement personalities

Choose **Personality** beside **Motion**. Start with the generated traits
or choose **Neutral**, **Military**, **Practiced** or **Relaxed**. Each
slider can be edited independently. Use its reset button to restore the
seeded value, then select **Apply movement**. The readout shows the
applied walk period, preferred hand, forward and backward hand travel,
largest torso turn and weight transfer timing shift.

Lock **Body** and **Outfit** to compare gait on the same dressed figure.
Then choose **Next identity** to advance the movement seed. Lock only
**Movement** to carry a movement identity across different body shapes.
An enabled lock remembers the world seed and person ID at the time you
set it. The body identity also supplies the head and machine. The outfit
keeps its pattern seed and colors while fitting to the current figure.

Choose **vs. Neutral** or another movement preset to place a
second copy of the body beside the current one. **Real time** shows how
far each figure has progressed after the same time. **Shared phase**
aligns the poses at the same fraction of their cycle or route. **Silhouettes**
hides surface detail and figure labels while retaining the shapes of both
characters and their cases. Use the play button and speed controls below
the preview to inspect the differences.

The [character preset](#character-presets) includes the edits, lock
sources and view settings. **Copy example** includes the resolved movement
values and any separate outfit identity.

## Character presets

In **Body motion**, choose a **World seed** and **Person ID**. Use the
same integer seed and ID as in the BTFaces workshop to start with the same
person. Apply any pending edits in **Proportions** or [Head](#head-settings)
before switching panels. Pause and scrub first to save a still pose.

1. Open **Presets** above the preview. Playback waits while the list is open.
2. Enter a name and choose **Save new**. Select a name and choose **Load**
   or double-click it to return to that character. A running action resumes
   from its saved position.
3. To keep the original while experimenting, enter another name and choose
   **Duplicate**. This copies the selected saved character. **Save new**
   always takes the current preview.
4. **Rename** uses the new name field. **Update** replaces the selected
   preset with the current character. Both **Update** and **Delete** ask
   for confirmation.

The library lives in `user://character_presets.json` in Godot’s user data
folder for BTHumanoids. Quit the workshop before copying the file to another
machine. After a project rename, copy the file from the previous project’s
user data folder into the new one before saving presets. Back up any
existing library first. Use the same generator revisions to reproduce seeded choices.
See [what a preset saves](../spec/BEHAVIOR.md#workshop-presets).

## Head settings

Select a body form, then choose **Head** above the preview. Choose a group,
select a field and adjust its value. A dot marks an explicit edit. **Reset
field** returns to the generated or default value. **Reset all** clears head
edits for every form. **Apply to head** commits the draft to the preview.
**Close** discards it. Use **Presets** to keep the result after quitting.

- In **Face**, move **Facial Profile** from −1 (masculine) through 0
  (original) to +1 (feminine). The profile follows the shared age,
  blending in between 13 and 18. It leaves the body build, pelvis and
  haircut choices independent. Save the result with the other head edits.
- In **Portrait detail**, check the level, scalp triangles and strands
  at the time you opened the editor. **Automatic** uses the projected
  head height. A forced level stays selected through motion, zoom and
  preset reloads. Body detail remains independent. Apply the edit and
  reopen **Head** to measure the new level.
- Open **Grooming** to choose one of 41 cuts, including **Bare**.
  Check the required length in centimeters. Enter available hair length
  in meters. Try 1.1 m with **Twin Braids**. Change drop and fullness
  and turn the body to see the ties. Hair too short for the cut blocks
  **Apply to head**. Set length explicitly to carry it to another identity.
  A saved preset keeps the cut, numeric edits and layer switches. Reset
  the hair style field for automatic selection. Try a high tail in
  [Headwear](#headwear) to compare an open cap and a helmet.
- For **Human**, edit face shape, features, hair, facial hair, grooming
  layers and portrait detail. Edit age once in **Proportions** for both
  body and face. In **Aging**, set onset and duration in years, then
  adjust strength from 0 to 1 for eyes, midface, lower face or skin.
  A strength of zero disables that region's extra late-life changes.
  In **Facial volume**, use −1 to hollow or 1 to fill the temples,
  under-eye area, cheek pads, lower cheeks, jowls, chin or throat.
  Positive cheek descent moves fullness down. At 35 the additions are
  zero. Compare the profile at 85, then reset the field to restore its
  seeded value. A zero edit keeps just the underlying aging effect.
  In **Creases**, pick a region and set its response from 0 to 1.
  Use **Full** portrait detail and zoom in. Try a smile with strong
  crow’s feet, then return to neutral. A preset saves explicit edits,
  including zero. Reset the field to recover the generated strength.
  Expression channels override the selected expression.
  Turn off idle motion to hold a directed expression still.
- For **Robot**, choose a generated optical layout or any of the ten
  designs. Editing aim, focus or signal holds the mechanism in a directed
  pose. Reset those four controls to resume its motion.
- For **Skeleton**, set the jaw opening or reset it for animation.

The preset retains edits for the other forms when you change the visible
one. To reuse a character in game code, load the preset and use **Copy
example**. The example starts the action in your scene. It leaves the
workshop camera and playback position in the workshop.

## Structure

Choose **Structure** in Body settings. Select **Robot** and switch
**Machine frame** between **Hydraulic**, **Rotary** and **Linkage**
while paused partway through a lift. Choose **From seed** to let the
job and identity choose the frame.

In **Design**, keep `port/11` and change the purpose. Compare the exposed
field linkages with the guarded expedition pack and the rear weights on
the heavy lifter. Set a requirement with its slider or press **Auto** to
return to its seeded value. Lock one part and press **Reroll** to find
another compatible variant. An explicit frame stays selected when you
change jobs. If the requirements conflict, the panel explains why and
keeps the last working assembly.

**Inspect** shows the load path, drive estimates, cable guide offset,
parts and exclusions. Use **Limbs** to damage a drive, then compare the
speed and capacity with an intact assembly. **Copy example** includes
the purpose, overrides and locked part.

Zoom in on a shoulder or knee. The enamel, trim and signal lights match
the generated head and stay consistent when you switch frames. Try
`port/01` for a turbine, `port/03` for twin tanks and `port/09` for
an open lattice. Scrub the lift to see the rotary cover move against
the fixed side of the joint or a hydraulic rod slide into its barrel.

Each limb has two controls. The first selects its construction. **Native**
follows the chosen body. A replacement stays in place when you change
forms or person IDs. Try a **Skeletal** left arm on a robot, then switch
to **Compare** to inspect the same arm on both figures. The second
control sets its condition. **Damaged** still allows motion. Choose
**Locked** to immobilize a joint, or remove the whole limb or just its
hand or foot.

Try **Carry case** and select **No hand** while the case is in the air.
The workshop clears the case and switches to **Park**. You can still
choose **Walk**. A disabled leg or missing foot requires support and
leaves **Park** and **Idle and look** available. The workshop adds a
stand under the hips. Supply your own support in a copied scene.

**Restore all** returns both figures to intact native limbs and their
seeded frame. Choose a motion to leave **Park**. **Copy example**
includes the current construction, condition and motion.

![Linkage robot lifting a case with a skeletal left arm](images/structure.jpg)

## Outfits

Choose **Outfits** in Body settings to switch to **Human** at the current
pose. Choose a recipe, or pick **From seed** to let the identity choose
one. Use **Base outfit** for the jersey and shorts. **Fitted** adds the
shirt and trousers. Edit a layer while the figure moves or pause and
scrub to compare the same pose. **Reset all** reapplies the recipe.

In **Layers**, add trousers before the belt, a belt before the holster,
and a shirt before the shoulder strap, scarf or outer layer. A pack
requires a shoulder strap. Remove items in reverse order.

In **Tailoring**, try **Coat** during **Walk**. Choose **Light** and
use **Compare the same pattern** to put **Leather** beside it. Orbit
behind both figures, press S for quarter speed and watch the hems.
Toggle **Cloth motion** to isolate the effect of inertia. Choose a
different build instead to inspect how the cut fits another frame.

Try **Lift case**. Increase **Sleeve roll** and watch the cuff move up
the arm and thicken. Adjust ease, fastening and wear independently.
Use **Pattern** for panel colors and **Seams** for stitching.
**Clearance** shades small gaps red and larger gaps green. A red pin
or tucked edge may be intentional. Check the normal view alongside it.
**Half cutaway** exposes the shirt and hides the pack.

**Copy example** includes both figures when comparing, with the edited
settings. **Done** or Escape closes the comparison and clears inspection views.

![Inspecting an outfit as the wearer lifts the case](images/outfit.jpg)

## Routes

In **Body motion**, open **Motion** and select **Full route** to look
around, turn, accelerate into a run, stop, carry a case, sit, stand,
take the stairs and climb a ladder. The camera follows travel while
keeping a fixed heading. The workshop repeats the route from its start.
The library stops at the end.

Choose a single task to inspect one movement. **Targets** shows the
settings for that task. Move a slider to change the speed, turn, gaze,
case, seat, tread or rung dimensions. The minimum effective tread depth
is the person's foot length plus 5 mm. **Reset all targets** restores
every field. Press Escape or **Done** to close the panel. Use the
arrow keys for 1/30 second increments or S for quarter speed.

![Adjusting motion targets during a lift](images/targets.jpg)

The route examples use [route.gd](../examples/route.gd),
[supports.gd](../examples/supports.gd) and [stage.gd](../examples/workshop/stage.gd)
at their project paths. The example stage shows the supports for the
current exercise. Its platform retracts for a loaded step. For your
own world, use the [runtime controls](../addons/bthumanoids/README.md#plan-an-activity)
and position the props yourself.

## Gangway

Choose **Gangway** to see the current person cross from uneven
ground to a supporting ramp and onto a deck. **Body motion** returns to
the main study. You can also open the [standalone scene](../examples/gangway/main.tscn)
and press F6. The standalone view links back to the body workshop.

- The course menu switches between **Gangway**, **Obstacle course**,
  **Shelter drill**, **Distant rail**, **Deck loss** and two turns. The obstacle course
  adds a low beam, a cross slope, staggered treads, gaps and a narrow bridge.
  In the drill, jump to **Rail** and play through both rolls. The first
  level period lasts 2.99 seconds, so shelter continues into the second roll.
  A distant rail leaves the hands free. Deck loss stops on the last valid
  pose at **Brake** and disables later jumps.
- **Narrow turn** lets the worker through empty-handed. With a case the
  route ends at the stop before the turn. Switch to **Wide turn** to
  watch the worker carry the same case through.
- Turn off **Moving deck** to compare the same route on fixed supports.
- Jump to **Brake** and scrub back half a second. Watch the worker
  step out, take weight and bring the foot back. Turn off **Carry case**
  to compare the shorter free-hand step. Switch **Rail
  present** off to see the response at an opening.
- Choose **Fixed course**, **Follow worker** or **Fixed landing**.
  Drag to orbit, scroll to zoom and press Home to reset the camera.
- Press Space to play or pause and S for quarter speed. Scrub the slider
  or step by 1/30 second with the arrow keys. **Crossing**, **Brake**,
  **Set down** and **Rail** jump to points in the current trial.
- **Contact guides** marks each planted pivot and its support normal.
  Teal identifies the left foot and amber the right. The readout shows
  the support of each foot, the balance response, case ownership and
  current grip errors. Try changing **Body detail** during a pause.

At **Crossing**, one foot can stay on the ramp while the other follows
the deck. At **Brake**, watch both grips and the worker's response
to the platform stopping. At **Set down**, advance a frame at a time
to see the case transfer to the deck and continue moving with it.

The [course](../examples/gangway/course.gd) defines the replayable
supports and the task. The [stage](../examples/gangway/stage.gd) draws
the scene and samples the body, supports, case and portrait at one time.
**Copy example** copies a Node3D script for this project with the current
person, trial, deck, load, rail, detail, guides, speed and time. Add a
camera and lighting to the host scene. For a game without the workshop
use the [support API](../addons/bthumanoids/README.md#moving-supports).

## Proportions

Choose **Proportions** in Body motion. Select a trait, read its seeded
value and drag the slider or type a number. **Apply to body** rebuilds
both figures. Use **Reset trait** or **Reset all** to return to the seed.
Cancel discards the pending edits.

Choose **Human** and set **Age** to a value from 6 to 85 years. Read the
nominal height beside the seeded age. Try 6, 9, 13, 15 and 18 on one ID.
One age drives the portrait and the rig. The pelvis choices share one stance
through 13 and diverge gradually through 18. Individual movement
preferences still apply at every age.

To compare walks, pause partway through a step and change **Pelvis**.
Look at the distance between the knees, the angle of the hips and the
slope from the neck to the upper arms. Then try changing **Shoulder
breadth** or **Thigh fullness** within that frame. The [profile guide](../addons/bthumanoids/README.md#physical-profiles)
lists all controls and the units for the resolved measurements.

![Workshop editor for seeded traits](images/proportions.jpg)

## Elbow lab

Both panes use the chosen rig. Opening the scene directly uses the
Balanced reference. Keys 1, 2 and 3 select flexion, a rotating
view with forearm roll, or the elbow angle sampled from the lift.
Drag the scale to set an angle. Tap an arrow to move one degree.
Drag over the arms to orbit. G shows a grid attached to the skin.
Space resumes the sequence. Return to **Body motion** to restore your selection.

![Skinning with and without corrective shapes](images/elbow.jpg)

The procedural patch has 18,000 vertices. Both views share rest geometry,
weights, pose and light. The right side interpolates bind-space offsets at
0°, 30°, 60°, 90° and 120°. Each key redistributes width to conserve the
volume enclosed by the mesh with planar end caps. The test measures
intermediate angles as well. These checks measure geometry on one synthetic
arm. They cannot establish human anatomical accuracy. The lab rebuilds the
surface on the CPU for this diagnostic view.

## Shoulder lab

Both panes use the chosen rig. Press a number to
restart the raise in one of three views.

1. **Lateral raise** shows the front. Watch the top of the shoulder as
   the arm passes horizontal. Both sockets move. Only the right pane
   applies corrective shapes.
2. **Shoulder girdle** shows the underlying motion from behind. The
   left socket stays fixed. On the right, the gold collarbone lifts
   and the teal shoulder blade rotates. The ivory upper arm reaches
   the same angle in both panes.
3. **Rear view** returns to the skin comparison. Follow the ridge of
   the shoulder blade and the fold under the arm.

Drag the scale to inspect an angle or step by one degree with the arrow
keys. Drag across a pane to turn both views. G toggles the skin grid.
Space pauses or resumes playback, S toggles quarter speed and Home
restarts the first view. Select **Body motion** to return to your figure.

![Standard and corrected skin at the top of a shoulder raise](images/shoulder.jpg)

The [shoulder model](../spec/BEHAVIOR.md#workshop-skin-studies) uses one
synthetic patch. Its cut edges can be visible when orbiting. The study
measures how the mesh deforms during a sideways raise. It does not
simulate muscle forces or collisions, and it does not change the
runtime skeleton or robot.

## Reach lab

The same reference shoulder reaches forward to shoulder height, then
sweeps 45° across the chest. Choose a view with the number keys.

1. **Forward and across** compares standard skinning on the left with
   corrective shapes on the right. Watch the ridge above the upper
   arm and the fold along the chest. Both sockets move.
2. **Shoulder blade travel** looks down on the collarbone and shoulder
   blade. The left socket stays fixed. Watch the right elbow travel
   farther forward as the shoulder blade moves around the ribs.
3. **Upper arm twist** holds the elbow straight ahead. The upper arm
   rotates 60° in each direction. Press G to follow the surface grid.

Drag the scale to hold a pose. Its midpoint is straight ahead in the
first two views and zero twist in the third. Use the arrows to step
along the scale. Drag across either view to orbit both cameras. Space
resumes playback, S toggles quarter speed and Home restarts the study.

![Shoulder deformation during a forward reach](images/reach.jpg)

The [reach model](../spec/BEHAVIOR.md#reach-and-twist) isolates the
arm movements on a single right shoulder. The [walk and lift](../spec/BEHAVIOR.md#motion)
use the same collarbone and blade calculation on both sides. The skin
patch and its corrective shapes stay in the lab.

## Hip and knee

Choose an identity, build and pelvis in **Body motion**, then open
**Hip & knee**. The first three views show the selected right leg.
The left pane uses standard skinning and the right applies corrections.
Press a number to restart a view.

1. **Knee during a lift** tracks the kneecap. Scrub to 50% for the
   deepest bend and inspect the crease behind the knee.
2. **Hip during a lift** follows the same squat at the hip. The stripe
   on the fitted shorts follows the surface as it bends.
3. **Walking stride** shows both joints in one continuous patch.
4. **Pelvic proportions** compares the male and female presets for the
   same person and build. The gold line shows the tilt between the hip
   joints. The teal lines follow the knees and ankles. Both figures keep
   the same pace. See [how proportions affect gait](../spec/BEHAVIOR.md#pelvic-proportions-and-gait).

![Knee in the deepest part of the squat](images/knee.jpg)
![Hip during the same squat](images/hip.jpg)
![Pelvis and leg alignment during a stride](images/gait.jpg)

The scale shows progress through one cycle. Drag to pause or tap an
arrow to step by 1/120 of a cycle. Drag over either pane to orbit.
G toggles a grid on the skin. Space resumes, S toggles quarter speed
and Home restarts the first view. The patch has open ends at the waist
and calf. They can come into view while orbiting.

## Wrist and hand

Choose a build in **Body motion** and open **Wrist & hand**. The left
pane shows standard skinning. The right pane applies corrections to
the same pose. Press a number to restart a view.

1. **Wrist flexion** bends the hand in both directions. Scrub to 25%
   or 75% and compare the thickness of the wrist.
2. **Closing the hand** shows the little finger leading the curl.
   The thumb closes from the opposite side. Pause around 70% to see
   the grip before release.
3. **Along the handle** cuts the near end of the bar away. Teal shows
   skin within about 0.4 mm of the full bar. Coral shows skin that
   crosses into the bar. Drag over either pane to inspect both hands
   from the same angle.
4. **Two-handed lift** keeps both hands closed throughout the selected
   body's lift. The guides show how the elbows move around the case.

![Fingers wrapped around the case handle](images/grip.jpg)
![Skin contact viewed along the handle](images/contact.jpg)

Drag the scale to pause. The arrows step by 1/120 of a cycle. G toggles
the grid, S selects quarter speed, Space resumes playback and Home
returns to the wrist. The [hand model](../spec/BEHAVIOR.md#case-grip)
uses separate patches for the palm and digits. You may see seams at
the knuckles and the thumb base or an open edge on the forearm.

## Ankle and foot

Choose a person and build in **Body motion**, then open **Ankle & foot**.
Both panes follow the same walk. The left uses standard skinning and the
right adds corrective shapes. Press a number to replay a view.

1. **Heel to toe** starts just before the heel lands. Follow the marks
   on the ground as the toes settle, the shin moves forward and the
   heel lifts. The camera stays over one footprint.
2. **Push-off** looks across the arch toward the toes. The readout shows
   the angle between the rear foot and the toes. Scrub to about 63% to
   see the deepest bend at the ball.
3. **Sole contact** repeats the first view from below. Teal marks skin
   within about half a millimetre of the floor. Look for the gap under
   the inner arch and the last contact under the big toe.
4. **Walking stride** shows both feet through a full cycle. The darker
   foot is farther away. The three readings give the minimum height of
   the nearer foot's skin at the heel, ball and toes. Teal indicates
   contact within half a millimetre.

![Heel rising over the planted forefoot](images/roll.jpg)
![Underside of the foot with contact highlighted](images/sole.jpg)
![Both feet walking with clearance measurements](images/stride.jpg)

The scale tracks progress through the current view. Drag it to pause or
use the arrows to step by 1/120 of the view. Drag the picture to orbit,
press G for the grid, S for quarter speed and Space to resume. Home
restarts the first view. The [foot study](../spec/BEHAVIOR.md#foot-roll)
measures geometry. The colors do not indicate force or pressure.

## Full body

Choose a person, build and pelvis in **Body motion** and open **Full body**.
The left pane shows standard skinning. The right adds joint corrections
to the same pose. Both use the same [generated head](../spec/BEHAVIOR.md#head-and-neck).
Change **Person ID** or press **Next** in **Body motion** to try another
face. Reopen **Full body** and scroll over the head for a close look.
Change just the build to compare proportions while keeping the face.

Press a number to replay any of the four views.

1. **Walking stride** slows one complete stride to four seconds.
   Look at the arm opposite the landing heel.
2. **Walking pace** follows the selected person's natural tempo.
   The camera moves across the front as the shoulders and pelvis turn.
3. **Case lift** starts in a squat. Follow both hands as the case rises
   from the stand, pauses at waist height and returns.
4. **Lift from behind** shows the shoulder contours, the back of the
   shorts and the creases behind the knees.

![Full stride at heel strike](images/walk-body.jpg)
![Two-handed case lift from the stand](images/lift-body.jpg)

Scroll over a joint in either pane to zoom both views. Drag to orbit.
Drag the scale to pause or use the arrows to step by 1/120 of a view.
Press G for the grid, S for quarter speed and Space to resume. Home
resets the camera and restarts the first stride.

The [joined surface](../spec/BEHAVIOR.md#full-body-surface) runs on
the CPU. Zoom in on a web between two fingers, then rotate the camera to
follow it around the handle. From the side, follow the taper from the
upper calf to the ankle as the heel lifts. The detachable portrait overlaps
the collar. See [cast review](development.md#review-the-cast) for close-ups
of the shoulder, hands and feet through their full range.

## Headwear

Open **Outfits** and select **Headwear**. The camera follows the head.
Choose a hairstyle on the left and a pattern on the right. Choosing a
cut here supplies at least the required length. Use **Head settings**
for precise length and density. Drag to orbit or use **Orbit 45°**.
Zoom with the wheel. Switch **Sections** on to compare amber head rings
with green interior sections. Use **Hide hair** and the layer menu to
isolate the inside and outside of a stack. Close the tab for normal play.

Try **High tail** with **Cap**, then select **Helmet** with **Allow restyle**
off. A refusal leaves the cap in place. Turn restyling on and select
the helmet again. The message explains the lowered tie. Alternatively,
choose an approved second pattern in the lower left menu before trying
the helmet. **None** restores free hair. The neck scarf is independent.

Presets save the requested pattern, restyling permission and ordered
alternatives. Loading reconstructs the fit from the person and haircut.
Conflicting edits leave the current character intact. **Reset all**
returns to the selected recipe. Section lines, temporary hair visibility
and layer isolation are workshop inspection aids.

## Wind

Choose a human, open **Outfits**, pick a coat and set a long cut in
**Headwear**. In **Wind** choose a direction, speed and gust fraction.
Zero degrees blows forward along the route's initial −Z. Ninety blows
right. **Still air** zeros the wind while retaining movement. Switch
**Hair and wind** off to compare the previous drape. **Cloth motion**
separately controls the coat and chest scarf. Use **Orbit 45°**, slow
playback, pause and the main time slider to compare the same turn.

**Contacts** draws body obstacles in green, exposed hair guides in gold
and panel guides in pink. Pick a wrapped scarf to see its separate
tails. Character presets remember the weather, playback position and
speed. The overlay is a temporary inspection aid.

## Hair aging

Open **Head** and choose **Hair aging**. Pigment age and density age
follow **Proportions** until edited. Set either to a fixed age, then
change the person's age to compare. Reset a field to follow the body.
Both ages range from 6 to 85. Childhood beard growth follows Proportions.

Pick a gray pattern or set separate fractions for scalp, beard, mustache
and brow. Set temple, crown and diffuse loss separately. These controls
override the shared Gray amount and Thinning under **Grooming**.
A zero is an explicit choice. A bare fallback keeps the selected cut in
the preset. The application regenerates the head and refits equipment.
Inspect the new fit under [Headwear](#headwear). When comparing two ages,
keep the identity, outfit and controls fixed.

## Life history

Open **Condition → Life history**. Choose an example in each column or
edit the dated JSON keys. Try **Outdoor work** and **Hardship and
recovery** at age 55. Select **Compare both** and **Apply**. Walk or lift
a case, then apply age 70. The two panes use the same person, base
build, clothes, camera and motion phase. Compare the face, neck, waist,
shoulders and carriage. The condition panel shows the primary speed and
task limits. Hover over a limit for details.

Use increasing ages from 6 to 85. Each field carries forward until
changed. Values interpolate between keys and hold at the ends. A single
key gives a constant sample. See the [input ranges](../addons/bthumanoids/README.md#life-history).
Sun and hardship accumulate. Record any past protection in the supplied
exposure. Wearing a wrap today leaves earlier exposure intact.

The condition timeline can set age, weight and training explicitly on
both sides. A keyed age temporarily takes priority over the dialog age.
Task recovery controls exertion in seconds. The recovery field in a life
history can also change complexion over years. To compare fabrics or
builds, turn off **Compare both**. Comparing movement uses the primary
history. **Clear history** keeps the separate condition timeline.

**Save** and **Load** in this dialog use the workshop's own
`user://life-history.json`. Select **Apply** after loading. A
[character preset](#character-presets) stores both paths, the selected
age and comparison option with identity, task time and clothing.
