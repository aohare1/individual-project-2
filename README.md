# Individual Project #2 — 3D Pool (Godot 4.7)

Pool simulation using the provided Blender models as `RigidBody3D` objects.
**Setup is in the editor scenes**, not created by scripts at runtime.

## Layout

| Path | Role |
|------|------|
| `scenes/main.tscn` | Main: camera, lights, table, cue, balls, pockets, UI |
| `scenes/table.tscn` | Table `RigidBody3D` + trimesh + solid bed/cushions |
| `scenes/cue.tscn` | Cue + trimesh + tip sphere |
| `scenes/balls/*_ball.tscn` | Object balls (sphere collision) |
| `scenes/cue_ball.tscn` | White cue ball |
| `scripts/main.gd` | Pockets + cue-ball respawn + charge label only |
| `scripts/cue_controller.gd` | WASD / arrows / Space strike |
| `physics/*.tres` | Physics materials |

## Controls

| Input | Action |
|--------|--------|
| **WASD** | Move cue |
| **Arrows** | Aim |
| **Space** hold/release | Charge and strike |

## Run

Open in **Godot 4.7** → press **F5**.
