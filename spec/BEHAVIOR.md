# Identity and motion

Pass the same person node to BTBodies and [BTFaces](https://github.com/btfranklin/btfaces).
The workshop uses world `2857927792` and starts at `port/00`. Its Balanced
selection fixes the build. Choose **From seed** for the library default.
A person's identity and explicit build selection together reproduce the body.

The runtime samples the person's `body` child. Separate keys select the
build, femur fraction, pelvis width, arm length, stride, tempo and arm swing.
Each key uses its own stream. Drawing facial traits, sampling a different
person or changing the body form leaves the motion unchanged.
There are six proportional presets. The height and shoulder span fields
are rig dimensions, so a robot antenna can extend beyond the nominal height.

## Motion

A cycle goes from 0 up to 1 and wraps at 1. Walking takes two steps per
cycle. The motion solver places heel, ball and toe relative to a moving
origin. It solves the knee and elbow as two-link chains. Five spine
segments distribute trunk motion. The four-second lift uses an explicit
case path and scale-adjusted grip locations.

The public Node3D faces −Z with +Y up. Internally the motion solver and
piece geometry face +Z. The figure turns 180 degrees about Y to convert
from solver space to body space. For example, a prop beside the body can
use `body.figure.to_global(body.pose.box)` for the case center during a lift.
The case, contact marks and floor belong to the workshop.

The robot measures the hinge plane from each pose. Two fixed-length
pieces slide along the line between their mounting pins. The hoses bend
along prescribed arcs. The simulation does not model hydraulic forces or
cable collisions. Skeletons have simplified extremities and a fixed jaw.
The three forms pool mesh instances and share immutable part geometry.
Each body owns its own pose and playback clock.

See the [workshop](../docs/workshop.md) for the separate human skin study.
