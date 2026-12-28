"""Unpacks the recorded sounds from sounds/recorded.bin to recorded/, which git ignores.

    pip install soundfile
    SOUNDS_KEY=... python3 tools/unlock_sounds.py

Without the key nothing happens, and the game plays the sounds in sounds/.
"""
import io, os, shutil, subprocess, sys, tarfile

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TO = os.path.join(HERE, "recorded")


def main():
    if not os.environ.get("SOUNDS_KEY", "").strip():
        print("::warning::No SOUNDS_KEY, so this build has the old sounds.")
        return
    import soundfile as sf
    os.environ["SOUNDS_KEY"] = os.environ["SOUNDS_KEY"].strip()
    opened = subprocess.run(["openssl", "enc", "-d", "-aes-256-cbc", "-pbkdf2", "-pass", "env:SOUNDS_KEY",
        "-in", os.path.join(HERE, "sounds", "recorded.bin")], capture_output=True)
    try:
        tar = tarfile.open(fileobj=io.BytesIO(opened.stdout))
    except tarfile.TarError:
        tar = None
    if opened.returncode or tar is None:
        sys.exit("::error::SOUNDS_KEY is not the key that these sounds were locked with.")
    shutil.rmtree(TO, ignore_errors=True)
    os.makedirs(TO)
    count = 0
    for one in tar:
        x, rate = sf.read(io.BytesIO(tar.extractfile(one).read()))
        sf.write(os.path.join(TO, os.path.basename(one.name)[:-4] + ".wav"), x, rate, subtype="PCM_16")
        count += 1
    print("%d recorded sounds unpacked" % count)


if __name__ == "__main__":
    main()
