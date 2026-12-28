# Workshop

## Body motion

The two figures in **Compare** share identity, build and phase. Enter a
person ID and press Enter, or click **Next** to advance through port IDs.
The six named builds fix proportions while allowing seeded variation.
Use **From seed** to generate the build too. Change forms at any time.

- Drag horizontally to orbit. Scroll to zoom. Home resets the view.
- Press Space to pause or resume and S to toggle quarter speed.
- Drag the slider or tap an arrow key to pause and inspect a pose.
- Choose **Lift case** to inspect hand contact and knee flexion.
- **Copy example** copies statements to paste inside a Node3D method.
  They recreate the identity, body selection and motion. Supply a camera,
  lighting, world translation and any case or floor in your scene.

![Skeleton and robot lifting matching cases](images/lift.jpg)

## Elbow lab

The lab uses the same balanced reference arm for both sides, independently
of the workshop selection. Keys 1, 2 and 3 select flexion, a rotating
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
surface on the CPU, so it stays outside the runtime package.
