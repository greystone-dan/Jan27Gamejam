# Working in this repository

- Godot 4.8 standard, GDScript. Commit straight to `main`, and check that the game runs first. Each push that changes the game rebuilds the browser version.
- Public assets and code from online are welcome. Log each one in the "Asset and code log" in `docs/JAM_RULES.md`, in the same commit that adds it, and follow the license guidance there. Nothing goes in without a known license.
- Log each new AI tool in the "AI tool log" in the same file.
- Check `docs/JAM_RULES.md` before changing scope, builds or anything for submission.
- Keep `docs/DEVLOG.md` current: when you finish a piece of work, add a short bullet or two under today's date in the same push. Keep it light, with no commit-by-commit detail.
- This game is separate from all earlier work. Never look at, list or reuse the owner's other projects or Godot files. On their computer, work only inside this repository's own new folder.
- Before pushing game code, run `tools/check.sh` (or `tools/check.sh <project folder>`) and look at a screenshot from `tools/shot.sh`; its usage is at the top of the script. Godot can exit cleanly after an error, so "it ran" is not enough.
- Film clips on the owner's PC, not in the cloud: `tools/film/branch.ps1` (steps at its top) films any pushed branch on its graphics card, on a hidden desktop. Never open a normal window there. `tools/film.sh` is the slow cloud fallback.
