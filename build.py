# SPDX-License-Identifier: Apache-2.0
"""Builds the frameworks of this repository that are ready for GalapagOS, on Linux without a Mac, over those
that Foundation builds:

    build.py fetch      the repositories below this one and the sources GalapagOS pins
    build.py build      also Foundation with what is under it, and the frameworks
    build.py check      also what is checked of the files, and the tests that draw with them (tests/built/)

What Libsystem's build.py needs is needed here. Each processor has a folder of its own, <work>/x86_64 and
<work>/arm64, with everything together in root/ and the headers in sdk/. What failed is in out/summary.txt.
The licences that go wherever the files go are in <work>/licences.

What upstream has for Darling, its CMakeLists.txt among them, is not used here. tools/drawing.py says what is
built and what is left out for now.

APPKIT_WORK        the folder for everything that is fetched and built, by default .scratch/work
APPKIT_PROCESSORS  the processors to build for, by default all: "x86_64 arm64"
APPKIT_FOUNDATION  a checkout of Foundation that has been built, to be used as it stands, with
                   FOUNDATION_LIBSYSTEM for the Libsystem it was built over. By default the commit in
                   `revision` is fetched and built
APPKIT_GALAPAGOS   a checkout of GalapagOS to take the sources of, by default the commit in `revision`
"""

import hashlib
import os
import pathlib
import shutil
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
STAGES = ("fetch", "build", "check")
SOURCES = "freetype harfbuzz libpng libjpeg-turbo google-fonts noto-cjk".split()


def settings():
    return dict(line.split("=", 1) for line in (HERE / "revision").read_text(encoding="utf-8").splitlines()
                if line and not line.startswith("#"))


def checkout(name, into):
    """A repository of this project: the folder that was named, or the commit in `revision`."""
    if own := os.environ.get(f"APPKIT_{name.upper()}"):
        return pathlib.Path(own).resolve()
    wanted = settings()

    def git(*arguments, check=True):
        return subprocess.run(["git", "-C", str(into), *arguments], check=check, text=True,
                              stdout=subprocess.PIPE).stdout.strip()

    if not (into / ".git").is_dir():
        into.mkdir(parents=True, exist_ok=True)
        git("init", "-q")
    revision = wanted[f"{name}_revision"]
    if git("rev-parse", "-q", "--verify", "HEAD", check=False) != revision:
        git("fetch", "-q", "--depth", "1", wanted[f"{name}_url"], revision)
        git("checkout", "-q", "-f", "--detach", revision)
    return into


def fetch(work, galapagos):
    """GalapagOS's own script gets the sources, and does so again only when a pin changed."""
    state = hashlib.sha256("\n".join(SOURCES).encode())
    for path in (galapagos / "systems/versions.toml", galapagos / "scripts/sources.py"):
        state.update(path.read_bytes())
    mark = work / "fetched"
    if mark.exists() and mark.read_text() == state.hexdigest():
        return
    mark.unlink(missing_ok=True)
    shutil.rmtree(work / "src", ignore_errors=True)
    script = [sys.executable, str(galapagos / "scripts/sources.py")]
    kept = ["--sources", str(work / "sources")]
    subprocess.run([*script, "fetch", *SOURCES, *kept], check=True)
    subprocess.run([*script, "prepare", *SOURCES, *kept, "--into", str(work / "src")], check=True)
    mark.write_text(state.hexdigest())


def base(work, foundation, processors):
    """The folder in which Foundation has built, and the Libsystem under it."""
    if os.environ.get("APPKIT_FOUNDATION"):
        built = pathlib.Path(os.environ.get("FOUNDATION_WORK") or foundation / ".scratch/work").resolve()
        return built, pathlib.Path(os.environ.get("FOUNDATION_LIBSYSTEM") or built / "Libsystem").resolve()
    built = work / "base"
    mark = built / "built"
    state = f"{settings()['foundation_revision']} {' '.join(processors)}"
    if not mark.exists() or mark.read_text() != state:
        mark.unlink(missing_ok=True)
        subprocess.run([sys.executable, str(foundation / "build.py"), "build"], check=True, env={
            **os.environ, "FOUNDATION_WORK": str(built), "FOUNDATION_PROCESSORS": " ".join(processors)})
        mark.write_text(state)
    return built, built / "Libsystem"


def main():
    stage = sys.argv[1] if len(sys.argv) == 2 else ""
    if stage not in STAGES:
        print(__doc__, file=sys.stderr)
        return 2
    known = "x86_64 arm64".split()
    wanted = (os.environ.get("APPKIT_PROCESSORS") or " ".join(known)).split()
    if unknown := [name for name in wanted if name not in known]:
        print("not a processor this is built for:", *unknown, file=sys.stderr)
        return 2
    work = pathlib.Path(os.environ.get("APPKIT_WORK") or HERE / ".scratch/work").resolve()
    work.mkdir(parents=True, exist_ok=True)
    galapagos = checkout("galapagos", work / "GalapagOS")
    foundation = checkout("foundation", work / "Foundation")
    fetch(work, galapagos)
    if stage == "fetch":
        return 0
    built, libsystem = base(work, foundation, wanted)
    # The tools that compile, link, check and write licences are Libsystem's, and how a framework is laid out
    # is Foundation's.
    sys.path[:0] = [str(HERE / "tools"), str(foundation / "tools"), str(libsystem / "tools"), str(libsystem)]
    import drawing
    from processors import PROCESSORS
    good = [drawing.build(HERE, PROCESSORS[name], work, built, galapagos, stage == "check") for name in wanted]
    wrong = drawing.licences(HERE, work, galapagos)
    if stage == "check":
        for test in sorted((HERE / "tests/built").glob("*_test.py")):
            done = subprocess.run([sys.executable, str(test)], env={
                **os.environ, "LIBSYSTEM_WORK": str(work), "APPKIT_BENCH": str(libsystem / "tests/built")})
            if done.returncode:
                wrong.append(f"{test.name} failed")
    print("\n".join(wrong) or "the licences and the tests are as they should be")
    return 0 if all(good) and not wrong else 1


if __name__ == "__main__":
    sys.exit(main())
