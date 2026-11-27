# Adapted from the SimpleX reference project pinned iOS setup; distributed under AGPL v3.
"""Install the pinned iOS engine, point it at Hivee's notification server and prepare ARM64 simulator archives."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
from datetime import datetime, timezone
import zipfile


SOURCE_REVISION = "ffcc2258cc28755ac6e2f5eeea588e6fc9139680"
BUILD_URL = "https://ci.zw3rk.com/build/2215204"
ARCHIVE_SHA256 = "14c4f02c898728e9f39fb6d1b8b47ffc48f30ef3e3d9a6aeddd4c288f254ee6b"
LIBRARIES = {
    "libHSsimplex-chat-7.1.0.9-9mhfZbTAo5U3zLPm7EYmQQ.a",
    "libHSsimplex-chat-7.1.0.9-9mhfZbTAo5U3zLPm7EYmQQ-ghc9.6.3.a",
    "libgmp.a", "libgmpxx.a", "libffi.a",
}
PREPARATION_VERSION = 2

# The engine has its notification servers compiled in (`_defaultNtfServers` in
# src/Simplex/Chat/Library/Commands.hs) and no command to change them. SimpleX's servers push
# with SimpleX Chat's Apple key, which Apple refuses for Hivee, so both literals are overwritten
# with Hivee's server. Each is a zero-terminated string read up to its first zero byte, so the
# shorter address is padded with zeros and no offsets or sizes change. Both slots get the same
# address: an empty string would fail to parse when the engine starts.
NOTIFICATION_SERVER = b"ntf://jgKTK1R8plDHd_yQqrsC22J81Vz2j23ZALXT8BB-HaA=@smp.interslavic.space:5225"
SIMPLEX_NOTIFICATION_SERVERS = (
    b"ntf://KmpZNNXiVZJx_G2T7jRUmDFxWXM3OAnunz3uLT0tqAA=@ntf3.simplex.im,pxculznuryunjdvtvh6s6szmanyadumpbmvevgdpe4wk5c65unyt4yid.onion",
    b"ntf://CJ5o7X6fCxj2FFYRU2KuCo70y4jSqz7td2HYhLnXWbU=@ntf4.simplex.im,wtvuhdj26jwprmomnyfu5wfuq2hjkzfcc72u44vi6gdhrwxldt6xauad.onion",
)
PATCHED_LIBRARIES = {
    "libHSsimplex-chat-7.1.0.9-9mhfZbTAo5U3zLPm7EYmQQ.a": "f33bcf864a5cff4feb484e4234cf8179f26fd65964fe3b2e62f3e60311c58790",
    "libHSsimplex-chat-7.1.0.9-9mhfZbTAo5U3zLPm7EYmQQ-ghc9.6.3.a": "408ae823dcb85fbdc46792fa889af77eae586e1e788cc415d5fa3b3b610bb371",
}


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def notification_server(path):
    """Replaces each SimpleX notification server literal, once each, with Hivee's server."""
    data = bytearray(path.read_bytes())
    for old in SIMPLEX_NOTIFICATION_SERVERS:
        literal = b"\0" + old + b"\0"
        if data.count(literal) != 1:
            raise ValueError(f"Expected one notification server literal in {path.name}; the engine changed")
        at = data.index(literal) + 1
        data[at:at + len(old)] = NOTIFICATION_SERVER.ljust(len(old), b"\0")
    path.write_bytes(data)
    if digest(path) != PATCHED_LIBRARIES[path.name]:
        raise ValueError(f"Patched {path.name} SHA-256 mismatch")
    print(f"Set the notification server in {path.name}", flush=True)


def simulator_archive(path, work):
    # Preserve archive member sizes and offsets, including its symbol index.
    data = bytearray(path.read_bytes())
    if data[:8] != b"!<arch>\n":
        raise ValueError(f"Not a static archive: {path.name}")
    pos, count = 8, 0
    while pos < len(data):
        header = data[pos:pos + 60]
        if len(header) != 60 or header[58:60] != b"`\n":
            raise ValueError(f"Invalid archive header: {path.name}")
        size = int(header[48:58])
        start, end = pos + 60, pos + 60 + size
        name = header[:16].decode().strip()
        if name.startswith("#1/"):
            start += int(name[3:])
        if not start <= end <= len(data):
            raise ValueError("Invalid archive member bounds")
        if data[start:start + 4] == b"\xcf\xfa\xed\xfe":
            if struct.unpack_from("<I", data, start + 4)[0] != 0x100000C:
                raise ValueError("Expected an ARM64 object")
            source, output = work / "input.o", work / "output.o"
            source.write_bytes(data[start:end])
            subprocess.run([
                "xcrun", "vtool", "-set-build-version", "7", "15.0", "26.4",
                "-replace", "-output", str(output), str(source),
            ], check=True, capture_output=True)
            patched = output.read_bytes()
            if len(patched) != end - start:
                raise ValueError("vtool changed object size; refusing to invalidate archive offsets")
            offset, found = 32, False
            for _ in range(struct.unpack_from("<I", patched, 16)[0]):
                cmd, command_size = struct.unpack_from("<II", patched, offset)
                if cmd == 0x32:
                    if struct.unpack_from("<I", patched, offset + 8)[0] != 7:
                        raise ValueError("Simulator platform verification failed")
                    found = True
                if cmd in (0x24, 0x25):
                    raise ValueError("Legacy platform command remains")
                offset += command_size
            if not found:
                raise ValueError("Missing simulator build version")
            data[start:end] = patched
            count += 1
        pos = end + size % 2
    if not count:
        raise ValueError("Archive contains no Mach-O objects")
    path.write_bytes(data)
    print(f"Prepared {path.name}: {count} simulator objects", flush=True)


