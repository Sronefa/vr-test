#!/bin/bash
# Inside a running emulator: installs test.apk, waits for it, and shows what it said.
app=com.sronefa.browsertest
adb logcat -G 16M
adb install -r "$1" || { sleep 20; adb install -r "$1"; } || exit 1
adb logcat -c
adb shell monkey -p $app -c android.intent.category.LAUNCHER 1
gone=0
for i in $(seq 400); do
	sleep 2
	adb logcat -d > /tmp/log.txt
	grep -q "BROWSER DONE" /tmp/log.txt && break
	if adb shell pidof $app > /dev/null; then gone=0; else gone=$((gone + 1)); fi
	[ $gone -gt 5 ] && echo "The app is gone." && break
done
grep "BROWSER" /tmp/log.txt
grep -oE "PICTURE .*" /tmp/log.txt
echo "--- everything else that may matter"
grep -iE "HouseBrowser|AndroidRuntime|FATAL|SCRIPT ERROR|USER ERROR|chromium|godot|DEBUG  " /tmp/log.txt | grep -vE "PICTURE|BROWSER" | tail -150 | cut -c1-300
grep -q "BROWSER DONE failed=0" /tmp/log.txt
