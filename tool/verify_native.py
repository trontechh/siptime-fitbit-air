"""Check the packaged Bluetooth libraries against the upstream manifest."""

import hashlib
import json
from pathlib import Path

VENDOR = Path(__file__).resolve().parents[1] / "packages/siptime_air/android/vendor"
LIBS = VENDOR / "core/src/main/jniLibs"


def main():
    manifest = json.loads((VENDOR / "native-manifest.json").read_text(encoding="utf-8"))
    expected = manifest["libraries"]
    actual = {
        path.relative_to(LIBS).as_posix(): hashlib.sha256(path.read_bytes()).hexdigest()
        for path in LIBS.rglob("*.so")
    }
    if not expected:
        raise SystemExit("Empty native library manifest")
    differences = sorted(
        name for name in expected.keys() | actual.keys()
        if expected.get(name) != actual.get(name)
    )
    if differences:
        raise SystemExit("Missing, unexpected or changed libraries\n" + "\n".join(differences))
    print(f"Verified {len(actual)} native libraries against native-manifest.json")


if __name__ == "__main__":
    main()
