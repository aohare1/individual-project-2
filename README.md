# Individual Project #2 — 3D Pool (Godot 4.7)

Pool/billiards simulation using the provided Blender models as `RigidBody3D` objects.

## Controls

| Input | Action |
|--------|--------|
| **W A S D** | Move the cue around the table (hover height fixed) |
| **Arrow keys** | Change cue aim angle |
| **Space** (hold) | Charge strike force (capped at a realistic max) |
| **Space** (release) | Cue moves forward with charged force; physics handles the rest |

## Assignment features

- Balls: `RigidBody3D` + **spherical** collision shapes, mass **160–170 g**
- Cue: `RigidBody3D` + **trimesh** collision, mass **510–595 g**
- Table: `RigidBody3D` (static/frozen) + **trimesh** collision
- Physics materials on table, cue, and balls
- Pocket `Area3D`s remove balls; **cue ball is recreated** if pocketed

## Run

Open the project in **Godot 4.7** and press **F5**, or:

```text
Godot_v4.7-stable_win64_console.exe --path "path/to/individual-project-#2"
```

## Screen capture

Record gameplay (Windows Game Bar: `Win + G`, or OBS) showing cue movement, a charged shot, ball physics, and a ball falling into a pocket.
