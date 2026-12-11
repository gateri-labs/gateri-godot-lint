# Godot Asset Library submission: Gateri Lint

Fill the form at https://godotengine.org/asset-library/asset/submit (login required). Every field below is final except the release tag.
Tag `v1.0.2` is the release. Paste the full hash of the release tag into the commit field below when the public repository is cut.

| Field | Value |
|---|---|
| Asset name | Gateri Lint |
| Category | Tools (under Addons) |
| Godot version | 4.7 |
| Version string | 1.0.2 |
| Repository host | GitHub |
| Repository URL | https://github.com/gateri-labs/gateri-godot-lint |
| Issues URL | https://github.com/gateri-labs/gateri-godot-lint/issues |
| Download provider | GitHub (default) |
| Download commit | full hash of the release tag, filled in when the tag is cut |
| License | MIT |
| Icon URL | https://raw.githubusercontent.com/gateri-labs/gateri-godot-lint/v1.0.2/asset-store/icon.png |

The icon is 256 x 256 PNG, square. The form needs the repository to be public so the raw URLs and the download resolve.

## Description

Gateri Lint is a GDScript linter for habits that make a game play out differently the second time. It reads your scripts as text and never runs them. Each finding has the line, the reason and the fix.

It looks for sorted StringNames, engine frame counters and the global random generator in gameplay code, Resource members that a save drops, and headless launches without --fixed-fps. A separate check keeps script length, private reaches and untyped code from going up.

Run it from the editor dock or headless in CI. It works on one file at a time, so it can miss a pattern hidden behind an alias. A clean run doesn't prove your game is deterministic. Free, MIT licence.

## Previews

| # | Type | Caption | Link | Thumbnail |
|---|---|---|---|---|
| 1 | image | The Lint dock listing a finding for each risky line in the demo | https://raw.githubusercontent.com/gateri-labs/gateri-godot-lint/v1.0.2/asset-store/screenshots/01-lint-dock.png | same URL (the form accepts it as the thumbnail) |

## What the download holds

`git archive` of the commit is the download. `.gitattributes` export-ignores everything except addons/gateri_lint/, `LICENSE` and `README.md`.
Check it before submitting: `git archive --format=zip v1.0.2 -o /tmp/gateri-godot-lint.zip && unzip -l /tmp/gateri-godot-lint.zip`.
The `asset-store/` folder holds the icon and screenshots. An empty `.gdignore` stops Godot importing it, and `export-ignore` keeps it out of the download.

## Submit steps

1. Make the repository public and push the release tag `v1.0.2`.
2. Open the form above, sign in, and copy each field from this file.
3. Replace `v1.0.2` in the icon and preview links, and paste the full commit hash.
4. Submit. A moderator reviews it, and rejects an asset that doesn't run on Godot 4.7. An accepted asset isn't updated automatically. For a new version, edit the asset and change the version string and the commit hash.

