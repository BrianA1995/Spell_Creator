#!/bin/sh
# Runs the automated check in four parts side by side. Usage: GODOT=<path to the console exe> sh game/dev/check.sh
cd "$(dirname "$0")/../.." || exit 1
T=$(mktemp -d)
for i in 0 1 2 3; do timeout 110 "$GODOT" --headless --path . res://game/dev/test.tscn -- $i/4 > "$T/$i" 2>&1 & done; wait
grep -h -A1 -E "ERROR|BROKEN" "$T"/* | grep -vE "^--|resources still in use|resource.cpp" | sort | uniq -c | sort -rn | head -30
grep -h -E "^(builds|done)" "$T"/*
