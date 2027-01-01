# Future work

All five stages of the [evolution design](BTBODIES_EVOLUTION.md) are
implemented. There are no pending proposals from that plan.
See [how BTBodies works](architecture.md) for the current implementation.

## Individual aging, hair and headwear

The proposed [nine-tranche design in BTFaces](https://github.com/btfranklin/btfaces/blob/main/docs/aging-hair-headwear.md)
is the shared implementation and review plan. In a local BTFaces checkout
open `docs/aging-hair-headwear.md`. The workshop supports
[regional aging, facial volume and creases](workshop.md#head-settings).

The field hat uses the portrait's live marker. The workshop saves
[haircut, length and portrait detail](workshop.md#head-settings) with the
character and reports the scalp geometry at the current distance.

[Fitted headwear](workshop.md#headwear) includes hats, wraps and layered equipment.

- In tranche 7, coordinate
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
