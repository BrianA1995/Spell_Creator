#!/bin/sh
# Four bots play the whole game side by side, two on each device. Usage: GODOT=<console exe> sh game/dev/bots.sh [difficulty 0-2]
cd "$(dirname "$0")/../.." || exit 1
D=${1:-1}
b() { timeout 100 "$GODOT" --headless --path . res://game/dev/play.tscn -- "$@" $D 2>&1 | grep -A3 -E "RESULT|SCRIPT ERROR" | grep -vE "resource|leaked|cleanup|^--" | sort | uniq -c | head -12; }
b kb fire,water barbarian,mage,companion sword & b pad storm,shadow ranger,mage,companion bow & b pad light,water guardian,rogue,barbarian hammer & b kb shadow,fire ranger,rogue,mage crossbow & wait; echo finished
