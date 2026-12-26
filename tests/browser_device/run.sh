#!/bin/bash
# Inside a running emulator: installs test.apk, waits for it, and shows what it said.
app=com.sronefa.browsertest
adb logcat -G 16M
adb install -r "$1" || { sleep 20; adb install -r "$1"; } || exit 1

start() { adb shell monkey -p $app -c android.intent.category.LAUNCHER 1; }

# Runs the test once, and fails if a check did.
try() {
	local gone=0 again=1
	adb shell am force-stop $app
	adb logcat -c
	start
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
			break
		fi
	done
	grep "BROWSER" /tmp/log.txt
	grep -oE "PICTURE .*" /tmp/log.txt
	echo "--- everything else that may matter"
	grep -iE "HouseBrowser|AndroidRuntime|FATAL|SCRIPT ERROR|USER ERROR|chromium|godot|DEBUG  " /tmp/log.txt | grep -vE "PICTURE|BROWSER" | tail -150 | cut -c1-300
	grep -q "BROWSER DONE failed=0" /tmp/log.txt
}

try
result=$?
# In about one start out of eight, WebView 74 on this emulator never shows more than a white or
# frozen page, though the page itself works. It lasts until the app ends; the cause isn't known.
if [ $result != 0 ] && [ "$(adb shell getprop ro.build.version.sdk | tr -d '\r')" = 29 ] && grep -q "BROWSER FAIL its background is green" /tmp/log.txt; then
	echo "THE PICTURE WAS FROZEN. Starting the app a second time."
	try
	result=$?
fi

# The emulator sometimes doesn't stop when it is asked to.
nohup setsid bash -c "sleep 90; pkill -9 -f qemu-system" > /dev/null 2>&1 < /dev/null &
exit $result
