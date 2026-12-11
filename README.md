![Gateri Lint: Gateri tools for Godot 4](docs/media/banner.png)

# Gateri Lint for Godot 4

[itch.io](https://ITCH_USER.itch.io/gateri-lint) · [Godot Asset Library](https://godotengine.org/asset-library/asset/ASSET_LIBRARY_ID_LINT) · [Docs](docs/) · [Issues](https://github.com/gateri-labs/gateri-godot-lint/issues) · MIT licence

**A GDScript linter that flags code that can play out differently on a second run.**

It reads your scripts as text and never runs the game. For each finding you get the file and line, a sentence on why it's a problem and the fix.

We wrote it after losing days to this kind of bug in our own game. The first one was an `Array.sort()` on StringNames. Godot sorts those by the address of the interned string, not by their text, so the order depends on what the process loaded first.

Nothing crashed. Saves, replays and tests were slightly off, and we kept looking in the wrong places.

![The Godot editor with the demo script bad_order.gd open, showing ids.sort() on line 6, randi() on line 11 and Engine.get_physics_frames() on line 15, and the Lint dock beside it listing a finding for each of those lines](docs/media/lint-dock.png)

*The Lint dock in the editor, run on the included demo.*

It's free, MIT licensed and written in GDScript. It needs nothing but Godot.

## What it looks for

- GL001: `sort()` on an array of StringNames, the bug above. Sort by `String(x)` instead.
- GL002: `Engine.get_physics_frames()` and the other frame counters in gameplay code. They count from when the process started and a loaded save can't set them, so a restored run reads a different number. Keep your own tick counter.
- GL003: `randi()`, `randf()` and the rest of the global random calls in gameplay code. They share one generator, and one extra roll anywhere shifts every roll after it. Give each system its own seeded `RandomNumberGenerator`.
- GL004: a plain `var` or a `static var` in a Resource you save or copy. Godot only keeps `@export` members there, so the plain one is dropped and the static one is shared by every copy.
- GL005: a headless Godot launch with no `--fixed-fps`, in shell scripts, Taskfiles and CI files. Without it, how many physics steps run depends on how busy the machine is. Add `--fixed-fps 60`.

GL100 works differently. It counts script length, reaches into other objects' private members and untyped declarations, and keeps them in a baseline file. They can go down. If one goes up, the lint fails.

To clear it, reduce the number, then lower the baseline.

Each rule is written up in [docs/RULES.md](docs/RULES.md), with the line of Godot source behind it and a list of what it can miss.

## How it works

It reads one script at a time as text. It blanks out comments and strings first, so an example in a comment doesn't count. That also means it never has to load your game, and you can point it at any project.

There are 166 checks in the test script. One of them runs the lint over its own code.

## What it can't do

It doesn't watch your game run. It doesn't follow values between scripts, so `var e := Engine` hides a frame counter from it, and so does `call("get_physics_frames")`. For GL001 it assumes a Dictionary's `.keys()` are StringNames, so you may have to allow-list a false hit. It doesn't read C#.

It only knows the six patterns above. A game can drift in other ways, so a clean run doesn't prove yours is deterministic.

## Get started

1. Get the add-on: search **Gateri Lint** in the editor's AssetLib tab, or download the zip from itch.io, or clone this repository. Copy `addons/gateri_lint/` into your project's `addons/` folder.
2. Create a config: in the FileSystem dock, right-click, choose **New Resource**, pick `GateriLintConfig` and save it
   as `lint.tres`. In the inspector, set Gameplay Dirs to the folders that hold your gameplay code (for example
   `game`) and Launch Globs to the scripts that start Godot from the command line (for example `scripts/*.sh`).
   `demo/lint.tres` is a working example.
3. Turn on Gateri Lint under Project Settings, Plugins, open the Lint dock and press Run lint. Or run it from a
   terminal:

   ```
   godot --headless --script res://addons/gateri_lint/cli.gd -- --config=res://lint.tres
   ```

It prints one line per finding:

![The lint run in a terminal on the demo project, printing one line per finding and ending with 6 finding(s) in 4 file(s)](docs/media/cli-output.png)

## Use it in CI

The command exits 0 when your code is clean and 1 when it finds something, so it fails a CI step on its own. Add `--report=lint.json` to save the findings as JSON. If your project already has some of these patterns, list the ones you've reviewed in the config's `allow` field and fix the rest over time. Every option, exit code and config field is in [docs/REFERENCE.md](docs/REFERENCE.md).

## Try the demo and the tests

```
godot --headless --script res://addons/gateri_lint/cli.gd -- --config=res://demo/lint.tres
godot --headless --script res://tests/run.gd
```

Or run the tests, the self-lint and the demo together with `bash scripts/smoke.sh`. Set `GODOT` to your engine binary first.

`demo/game/good.gd` does the same jobs as the flagged scripts without the bugs, for comparison. The demo uses
no third-party assets.

## Status and licence

Version 1.0.2, tested on Godot 4.7.2. Rules, config fields, options and exit codes are stable. The
[changelog](CHANGELOG.md) will say when anything changes. Found a bug or want a new rule? Open an issue on GitHub.

MIT licence, in `LICENSE`. Commercial use is fine. Made by Gateri.
