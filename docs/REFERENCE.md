# Reference

The command line, the exit codes and every configuration field. For the short version, see the [README](../README.md).

## The command line

```
godot --headless --script res://addons/gateri_lint/cli.gd -- --config=res://lint.tres
```

| Option | Meaning |
|---|---|
| `--config=PATH` | The `GateriLintConfig` `.tres` to use. Required. |
| `--root=DIR` | Lint this directory instead of the config's `project_root`. |
| `--baseline=PATH` | Use this ratchet baseline instead of the config's. |
| `--only=GL001,GL002` | Run just these rules. |
| `--report=PATH` | Also write a JSON report: `version`, `files_scanned`, `counts` per rule, `findings`, `errors`, `notes`. |
| `--refresh` | Rewrite the ratchet baseline (see GL100). Refuses when any number would rise. |

Findings print one per line on stdout as `path:line rule message`, paths relative to the root. A summary goes to stderr.

| Exit code | Meaning |
|---|---|
| 0 | clean |
| 1 | findings, or a refused `--refresh` |
| 2 | bad config, bad arguments, an unusable or missing baseline, or an unwritable report |

`scripts/run-tests.sh` and `scripts/lint-self.sh` wrap the two commands this repository uses. Set `GODOT` to the engine
binary. Pass `--fixed-fps 60` to your own headless launches (rule GL005).

## Configuration

A `GateriLintConfig` resource, saved as a `.tres`. `lint.tres` lints this addon and `demo/lint.tres` lints the demo.
Every directory and path is relative to `project_root`, with forward slashes and no `res://` prefix.

| Field | Meaning |
|---|---|
| `project_root` | `res://`, or an absolute directory to lint another project (read only). |
| `source_dirs` | Directories GL001 and GL004 scan. Empty means the whole root. |
| `exclude_dirs` | Skipped by every rule. Default `tmp`. |
| `gameplay_dirs` | Where GL002 and GL003 apply. Empty turns both off (a note says so). |
| `state_resource_paths` | Scripts GL004 treats as state Resources, besides a `## State` doc line. |
| `launch_globs` | Files GL005 reads, as globs (`*` matches any run of characters, `/` included). |
| `fixed_fps_aliases` | Names that stand for `--fixed-fps` in a launch, such as a shell array `GODOT_CADENCE`. |
| `ratchet_dirs`, `ratchet_baseline_path`, `line_cap` | The GL100 ratchet. No baseline path, or no directories, turns it off. |
| `disabled_rules` | Rule ids that do not run. |
| `allow` | Reviewed exceptions: rule id to an array of entries. |

An `allow` entry is a relative path, a directory ending in `/`, or `path:name` where `name` is the finding's variable,
member or function (GL001, GL002, GL003, GL004) or a line number (any rule). A `.tres` has no comments, so record why an entry
exists in your review.
