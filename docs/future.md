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

[Wind](workshop.md#wind) moves hair and fabric against the posed body.

The [hair aging controls](workshop.md#hair-aging) support separate clocks
and regenerate headwear fit. In tranche 9 share optional life
history with [physical condition](../spec/BEHAVIOR.md#physical-condition).

Keep saved choices in [character presets](workshop.md#character-presets)
and verify [workshop setup](development.md#btfaces-and-the-workshop) after
each BTFaces change. The runtime continues to work without BTFaces.

## Maintaining proposals

When a capability ships, document its behavior and limits in the
[generation contract](../spec/BEHAVIOR.md), update the relevant guides and
[index](README.md), then remove its entry here. Keep the plan as the record
of the original intent and acceptance criteria.
