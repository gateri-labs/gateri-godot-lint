# The rules, in detail

Each rule has a stable id and a message that names the fix. The engine facts come from the Godot 4.7.2 source, with
paths relative to its root. For the short version, see the [README](../README.md).

Every rule works on the text of your scripts. Comments and string contents are blanked first, so a rule never fires on
prose or a quoted example. Each rule lists what it can miss, and the tests cover those cases.

## GL001 StringName ordering

`Array.sort()`, or `sort_custom` with no text key, on StringNames.
Fix: sort by `String(x)`: `ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))`.

Engine fact: `StringName::operator<` compares the interned data pointers (`core/string/string_name.h`, `operator<`),
the variant `<` for two StringNames uses it (`core/variant/variant_op.cpp`, `OperatorEvaluatorLess<StringName, StringName>`),
and `Array.sort()` orders with `Variant::OP_LESS` (`core/variant/array.cpp`, `_ArrayVariantSort`). The order is the order the
process interned the names in, so a cold start, a chained run and a load-order change can each order the same ids differently.

Fires on `X.sort()` where `X` is declared `Array[StringName]` (local, parameter or member), is filled with StringName literals
(`append(&"a")`, `StringName(...)`, an array literal of them), or holds a Dictionary's `.keys()`. The last one is a guess, so allow-list a
dictionary whose keys are not StringNames. A `PackedStringArray(...keys())` is not flagged. Also fires on a `sort_custom`
whose comparator takes StringName parameters, or sorts a known StringName array, and compares the two parameters directly
(`a < b`) with no `String(...)`, `str(...)` or `casecmp_to` call. A comparator that orders values looked up by name
(`t[a] < t[b]`) is not flagged. The comparator may be an inline lambda or a named function in the same file.

Can miss: a StringName array returned by a function or read from another script, a comparator passed as a Callable value, and
a receiver reached through an alias.

## GL002 Engine frame counter in gameplay code

`Engine.get_physics_frames()`, `get_process_frames()` or `get_frames_drawn()` under `gameplay_dirs`.
Fix: own a tick and advance it on the physics step, so a restore, a re-step or a replay can set it.

Engine fact: `get_physics_frames()` reads the process counter `_physics_frames` (`core/config/engine.h`), incremented at the top
of each physics step in `main/main.cpp` (`Main::iteration`) and never reset or settable. The other two count rendered frames,
which also depend on the machine. A gameplay clock built on them cannot be restored or replayed, and differs between a run that
began with the process and one that began mid-process.

Can miss: the singleton read through an alias (`var e := Engine`) and a call made through `call("get_physics_frames")`.

## GL003 Global random stream in gameplay code

`randi`, `randf`, `randf_range`, `randi_range`, `randfn`, `randomize` and `seed`, called with no receiver (or on
`@GlobalScope`), under `gameplay_dirs`. A method of the same name on another object (`rng.randi()`) is fine, as is declaring
one. Fix: an owned `RandomNumberGenerator`, seeded from recorded state.

Engine fact: all of those functions use one process-wide generator, `default_rand` in `core/math/math_funcs.cpp`. Every caller
draws from the same stream, so one added or reordered draw shifts every later one, and `randomize()` reseeds it from the wall
clock and the tick counter (`core/math/random_pcg.cpp`, `RandomPCG::randomize`).

## GL004 State Resource members

In a script declared a state Resource, a top-level `static var`, or a top-level `var` with no `@export*` annotation.
Declare a state Resource in `state_resource_paths`, or with a doc line starting `## State` on a script whose `extends` names a
class ending in `Resource`. `@export_group`, `@export_subgroup` and `@export_category` do not count as exports. An annotation on
the line above the `var` counts. Fix: export the member, or move it out of the state.

Engine fact: `Resource.duplicate()` copies only properties with `PROPERTY_USAGE_STORAGE` (`core/io/resource.cpp`,
`Resource::_duplicate`), and the text and binary resource savers write the same set. `@export` is what gives a GDScript member
that usage, so an unexported member is silently dropped on a copy or a save. A `static var` is stored on the script itself
(`modules/gdscript/gdscript.h`, `static_variables`), shared by every instance for the life of the process, so it leaks between
runs and survives a restore.

Can miss: members of inner classes, and a state Resource that gets its marker only through inheritance.

## GL005 Headless launch without `--fixed-fps`

In each file matching `launch_globs` (shell, Taskfile, CI YAML, `.cfg`), a command that runs a script or scene headless
(`--headless`, `--display-driver headless`, or a shell array defined with `--headless` and expanded as `${name[@]}`) with
neither `--fixed-fps`, `--write-movie` nor a token from `fixed_fps_aliases`. Imports, editor runs, exports, conversions and
syntax checks step no gameplay and are skipped. A command is a line plus its backslash continuations and option-only lines,
and is reported at its first line. Fix: add `--fixed-fps 60`.

Engine fact: with no fixed rate the main loop advances by measured wall-clock time (`main/main_timer_sync.cpp`,
`advance_checked`), so how many physics steps run between two rendered frames depends on how busy the machine is.
`--fixed-fps` replaces the process step with `1 / fps` (`main/main.cpp`, option parsing). `--write-movie` forces 60 when no rate
is given, so it counts as pinned.

Can miss: a launch built from a variable the lint cannot see into (add the variable to `fixed_fps_aliases` if it carries the
flag), and a command split over lines in any other way.

## GL100 Code-shape ratchet

Per script under `ratchet_dirs`, three counts against a baseline JSON that may only go down:

- `lines`: raw line count. A script may have up to the larger of its baseline and `line_cap` (default 600), so a short script can
  grow to the cap and a longer one never grows. A script the baseline does not list starts at the cap.
- `private_reaches`: `receiver._member` on any receiver but `self` and `super`, outside comments and strings, excluding engine
  virtuals. Fix: call a public method or read a published value.
- `untyped`: a `var` or `const` with neither `: type` nor `:=`, a named-function parameter with no type, and a named function
  with no `->`. Lambdas are not counted.

`--refresh` seeds the baseline from the tree when none exists. Otherwise it writes the smaller of the tree and the baseline for
every count, drops deleted files, adds new scripts that are within the limits, and refuses (exit 1, nothing written) when any
number would rise or a new script arrives with debt. Reduce first, then refresh. A GL100 `allow` entry skips a file.

This rule is a policy, so it has no engine fact. Can miss: a reach written as `get("_x")`, and a
declaration whose colon is on a later line.
