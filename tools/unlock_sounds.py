"""Unpacks the recorded sounds from sounds/recorded.bin to recorded/, and the voices from
sounds/voices.bin to voices/. Git ignores both.

    pip install soundfile
    SOUNDS_KEY=... python3 tools/unlock_sounds.py

Without the key nothing happens, and the game plays the sounds in sounds/.
"""
import io, os, shutil, subprocess, sys, tarfile

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def opened(name):
    out = subprocess.run(["openssl", "enc", "-d", "-aes-256-cbc", "-pbkdf2", "-pass", "env:SOUNDS_KEY",
        "-in", os.path.join(HERE, "sounds", name)], capture_output=True)
    try:
        tar = tarfile.open(fileobj=io.BytesIO(out.stdout))
    except tarfile.TarError:
        tar = None
    if out.returncode or tar is None:
        sys.exit("::error::SOUNDS_KEY is not the key that these sounds were locked with.")
    return tar


def empty(name):
    to = os.path.join(HERE, name)
    shutil.rmtree(to, ignore_errors=True)
    os.makedirs(to)
    return to


def main():
    if not os.environ.get("SOUNDS_KEY", "").strip():
        print("::warning::No SOUNDS_KEY, so this build has the old sounds and no voices.")
        return
    import soundfile as sf
    os.environ["SOUNDS_KEY"] = os.environ["SOUNDS_KEY"].strip()
    sounds, voices = opened("recorded.bin"), opened("voices.bin")
    to = empty("recorded")
    count = 0
    for one in sounds:
        x, rate = sf.read(io.BytesIO(sounds.extractfile(one).read()))
        sf.write(os.path.join(to, os.path.basename(one.name)[:-4] + ".wav"), x, rate, subtype="PCM_16")
        count += 1
    print("%d recorded sounds unpacked" % count)
    to = empty("voices")
    count = 0
    for one in voices:
        with open(os.path.join(to, os.path.basename(one.name)), "wb") as f:
            f.write(voices.extractfile(one).read())
        count += 1
    print("%d recorded voices unpacked" % count)


if __name__ == "__main__":
    main()
