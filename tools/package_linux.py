#!/usr/bin/env python3
"""Package the Linux x86_64 export into tar.gz + .pkg.tar.zst + .deb + .rpm.

Pure Python (stdlib only), except the Arch package which shells out to the
`zstd` command. Large files are streamed, never loaded whole into memory.

Usage:
    python3 tools/package_linux.py [--build-dir build/linux] [--out-dir dist]
                                   [--version 2.6.4] [--release 1]
                                   [--only tar,arch,deb,rpm]

See docs/LINUX.md for the install layout and dependency rationale.
"""
import argparse
import gzip
import hashlib
import io
import os
import struct
import subprocess
import sys
import tarfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAME = "ninja-heroes-offline"
DISPLAY = "Ninja Heroes Offline"
SUMMARY = "Ninja Heroes: New Era offline single-player (Godot 4.8)"
DESCRIPTION = (
    "Native Linux build of the offline single-player Ninja Heroes: New Era "
    "v2.6.4 Godot rewrite. No internet connection is used or required. "
    "Saves live in ~/.local/share/godot/app_userdata/ and survive uninstall."
)
HOMEPAGE = "https://github.com/Rexfortiz/Ninja-Heroes-Godot-Rewrite"
EPOCH = int(os.environ.get("SOURCE_DATE_EPOCH", "1767225600"))  # 2026-01-01

# Godot dlopens display/audio/GL libraries; declare them per distro family.
# glibc floor 2.34 comes from the Godot 4.8 linux_release template.
DEPS = {
    "deb": [
        "libc6 (>= 2.34)", "libgl1", "libegl1", "libgles2",
        "libx11-6", "libxcursor1", "libxext6", "libxi6", "libxinerama1",
        "libxrandr2", "libxrender1", "libasound2t64 | libasound2",
        "libpulse0", "libdbus-1-3", "libfontconfig1", "libudev1",
        "libwayland-client0", "libwayland-cursor0", "libwayland-egl1",
        "libxkbcommon0", "libdecor-0-0",
    ],
    "rpm": [
        ("glibc", ">=", "2.34"), ("libglvnd-glx", None, None),
        ("libglvnd-egl", None, None), ("libglvnd-gles", None, None),
        ("libX11", None, None), ("libXcursor", None, None),
        ("libXext", None, None), ("libXi", None, None),
        ("libXinerama", None, None), ("libXrandr", None, None),
        ("libXrender", None, None), ("alsa-lib", None, None),
        ("pulseaudio-libs", None, None), ("dbus-libs", None, None),
        ("fontconfig", None, None), ("systemd-libs", None, None),
        ("libwayland-client", None, None), ("libwayland-cursor", None, None),
        ("libwayland-egl", None, None), ("libxkbcommon", None, None),
        ("libdecor", None, None),
    ],
    "arch": [
        "glibc>=2.34", "libglvnd", "libx11", "libxcursor", "libxext",
        "libxi", "libxinerama", "libxrandr", "libxrender", "alsa-lib",
        "libpulse", "dbus", "fontconfig", "systemd-libs", "wayland",
        "libxkbcommon", "libdecor",
    ],
}


class Entry:
    """One file/dir/symlink in the install tree (path relative, no leading /)."""

    def __init__(self, rel, mode, source=None, data=None, linkname=""):
        self.rel = rel
        self.mode = mode
        self.source = source          # Path to stream from, or None
        self.data = data              # bytes for small generated files
        self.linkname = linkname
        self.is_dir = (mode & 0o170000) == 0o040000
        self.is_symlink = (mode & 0o170000) == 0o120000
        if self.is_dir or self.is_symlink:
            self.size = 0
        elif source is not None:
            self.size = source.stat().st_size
        else:
            self.size = len(data or b"")

    def open(self):
        if self.source is not None:
            return open(self.source, "rb")
        return io.BytesIO(self.data or b"")

    def digest(self, algo):
        h = hashlib.new(algo)
        with self.open() as fh:
            for chunk in iter(lambda: fh.read(1024 * 1024), b""):
                h.update(chunk)
        return h.hexdigest()


