#!/bin/sh
# Every spell aimed at enemies with a real cursor, in eight parts side by side: how often it lands. GODOT=<console exe> sh game/dev/aim.sh
cd "$(dirname "$0")/../.." || exit 1
"$GODOT" --headless --path . res://game/dev/test.tscn -- scripts 2>&1 | grep -E "SCRIPT ERROR|BROKEN" && exit 1
T=$(mktemp -d); for i in 0 1 2 3 4 5 6 7; do timeout 110 "$GODOT" --headless --path . res://game/dev/aim.tscn -- $i/8 > "$T/$i" 2>&1 & done; wait
grep -h -A2 "SCRIPT ERROR" "$T"/* | sort | uniq -c | head; grep -h -E "MISS|AIM" "$T"/* | sort; grep -h TALLY "$T"/* | sed 's/TALLY //' | python -I -c "
import sys,json,collections
t=collections.Counter();n=collections.Counter()
for l in sys.stdin:
  for k,(a,b) in json.loads(l).items(): t[k]+=a;n[k]+=b
for k in sorted(n): print('%-14s %3d of %3d'%(k,t[k],n[k]))
print('ALL %d of %d = %d%%'%(sum(t.values()),sum(n.values()),100*sum(t.values())/sum(n.values())))"
