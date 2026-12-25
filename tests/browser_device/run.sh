#!/bin/bash
# Inside a running emulator: installs test.apk, waits for it, and shows what it said.
adb install -r "$1"
adb logcat -c
adb logcat -G 16M
adb shell am start -n com.sronefa.browsertest/com.godot.game.GodotAppLauncher || adb shell monkey -p com.sronefa.browsertest 1
for i in $(seq 150); do
	sleep 2
	adb logcat -d > /tmp/log.txt
	grep -q "BROWSER DONE" /tmp/log.txt && break
done
grep -E "BROWSER|PICTURE" /tmp/log.txt | grep -v PICTURE
grep -oE "PICTURE .*" /tmp/log.txt
echo "--- everything else that may matter"
grep -iE "HouseBrowser|AndroidRuntime|FATAL|SCRIPT ERROR|USER ERROR|chromium|godot" /tmp/log.txt | grep -vE "PICTURE|BROWSER" | tail -80 | cut -c1-300
grep -q "BROWSER DONE failed=0" /tmp/log.txt