def install_entries(build_dir):
    binary = build_dir / "NinjaHeroesOffline.x86_64"
    pck = build_dir / "NinjaHeroesOffline.pck"
    for f in (binary, pck):
        if not f.is_file():
            sys.exit(f"missing export file: {f} (run tools/build_linux.sh first)")
    wrapper = (
        "#!/bin/sh\n"
        "# Launcher for the installed package; game data sits next to the binary.\n"
        'exec /opt/ninja-heroes-offline/NinjaHeroesOffline.x86_64 "$@"\n'
    ).encode()
    files = [
        Entry("opt/ninja-heroes-offline/NinjaHeroesOffline.x86_64", 0o100755, source=binary),
        Entry("opt/ninja-heroes-offline/NinjaHeroesOffline.pck", 0o100644, source=pck),
        Entry("usr/bin/ninja-heroes-offline", 0o100755, data=wrapper),
        Entry("usr/share/applications/ninja-heroes-offline.desktop", 0o100644,
              source=ROOT / "packaging" / "ninja-heroes-offline.desktop"),
        Entry("usr/share/icons/hicolor/192x192/apps/ninja-heroes-offline.png",
              0o100644, source=ROOT / "assets" / "app_icon.png"),
        Entry("usr/share/doc/ninja-heroes-offline/README-linux.md", 0o100644,
              source=ROOT / "packaging" / "README-linux.md"),
    ]
    dirs = set()
    for e in files:
        parts = e.rel.split("/")[:-1]
        for i in range(1, len(parts) + 1):
            dirs.add("/".join(parts[:i]))
    entries = [Entry(d, 0o40755) for d in sorted(dirs)] + files
    return sorted(entries, key=lambda e: e.rel)


def add_to_tar(tf, entry, arcname):
    info = tarfile.TarInfo(arcname)
    info.mtime = EPOCH
    info.uid = info.gid = 0
    info.uname = info.gname = "root"
    info.mode = entry.mode & 0o7777
    if entry.is_dir:
        info.type = tarfile.DIRTYPE
        info.size = 0
        tf.addfile(info)
    elif entry.is_symlink:
        info.type = tarfile.SYMTYPE
        info.linkname = entry.linkname
        tf.addfile(info)
    else:
        info.size = entry.size
        with entry.open() as fh:
            tf.addfile(info, fh)


def build_tarball(build_dir, out_dir, version):
    folder = f"{NAME}-{version}-linux-x86_64"
    out = out_dir / f"{folder}.tar.gz"
    items = [
        Entry("NinjaHeroesOffline.x86_64", 0o100755,
              source=build_dir / "NinjaHeroesOffline.x86_64"),
        Entry("NinjaHeroesOffline.pck", 0o100644,
              source=build_dir / "NinjaHeroesOffline.pck"),
        Entry("ninja-heroes-offline.png", 0o100644,
              source=ROOT / "assets" / "app_icon.png"),
        Entry("ninja-heroes-offline.desktop", 0o100644,
              source=ROOT / "packaging" / "ninja-heroes-offline.desktop"),
        Entry("README-linux.md", 0o100644,
              source=ROOT / "packaging" / "README-linux.md"),
    ]
    with open(out, "wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw,
                           compresslevel=6, mtime=EPOCH) as gz:
            with tarfile.open(fileobj=gz, mode="w", format=tarfile.PAX_FORMAT) as tf:
                add_to_tar(tf, Entry(folder, 0o40755), folder)
                for e in items:
                    add_to_tar(tf, e, f"{folder}/{e.rel}")
    return out


def build_deb(entries, out_dir, version, release):
    out = out_dir / f"{NAME}_{version}-{release}_amd64.deb"
    installed_kb = sum(e.size for e in entries) // 1024
    control = (
        f"Package: {NAME}\n"
        f"Version: {version}-{release}\n"
        "Section: games\n"
        "Priority: optional\n"
        "Architecture: amd64\n"
        "Maintainer: andrizre <andrizre@users.noreply.github.com>\n"
        f"Installed-Size: {installed_kb}\n"
        f"Depends: {', '.join(DEPS['deb'])}\n"
        f"Homepage: {HOMEPAGE}\n"
        f"Description: {SUMMARY}\n"
        f" {DESCRIPTION}\n"
    ).encode()

    def tar_gz(members):
        buf = io.BytesIO()
        with gzip.GzipFile(filename="", mode="wb", fileobj=buf,
                           compresslevel=6, mtime=EPOCH) as gz:
            with tarfile.open(fileobj=gz, mode="w", format=tarfile.PAX_FORMAT) as tf:
                for entry, arcname in members:
                    add_to_tar(tf, entry, arcname)
        return buf.getvalue()

    control_tar = tar_gz([(Entry("control", 0o100644, data=control), "./control")])

    def ar_member(name, data):
        header = (
            f"{name:<16}{EPOCH:<12}{0:<6}{0:<6}{0o100644:<8o}{len(data):<10}`\n"
        ).encode()
        assert len(header) == 60
        return header + data + (b"\n" if len(data) % 2 else b"")

    # data.tar.gz is streamed to a temp file first (game data is ~310 MB).
    tmp = out.with_suffix(".data.tmp")
    with open(tmp, "wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw,
                           compresslevel=6, mtime=EPOCH) as gz:
            with tarfile.open(fileobj=gz, mode="w", format=tarfile.PAX_FORMAT) as tf:
                for e in entries:
                    add_to_tar(tf, e, "./" + e.rel)
    data_size = tmp.stat().st_size
    with open(out, "wb") as fh:
        fh.write(b"!<arch>\n")
        fh.write(ar_member("debian-binary", b"2.0\n"))
        fh.write(ar_member("control.tar.gz", control_tar))
        header = (
            f"{'data.tar.gz':<16}{EPOCH:<12}{0:<6}{0:<6}{0o100644:<8o}"
            f"{data_size:<10}`\n"
        ).encode()
        fh.write(header)
        with open(tmp, "rb") as fh_in:
            for chunk in iter(lambda: fh_in.read(1024 * 1024), b""):
                fh.write(chunk)
        if data_size % 2:
            fh.write(b"\n")
    tmp.unlink()
    return out


