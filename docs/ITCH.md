# itch.io page copy: Gateri Lint 1.0.2

**Title:** Gateri Lint for Godot 4

**Short line:** A GDScript linter that flags code that can play out differently on a second run.

**Kind:** Tool (downloadable addon). **Price:** Free. **Licence:** MIT. **Engine:** Godot 4.7.

## Body

Gateri Lint is a GDScript linter for six habits that make a game play out differently the second time. It reads your scripts as text and never runs the game.

### Why we wrote it

We wrote it after an `Array.sort()` on StringNames kept reordering our enemies between runs. Godot sorts StringNames by the address of the interned string, not by their text, so the order depends on what the process happened to load first. Nothing crashed. Saves, replays and tests were just slightly off, and we looked in the wrong places for days.

### What it checks

It prints one line per finding:

```
game/bad_order.gd:6 GL001 ids.sort() orders an Array[StringName] by interned address, not text. Sort by String(x): ...
game/bad_order.gd:11 GL003 randi() draws from the global random stream. Use an owned RandomNumberGenerator seeded from recorded state
scripts/run.sh:3 GL005 headless launch has no --fixed-fps, so physics steps per frame follow the machine's speed. Add --fixed-fps 60 (or --write-movie)
```

The checks are:

- GL001: `sort()` on an array of StringNames, the bug above.
- GL002: `Engine.get_physics_frames()` and the other frame counters in gameplay code. They keep counting from process start and a loaded save can't set them.
- GL003: `randi()`, `randf()` and the other global random calls in gameplay code. One extra roll anywhere shifts every roll after it.
- GL004: a plain `var` or a `static var` in a Resource you save or copy. Godot only keeps `@export` members there, so the plain one is dropped and the static one is shared by every copy.
- GL005: a headless Godot launch with no `--fixed-fps`, in your shell scripts, Taskfiles and CI files.

GL100 works differently. It counts script length, reaches into other objects' private members and untyped declarations, and keeps those numbers in a baseline file. They can go down. If one goes up, the lint fails.

### Using it

To start, copy `addons/gateri_lint/` into your project, make a `GateriLintConfig` resource, list your gameplay folders in it and press Run lint in the dock. In CI it's one command. It exits 1 when it finds something and 0 when it doesn't, and `--report=lint.json` writes the findings as JSON.

```
godot --headless --script res://addons/gateri_lint/cli.gd -- --config=res://lint.tres
```

It ignores comments and strings, so an example in a comment won't trip it. The test script has 166 checks, and one of them runs the lint over its own code.

### What it can't do

It will miss things. It works on one file at a time and doesn't follow values between scripts, so `var e := Engine` hides a frame counter from it, and so does `call("get_physics_frames")`. For GL001 it assumes a Dictionary's `.keys()` are StringNames, so you may have to allow-list a false hit. It doesn't read C#.

A clean run doesn't mean your game is deterministic. It only knows these six patterns.

### What you need

Tested on Godot 4.7.2. Free under the MIT licence, and commercial use is fine.

## Tags

godot, godot4, gdscript, addon, tool, linter, determinism, testing, replay, open-source

## Files

`gateri-godot-lint-1.0.2.zip`: the addon, the licence and the README. Banner: `docs/media/lint-itch-banner_1920x480.png`
(1920x480, made from the repo's own demo capture).
