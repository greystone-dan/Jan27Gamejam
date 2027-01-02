# The lab's asset shelf

Anything put in this folder shows up in the sandbox's asset yard, with its name, the next time the game starts.

- A model or scene: `.glb`, `.gltf`, `.tscn` or `.scn`. It is stood on the floor at its own zero and made as solid as its meshes' bounding box.
- A kit script like `scripts/concrete.gd`: `const KINDS := {name: description}` and `static func piece(kind, parent, at: Vector3, turn: float, options: Dictionary) -> Node3D`. A `size` meta (Vector2) on the node sets its solid footprint.

New kinds added to `scripts/concrete.gd` show up by themselves.

Each piece gets a 5.8 x 6 m plot. The hall grows southward to fit.