def build_arch(entries, out_dir, version, release):
    out = out_dir / f"{NAME}-{version}-{release}-x86_64.pkg.tar.zst"
    total = sum(e.size for e in entries)
    pkginfo = (
        f"pkgname = {NAME}\n"
        f"pkgbase = {NAME}\n"
        f"pkgver = {version}-{release}\n"
        f"pkgdesc = {SUMMARY}\n"
        f"url = {HOMEPAGE}\n"
        f"builddate = {EPOCH}\n"
        "packager = andrizre <andrizre@users.noreply.github.com>\n"
        f"size = {total}\n"
        "arch = x86_64\n"
        "license = custom\n"
        + "".join(f"depend = {d}\n" for d in DEPS["arch"])
    ).encode()
    mtree_lines = ["#mtree"]
    for e in entries:
        if e.is_dir:
            mtree_lines.append(f"./{e.rel} time={EPOCH}.0 mode=755 type=dir")
        else:
            mtree_lines.append(
                f"./{e.rel} time={EPOCH}.0 mode={e.mode & 0o7777:o} "
                f"size={e.size} sha256digest={e.digest('sha256')} type=file"
            )
    mtree = ("\n".join(mtree_lines) + "\n").encode()

    tmp_tar = out.with_suffix(".tar.tmp")
    with open(tmp_tar, "wb") as raw:
        with tarfile.open(fileobj=raw, mode="w", format=tarfile.PAX_FORMAT) as tf:
            add_to_tar(tf, Entry(".PKGINFO", 0o100644, data=pkginfo), ".PKGINFO")
            add_to_tar(tf, Entry(".MTREE", 0o100644, data=mtree), ".MTREE")
            for e in entries:
                add_to_tar(tf, e, e.rel)
    try:
        with open(tmp_tar, "rb") as fh_in, open(out, "wb") as fh_out:
            subprocess.run(["zstd", "-q", "-f", "-19", "-c"], stdin=fh_in,
                           stdout=fh_out, check=True)
    except FileNotFoundError:
        tmp_tar.unlink(missing_ok=True)
        sys.exit("`zstd` command not found; needed for .pkg.tar.zst")
    tmp_tar.unlink()
    return out


# --- RPM (lead + signature header + header + cpio.gz), pure Python -------- #

_RPM_ALIGN = {1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 6: 1, 7: 1, 8: 1, 9: 1}


def _rpm_header(entries, region_tag):
    entries = sorted(entries, key=lambda e: e[0])
    store = bytearray()
    index = []
    for tag, typ, value in entries:
        while len(store) % _RPM_ALIGN[typ]:
            store.append(0)
        offset = len(store)
        if typ == 3:
            vals = value if isinstance(value, list) else [value]
            store += b"".join(struct.pack(">H", v & 0xFFFF) for v in vals)
            count = len(vals)
        elif typ == 4:
            vals = value if isinstance(value, list) else [value]
            store += b"".join(struct.pack(">I", v & 0xFFFFFFFF) for v in vals)
            count = len(vals)
        elif typ == 5:
            vals = value if isinstance(value, list) else [value]
            store += b"".join(struct.pack(">Q", v) for v in vals)
            count = len(vals)
        elif typ in (6, 9):
            store += value.encode() + b"\x00"
            count = 1
        elif typ == 8:
            for item in value:
                store += item.encode() + b"\x00"
            count = len(value)
        elif typ == 7:
            store += value
            count = len(value)
        else:
            raise ValueError(f"unsupported RPM type {typ}")
        index.append((tag, typ, offset, count))
    total = len(index) + 1
    index.insert(0, (region_tag, 7, len(store), 16))
    store += struct.pack(">IIiI", region_tag, 7, -(total * 16), 16)
    out = bytearray(b"\x8e\xad\xe8\x01\x00\x00\x00\x00")
    out += struct.pack(">II", total, len(store))
    for tag, typ, offset, count in index:
        out += struct.pack(">IIiI", tag, typ, offset, count)
    out += store
    return bytes(out)