def installed(root):
    try:
        manifest = json.loads((root / "setup-manifest.json").read_text())
        return (
            manifest.get("preparationVersion") == PREPARATION_VERSION
            and manifest.get("notificationServer") == NOTIFICATION_SERVER.decode()
            and manifest.get("archiveSha256") == ARCHIVE_SHA256
            and set(manifest["librarySha256"]) == {
                f"{platform}/{name}" for platform in ("ios", "sim") for name in LIBRARIES
            }
            and all(digest(root / name) == value for name, value in manifest["librarySha256"].items())
            and all({p.name for p in (root / platform).glob("*.a")} == LIBRARIES for platform in ("ios", "sim"))
        )
    except (OSError, ValueError, KeyError):
        return False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("repo_root", type=Path)
    parser.add_argument("--archive", type=Path, help="Use a previously downloaded, checksum-verified ZIP")
    parser.add_argument("--force", action="store_true", help="Reinstall and back up existing libraries")
    args = parser.parse_args()
    root = args.repo_root / "Libraries"
    root.mkdir(parents=True, exist_ok=True)
    if args.archive and digest(args.archive) != ARCHIVE_SHA256:
        raise ValueError("Archive SHA-256 mismatch; existing libraries were not changed")
    if not args.force and installed(root):
        print("Pinned iOS and simulator libraries are already installed and verified.")
        return

    with tempfile.TemporaryDirectory(prefix=".setup-", dir=root) as temporary:
        stage = Path(temporary)
        archive = args.archive
        if archive is None:
            cache = root / "cache/pkg-ios-aarch64-swift-json-2215204.zip"
            if not cache.exists() or digest(cache) != ARCHIVE_SHA256:
                print("Downloading pinned iOS engine (~70 MB)...", flush=True)
                archive = stage / "engine.zip"
                subprocess.run(["curl", "--fail", "--location", "--silent", "--show-error", "--retry", "2",
                                "--max-time", "300", BUILD_URL + "/download/1", "-o", str(archive)], check=True)
                if digest(archive) != ARCHIVE_SHA256:
                    raise ValueError("Downloaded archive SHA-256 mismatch")
                cache.parent.mkdir(exist_ok=True)
                shutil.move(archive, cache)
            archive = cache
        print("Engine archive SHA-256 verified.", flush=True)
        device, simulator = stage / "ios", stage / "sim"
        device.mkdir()
        simulator.mkdir()
        with zipfile.ZipFile(archive) as zipped:
            if set(zipped.namelist()) != LIBRARIES or len(zipped.namelist()) != len(LIBRARIES):
                raise ValueError("Unexpected ZIP contents")
            for name in sorted(LIBRARIES):
                (device / name).write_bytes(zipped.read(name))
                if name in PATCHED_LIBRARIES:
                    notification_server(device / name)
                shutil.copyfile(device / name, simulator / name)
                simulator_archive(simulator / name, stage)

        manifest = {
            "preparationVersion": PREPARATION_VERSION, "sourceRevision": SOURCE_REVISION,
            "buildUrl": BUILD_URL, "archiveSha256": ARCHIVE_SHA256,
            "architecture": "arm64", "simulatorPlatform": 7,
            "notificationServer": NOTIFICATION_SERVER.decode(),
            "librarySha256": {f"{platform}/{name}": digest(stage / platform / name)
                              for platform in ("ios", "sim") for name in sorted(LIBRARIES)},
        }
        (stage / "setup-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
        names = ("ios", "sim", "setup-manifest.json")
        backup = root / ("backup-" + datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ"))
        backup.mkdir()
        moved, replaced = [], []
        try:
            for name in names:
                if (root / name).exists():
                    os.rename(root / name, backup / name)
                    moved.append(name)
                os.rename(stage / name, root / name)
                replaced.append(name)
        except BaseException:
            for name in reversed(replaced):
                os.rename(root / name, stage / name)
            for name in reversed(moved):
                os.rename(backup / name, root / name)
            raise
        if moved:
            print(f"Previous libraries preserved in {backup}")
        else:
            backup.rmdir()
    print("Libraries installed. Open apps/ios/SimpleX.xcodeproj and run SimpleX (iOS).")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
        raise SystemExit(f"iOS library setup failed: {error}")
