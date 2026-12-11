#!/usr/bin/env bash
# Demo: the first launch is refused, the second is pinned.
godot --headless --script res://tests/run.gd
godot --headless --fixed-fps 60 --script res://tests/run.gd
