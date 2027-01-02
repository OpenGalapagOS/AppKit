# SPDX-License-Identifier: Apache-2.0
"""Draws with the frameworks that were built, for each processor: with each program of programs/, and with those
of upstream's programs in tests/ that need nothing that is not built yet (upstream.txt). The bench, which is no
way to run a program, is Libsystem's (tests/built/bench.py there). build.py says where it is.

    programs_test.py <name>...    only these, and what each says
"""

import concurrent.futures
import os
import pathlib
import sys
import tempfile
import unittest

HERE = pathlib.Path(__file__).resolve().parent
UPSTREAM = HERE.parent
sys.path.insert(0, os.environ["APPKIT_BENCH"])

import bench  # noqa: E402

# Some look at what is below CoreGraphics.
ONYX2D = "/System/Library/PrivateFrameworks/Onyx2D.framework/Versions/A/Onyx2D"
# A program of upstream's begins with main() and says at the end whether anything was wrong.
WRAPPED = """#define main upstream_main
#include "{}"
#undef main
int bench_main(void)
{{
    static char name[] = "test", *arguments[] = {{name, 0}};
    return ((int (*)(int, char **))upstream_main)(1, arguments);
}}
"""


def listed():
    """Each program of the list and the processors it is for."""
    lines = [line.split() for line in (HERE / "upstream.txt").read_text(encoding="utf-8").splitlines()
             if line and not line.startswith("#")]
    return [(name, only or bench.BUILT) for name, *only in lines]


def run(processor, name):
    with tempfile.TemporaryDirectory() as folder:
        own = HERE / "programs" / name
        # As C, for which the bench leaves it to us how objects are kept.
        source = pathlib.Path(folder) / "test.c"
        source.write_text(f'#include "{own}"\n' if own.exists() else WRAPPED.format(UPSTREAM / name))
        library = bench.compiled(
            processor, source, folder, "-x", "objective-c", "-fobjc-exceptions", "-fno-objc-arc", "-fblocks",
            "-fconstant-cfstrings", "-DDARLING=1", *(f"-I{folder}" for folder in (
                HERE, UPSTREAM / "../Onyx2D/include", UPSTREAM / "../CoreGraphics/include",
                UPSTREAM / "../CoreText/include")),
            f"-Wl,{bench.WORK / processor}/root{ONYX2D}", *(flag for framework in (
                "CoreFoundation", "Foundation", "ColorSync", "CoreGraphics", "CoreText") for flag in ("-framework", framework)))
        return bench.Bench(processor, library, folder).run()


def wrong(name, ended, said):
    """What is wrong with how a program ended, or nothing."""
    if (HERE / "programs" / name).exists():
        return said or (f"ended with {ended}" if ended else "")
    failed = [line for line in said.splitlines() if line.startswith(("FAIL", "not ok"))]
    return "\n".join(failed) or (f"ended with {ended}: {said[-2000:]}" if ended else "")


def each(names):
    jobs = [(processor, name) for name, processors in names for processor in processors if processor in bench.BUILT]
    # Processes and not threads, since most of the time Python itself is at work, putting the files together.
    with concurrent.futures.ProcessPoolExecutor(os.cpu_count()) as pool:
        yield from zip(jobs, pool.map(run, *zip(*jobs)))


class Programs(unittest.TestCase):
    def every(self, names):
        self.assertTrue(bench.BUILT, "nothing was built")
        for (processor, name), (ended, said) in each(names):
            with self.subTest(f"{name} on {processor}"):
                self.assertEqual("", wrong(name, ended, said))

    def test_o_fr10_the_pictures_are_as_they_should_be_on_each_processor(self):
        self.every([(path.name, bench.BUILT) for path in sorted((HERE / "programs").glob("*.[cm]"))])

    def test_o_fr10_upstreams_programs_find_what_they_expect_on_each_processor(self):
        self.every(listed())


if __name__ == "__main__":
    if len(sys.argv) == 1:
        unittest.main()
    for (on, of), (end, text) in each([(name, bench.BUILT) for name in sys.argv[1:]]):
        print(f"## {of} on {on}: {'wrong' if wrong(of, end, text) else 'good'} ({end})\n{text}")
