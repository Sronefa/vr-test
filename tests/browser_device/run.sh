#!/bin/bash
# Inside a running emulator: installs test.apk, waits for it, and shows what it said.
app=com.sronefa.browsertest
adb logcat -G 16M
adb install -r "$1" || { sleep 20; adb install -r "$1"; } || exit 1
adb logcat -c
start() { adb shell monkey -p $app -c android.intent.category.LAUNCHER 1; }
start
gone=0
again=1
for i in $(seq 400); do
	sleep 2
	adb logcat -d > /tmp/log.txt
	grep -q "BROWSER DONE" /tmp/log.txt && break
	if adb shell pidof $app > /dev/null; then gone=0; else gone=$((gone + 1)); fi
	# A system that has just started may restart the app's window, which ends Godot.
	if [ $gone -gt 5 ] && [ $again = 1 ] && ! grep -q "BROWSER" /tmp/log.txt; then
		echo "The app was gone before it began, once more."
		again=0
		gone=0
		start
	fi
	if [ $gone -gt 5 ]; then
		echo "The app is gone."
		adb shell dumpsys activity exit-info $app | head -40
		adb logcat -d -b crash | tail -80
		pid=$(grep "BROWSER" /tmp/log.txt | tail -1 | awk '{print $3}')
		grep -nE "lowmemorykiller|lmkd|libc    :|DEBUG   :|tombstone|Process $pid| $pid " /tmp/log.txt | grep -v "PICTURE" | tail -60 | cut -c1-300
		break
	fi
done
grep "BROWSER" /tmp/log.txt
grep -oE "PICTURE .*" /tmp/log.txt
echo "--- everything else that may matter"
grep -iE "HouseBrowser|AndroidRuntime|FATAL|SCRIPT ERROR|USER ERROR|chromium|godot|cr_|EGL|OpenGLRenderer|GLConsumer|VirtualDisplay|DEBUG  " /tmp/log.txt | grep -vE "PICTURE|BROWSER" > /tmp/rest.txt
head -120 /tmp/rest.txt | cut -c1-300
echo ...
tail -150 /tmp/rest.txt | cut -c1-300
# The emulator sometimes doesn't stop when it is asked to.
nohup setsid bash -c "sleep 90; pkill -9 -f qemu-system" > /dev/null 2>&1 < /dev/null &
grep -q "BROWSER DONE failed=0" /tmp/log.txt