def _write_cpio_gz(entries, dest):
    """Stream a newc cpio archive, gzip-compressed, to dest. Returns
    (compressed_size, uncompressed_size)."""
    counter = {"n": 0}

    class Counting:
        def __init__(self, fh):
            self.fh = fh

        def write(self, data):
            counter["n"] += len(data)
            return self.fh.write(data)

        def flush(self):
            self.fh.flush()

    with open(dest, "wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw,
                           compresslevel=6, mtime=EPOCH) as gz:
            fh = Counting(gz)
            ino = 0

            def add(name, mode, entry=None):
                nonlocal ino
                ino += 1
                name_b = name.encode() + b"\x00"
                size = entry.size if entry and not entry.is_dir else 0
                header = (
                    f"070701{ino:08x}{mode:08x}{0:08x}{0:08x}"
                    f"{2 if mode & 0o40000 else 1:08x}{EPOCH:08x}{size:08x}"
                    f"{0:08x}{0:08x}{0:08x}{0:08x}{len(name_b):08x}{0:08x}"
                ).encode()
                assert len(header) == 110
                fh.write(header + name_b)
                fh.write(b"\x00" * (-(110 + len(name_b)) % 4))
                if entry is not None and not entry.is_dir:
                    with entry.open() as src:
                        for chunk in iter(lambda: src.read(1024 * 1024), b""):
                            fh.write(chunk)
                fh.write(b"\x00" * (-size % 4))

            for e in entries:
                add("./" + e.rel, e.mode, e)
            add("TRAILER!!!", 0)
            fh.write(b"\x00" * (-counter["n"] % 512))
    return dest.stat().st_size, counter["n"]


