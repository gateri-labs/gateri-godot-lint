# Changelog

The project follows semantic versioning.

## 1.0.2

- README and store text rewritten in plainer language. The plugin description now says what it is. No code change.

## 1.0.1

- Fixed: `scripts/smoke.sh` now creates `tmp/` on a fresh clone.
- Removed a dead website link from the README.

## 1.0.0

First public release. The rules, the config fields, the command line options and the exit codes (0 clean, 1 findings,
2 usage or config error) are now stable. A change that breaks them will bump the major version.

- Added `scripts/smoke.sh`, a one-command check that runs the tests, the self-lint and the demo.
- Release zip now holds only the addon, the licence and the README.

## 0.1.0

First release.

- Rules GL001 (StringName ordering), GL002 (engine frame counter in gameplay code), GL003 (global random stream in gameplay
  code), GL004 (static or unexported members in a state Resource) and GL005 (headless launch without `--fixed-fps`).
- GL100, the code-shape ratchet. It counts lines, private reaches and untyped declarations against a baseline that only
  goes down. `--refresh` creates or lowers the baseline and refuses to raise it.
- A typed `GateriLintConfig` resource, a headless CLI with exit codes 0, 1 and 2 and a JSON report, and an optional editor dock.
- A headless test suite, a self-lint, and a small demo.
