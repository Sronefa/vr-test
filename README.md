# VR test

A small VR test game for the Pico 4, made with Godot 4.8. It runs on the headset alone.

## Install

1. Open the latest green run under **Actions** and download `shrunk-pico4`. Unzip it to get `shrunk.apk`.
2. Copy `shrunk.apk` to the headset over USB.
3. In the headset, open **File Manager**, then **APKs**, and choose it to install.

## Tests

```
godot --headless --import
godot --headless --path . --fixed-fps 72 -s tests/run_tests.gd
```

## Credits

The character models were changed to run on the headset (converted, simplified and re-textured). The originals are by:

- Kafka and Citlali: HairyHarzoo, [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) (credit the creator, no commercial use)
- Evelyn: Aequdsama, public domain
