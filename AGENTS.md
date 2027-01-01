# Working on BTHumanoids

- Start with the [guide index](docs/README.md) and [generation contract](spec/BEHAVIOR.md).
- Work on main. Keep runtime code and the workshop in GDScript and Godot
  shaders. Keep maintainers' tools and experiments outside the add-on.
- Run `python3 tools/setup.py` once. Preserve existing Seedpath and BTFaces installations.
- Run `python3 tools/check.py` for code, model, workflow and package changes.
  For documentation alone, run `perfect-doc --no-banner check . --offline`.
- Keep the add-on guide self-contained, update the index and behavior
  contract with changes and move implemented ideas out of [future work](docs/future.md).
- Change geometry in its generator. Review actual Godot renders, including
  foot contact, grips and hinge travel. Keep game assets and private
  comparisons outside this repository.
