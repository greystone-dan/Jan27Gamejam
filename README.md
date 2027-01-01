# Jan27 Game Jam

Our entry for the January 2027 game jam. The name is a placeholder until the game has one.

## Open it

1. Download [Godot 4.8](https://godotengine.org/download/archive/4.8-stable/), the standard version (not .NET).
2. Clone this repository.
3. In Godot, choose **Import** and pick `project.godot`.

## Folders

| Folder | Holds |
|---|---|
| `scenes/` | Scenes (`.tscn`). `main.tscn` is what runs first |
| `scripts/` | GDScript files |
| `assets/` | `art/`, `audio/` and `fonts/` |
| `tools/sketchpad/` | Drawing program for concept art. Open `index.html` in a browser |
| `docs/` | Notes and the jam rules. Godot ignores this folder |
| `builds/` | Exported builds, on your computer only. Git ignores this folder |

## Play it in a browser

Every push to `main` that changes the game rebuilds https://greystone-dan.github.io/Jan27Gamejam/. It takes a few minutes to update.

## Jam rules

[docs/JAM_RULES.md](docs/JAM_RULES.md) has the rules, deadlines and submission checklist. When you add an asset, add-on or AI tool, log it there in the same commit.

[docs/DEVLOG.md](docs/DEVLOG.md) tracks our progress day by day.

The impact lab in `fxlab/` (shooting effects) is a separate Godot project: import `fxlab/project.godot` and press F5.

The rope sandbox in `sandbox/` is a separate Godot project: import `sandbox/project.godot` to open it.