def build_rpm(entries, out_dir, version, release):
    out = out_dir / f"{NAME}-{version}-{release}.x86_64.rpm"
    payload_tmp = out.with_suffix(".cpio.gz.tmp")
    payload_size, cpio_size = _write_cpio_gz(entries, payload_tmp)
    total = sum(e.size for e in entries)

    dirnames, basenames, dirindexes = [], [], []
    for e in entries:
        parent, _, base = e.rel.rpartition("/")
        dirname = f"/{parent}/" if parent else "/"
        if dirname not in dirnames:
            dirnames.append(dirname)
        dirindexes.append(dirnames.index(dirname))
        basenames.append(base)

    # Require flags: LESS=2, GREATER=4, EQUAL=8, RPMLIB=1<<24.
    req_names, req_flags, req_versions = [], [], []
    for dep_name, op, dep_ver in DEPS["rpm"]:
        req_names.append(dep_name)
        req_flags.append({None: 0, ">=": 4 | 8, "<=": 2 | 8, "=": 8}[op])
        req_versions.append(dep_ver or "")
    for lib, ver in (("rpmlib(CompressedFileNames)", "3.0.4-1"),
                     ("rpmlib(FileDigests)", "4.6.0-1"),
                     ("rpmlib(PayloadFilesHavePrefix)", "4.0-1")):
        req_names.append(lib)
        req_flags.append((1 << 24) | 2 | 8)
        req_versions.append(ver)

    header_entries = [
        (100, 8, ["C"]),                       # HEADERI18NTABLE
        (1000, 6, NAME),
        (1001, 6, version),
        (1002, 6, release),
        (1004, 9, SUMMARY),
        (1005, 9, DESCRIPTION),
        (1006, 4, EPOCH),                      # BUILDTIME
        (1007, 6, "package_linux.py"),         # BUILDHOST
        (1009, 4, total),                      # SIZE
        (1014, 6, "custom"),                   # LICENSE
        (1015, 6, "andrizre"),                 # PACKAGER
        (1016, 9, "Applications/Games"),       # GROUP
        (1020, 6, HOMEPAGE),                   # URL
        (1021, 6, "linux"),                    # OS
        (1022, 6, "x86_64"),                   # ARCH
        (1028, 4, [e.size for e in entries]),  # FILESIZES
        (1030, 3, [e.mode for e in entries]),  # FILEMODES
        (1033, 3, [0] * len(entries)),         # FILERDEVS
        (1034, 4, [EPOCH] * len(entries)),     # FILEMTIMES
        (1035, 8, ["" if e.is_dir else e.digest("sha256") for e in entries]),
        (1036, 8, [e.linkname for e in entries]),
        (1037, 4, [2 if e.rel.startswith("usr/share/doc/") else 0
                   for e in entries]),         # FILEFLAGS (doc=2)
        (1039, 8, ["root"] * len(entries)),
        (1040, 8, ["root"] * len(entries)),
        (1044, 6, f"{NAME}-{version}-{release}.src.rpm"),
        (1045, 4, [-1] * len(entries)),        # FILEVERIFYFLAGS
        (1047, 8, [NAME]),                     # PROVIDENAME
        (1048, 4, req_flags),                  # REQUIREFLAGS
        (1049, 8, req_names),                  # REQUIRENAME
        (1050, 8, req_versions),               # REQUIREVERSION
        (1095, 4, [1] * len(entries)),         # FILEDEVICES
        (1096, 4, list(range(1, len(entries) + 1))),  # FILEINODES
        (1097, 8, [""] * len(entries)),        # FILELANGS
        (1112, 4, [8]),                        # PROVIDEFLAGS EQUAL
        (1113, 8, [f"{version}-{release}"]),   # PROVIDEVERSION
        (1116, 4, dirindexes),                 # DIRINDEXES
        (1117, 8, basenames),                  # BASENAMES
        (1118, 8, dirnames),                   # DIRNAMES
        (1124, 6, "cpio"),                     # PAYLOADFORMAT
        (1125, 6, "gzip"),                     # PAYLOADCOMPRESSOR
        (1126, 6, "6"),                        # PAYLOADFLAGS
        (5011, 4, 8),                          # FILEDIGESTALGO SHA256
        (5062, 6, "utf-8"),                    # ENCODING
    ]
    header = _rpm_header(header_entries, region_tag=63)

    # Signature over header+payload, streamed.
    md5 = hashlib.md5()
    md5.update(header)
    with open(payload_tmp, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            md5.update(chunk)
    signature = _rpm_header([
        (269, 6, hashlib.sha1(header).hexdigest()),   # SHA1 header
        (273, 6, hashlib.sha256(header).hexdigest()),  # SHA256 header
        (1000, 4, len(header) + payload_size),         # SIGSIZE
        (1004, 7, md5.digest()),                       # MD5 header+payload
        (1007, 4, cpio_size),                          # PAYLOADSIZE
    ], region_tag=62)
    signature += b"\x00" * ((-len(signature)) % 8)

    lead_name = f"{NAME}-{version}-{release}".encode()[:65]
    lead = (b"\xed\xab\xee\xdb" + bytes([3, 0]) + struct.pack(">HH", 0, 1)
            + lead_name.ljust(66, b"\x00") + struct.pack(">HH", 1, 5)
            + b"\x00" * 16)
    assert len(lead) == 96
    with open(out, "wb") as fh:
        fh.write(lead + signature + header)
        with open(payload_tmp, "rb") as src:
            for chunk in iter(lambda: src.read(1024 * 1024), b""):
                fh.write(chunk)
    payload_tmp.unlink()
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--build-dir", type=Path, default=ROOT / "build" / "linux")
    ap.add_argument("--out-dir", type=Path, default=ROOT / "dist")
    ap.add_argument("--version", default="2.6.4")
    ap.add_argument("--release", default="1")
    ap.add_argument("--only", default="tar,arch,deb,rpm",
                    help="comma list of tar,arch,deb,rpm")
    args = ap.parse_args()
    only = {s.strip() for s in args.only.split(",") if s.strip()}
    args.out_dir.mkdir(parents=True, exist_ok=True)
    entries = install_entries(args.build_dir)

    built = []
    if "tar" in only:
        built.append(build_tarball(args.build_dir, args.out_dir, args.version))
    if "arch" in only:
        built.append(build_arch(entries, args.out_dir, args.version, args.release))
    if "deb" in only:
        built.append(build_deb(entries, args.out_dir, args.version, args.release))
    if "rpm" in only:
        built.append(build_rpm(entries, args.out_dir, args.version, args.release))

    sums = []
    for path in built:
        h = hashlib.sha256()
        with open(path, "rb") as fh:
            for chunk in iter(lambda: fh.read(1024 * 1024), b""):
                h.update(chunk)
        sums.append(f"{h.hexdigest()}  {path.name}")
        print(f"{path.name}  {path.stat().st_size / 1e6:.1f} MB")
    (args.out_dir / "SHA256SUMS").write_text("\n".join(sums) + "\n")
    print(f"SHA256SUMS written ({len(sums)} files) in {args.out_dir}")


if __name__ == "__main__":
    main()
