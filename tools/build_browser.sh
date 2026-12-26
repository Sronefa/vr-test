#!/bin/sh
# Builds addons/house_browser/house_browser.aar: tools/build_browser.sh [ANDROID_JAR GODOT_CLASSES_JAR]
# Without them it takes the newest platform of the Android SDK, and Godot's installed export template.
set -e
cd "$(dirname "$0")/../addons/house_browser"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
if [ $# -eq 0 ]; then
	template=$(ls -d "$HOME"/.local/share/godot/export_templates/*/android_source.zip | sort -V | tail -1)
	unzip -qj "$template" 'libs/debug/godot-lib*.aar' -d "$out"
	unzip -q "$out"/godot-lib*.aar classes.jar -d "$out"
	mv "$out/classes.jar" "$out/godot.jar"
	set -- "$(ls -d "$ANDROID_HOME"/platforms/android-*/android.jar | sort -V | tail -1)" "$out/godot.jar"
fi
mkdir "$out/classes"
javac -Xlint:-options -source 17 -target 17 -cp "$1:$2" -d "$out/classes" java/com/sronefa/browser/*.java
jar --create --file "$out/classes.jar" -C "$out/classes" .
cp AndroidManifest.xml "$out/"
rm -f house_browser.aar
jar --create --no-manifest --file house_browser.aar -C "$out" AndroidManifest.xml -C "$out" classes.jar
