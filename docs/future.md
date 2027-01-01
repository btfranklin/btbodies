# Future work

All five stages of the [evolution design](BTBODIES_EVOLUTION.md) are
implemented. There are no pending proposals from that plan.
See [how BTBodies works](architecture.md) for the current implementation.

## Individual aging, hair and headwear

The proposed [nine-tranche design in BTFaces](https://github.com/btfranklin/btfaces/blob/main/docs/aging-hair-headwear.md)
is the shared implementation and review plan. In a local BTFaces checkout
open `docs/aging-hair-headwear.md`. The workshop supports
[regional aging and facial volume](workshop.md#head-settings).

- In tranche 3, check expression wrinkles in the full-body preview.
- In tranches 4–5, consume the generated head markers and fitting profile,
  preserve [custom heads](../spec/BEHAVIOR.md#head-and-neck) and review
  hair at different distances.
- In tranches 6–7, build headwear, fit it around hair and coordinate
  movement, collisions and wind with [clothing](../spec/BEHAVIOR.md#clothing-and-equipment).
- In tranches 8–9, refit equipment as hair ages and share optional life
  history with [physical condition](../spec/BEHAVIOR.md#physical-condition).

Keep saved choices in [character presets](workshop.md#character-presets)
and verify [workshop setup](development.md#btfaces-and-the-workshop) after
each BTFaces change. The runtime continues to work without BTFaces.

## Maintaining proposals

When a capability ships, document its behavior and limits in the
[generation contract](../spec/BEHAVIOR.md), update the relevant guides and
[index](README.md), then remove its entry here. Keep the plan as the record
of the original intent and acceptance criteria.
