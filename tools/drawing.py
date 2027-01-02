# SPDX-License-Identifier: Apache-2.0
"""What the frameworks that draw are made from, and the libraries under them."""

import os
import pathlib
import plistlib
import re
import shutil
import subprocess
import traceback

import check
import frameworks
import licences as texts
import macho
from builder import Builder, Unit

PUBLIC, PRIVATE = "/System/Library/Frameworks", "/System/Library/PrivateFrameworks"
FOLDERS = {"ColorSync": PUBLIC, "CoreGraphics": PUBLIC, "CoreText": PUBLIC, "Onyx2D": PRIVATE}
# The libraries only Onyx2D and CoreText call, in the folder of Onyx2D so that no program finds them.
INSIDE = f"{PRIVATE}/Onyx2D.framework/Versions/A/Resources"
FREETYPE, PNG, JPEG, HARFBUZZ = (f"{INSIDE}/lib{name}.dylib" for name in ("FreeType", "PNG", "JPEG", "HarfBuzz"))
INSTALLED_FONTS = "/System/Library/Fonts"
# Three that are as wide as Helvetica, Times and Courier, and one for code
FONTS = ("arimo", "tinos", "cousine", "jetbrainsmono")

FREETYPE_UNITS = """base/ftsystem base/ftinit base/ftdebug base/ftbase base/ftbbox base/ftbitmap base/ftglyph
    base/ftmm base/ftstroke base/ftsynth base/fttype1 base/ftfstype base/ftgasp base/ftpatent autofit/autofit
    cff/cff cid/type1cid gzip/ftgzip lzw/ftlzw pcf/pcf psaux/psaux pshinter/pshinter psnames/psnames raster/raster
    sfnt/sfnt smooth/smooth truetype/truetype type1/type1 type42/type42""".split()
# The modules that are left out are for bitmap fonts of Windows and X11 and for checking tables.
FREETYPE_MODULES = """FT_Module_Class:autofit_module_class FT_Driver_ClassRec:tt_driver_class
    FT_Driver_ClassRec:t1_driver_class FT_Driver_ClassRec:cff_driver_class FT_Driver_ClassRec:t1cid_driver_class
    FT_Driver_ClassRec:t42_driver_class FT_Driver_ClassRec:pcf_driver_class FT_Module_Class:psaux_module_class
    FT_Module_Class:psnames_module_class FT_Module_Class:pshinter_module_class FT_Module_Class:sfnt_module_class
    FT_Renderer_Class:ft_smooth_renderer_class FT_Renderer_Class:ft_raster1_renderer_class""".split()
PNG_UNITS = "png pngerror pngget pngmem pngpread pngread pngrio pngrtran pngrutil pngset pngtrans pngwio pngwrite " \
            "pngwtran pngwutil".split()

# Onyx2D without what reads the files of these kinds, for which a
# reader is looked up by name and simply not found.
LEFT_OUT = {
    "Onyx2D": "O2Font_ttf O2Decoder_TIFF O2ImageSource_TIFF O2TIFFImageDirectory O2ImageSource_GIF "
              "O2PDFSecurity".split(),
}
COREGRAPHICS = """CGAffineTransform CGBitmapContext CGBitmapContextSPI CGColor CGColorConversionInfo CGColorSpace
    CGColorTransform CGContext CGDataConsumer CGDataProvider CGDisplayList CGFont CGFunction CGGeometry CGGradient CGImage CGLayer CGPath
    CGPathClipper CGPattern CGPDFArray CGPDFContentStream CGPDFContext CGPDFDictionary CGPDFDocument CGPDFObject
    CGPDFOperatorTable CGPDFPage CGPDFScanner CGPDFStream CGPDFString CGShading""".split()
# CoreText without two classes: one of AppKit's, and one that only CoreText's own callers in macOS know
CORETEXT = """CTAdaptiveImageGlyph CTFont CTGlyphInfo CTParagraphStyle CTTextTab CTStringATtributes CTFontCollection
    CTFontDescriptor CTFontManager CTSPIConstants CTFontSPIFailLoud KTFontSuitcase CTFrame CTFrameSetter CTLine CTRun
    CTRunDelegate CTTypesetter KTShaper KTFontFeatures KTFont KTFont_FT constants CTFontSampleString
    CTNotImplemented CTUnimplemented""".split()
# Headers that are for the system's own parts
HIDDEN = re.compile(r"Private|^KT|^SFNT|^CGS[A-Z]|^CGSub|^CGLPixel|^Darling|\+|^CGDisplayList$")
FLAGS = """-Os -std=gnu11 -fblocks -fno-common -fobjc-exceptions -fno-objc-arc -DDARLING=1 -DGALAPAGOS=1 -include math.h
    -include stdlib.h -include CoreFoundation/CoreFoundation.h -include Foundation/Foundation.h""".split()


def installed(name):
    return f"{FOLDERS[name]}/{name}.framework/Versions/A/{name}"


class Drawing:
    def __init__(self, here, builder):
        self.here = here
        self.b = builder
        self.src = builder.src
        self.system = ["-Wl,-undefined,error", f"-Wl,-syslibroot,{builder.root}",
                       str(builder.root / "usr/lib/libSystem.B.dylib")]
        self.foundation = [*self.system, *(str(builder.root / path[1:]) for path in (
            "/usr/lib/libobjc.A.dylib", frameworks.installed("CoreFoundation"), frameworks.installed("Foundation")))]

    def place(self, tree, name):
        """The folders of a framework and the links into them."""
        top = pathlib.Path(f"{tree}{FOLDERS[name]}/{name}.framework")
        (top / "Versions/A").mkdir(parents=True, exist_ok=True)
        links = {"Versions/Current": "A", **{part: f"Versions/Current/{part}" for part in (
            "Headers", "PrivateHeaders", "Modules", "Resources", name)}}
        for link, target in links.items():
            if not (top / link).is_symlink():
                (top / link).symlink_to(target)
        return top / "Versions/A"

    def made(self, name):
        """A header that the library's own scripts would have written."""
        folder = self.b.obj / f"made-{name}"
        folder.mkdir(parents=True, exist_ok=True)
        return folder

    def headers(self):
        for name in ("ColorSync", "CoreGraphics", "CoreText"):
            into = self.place(self.b.sdk, name)
            for path in sorted((self.here / name / f"include/{name}").glob("*.h")):
                folder = into / ("PrivateHeaders" if HIDDEN.search(path.stem) else "Headers")
                folder.mkdir(exist_ok=True)
                shutil.copy(path, folder / path.name)
            (into / "Modules").mkdir(exist_ok=True)
            (into / "Modules/module.modulemap").write_text(
                f'framework module {name} [extern_c] [system] {{\n    umbrella header "{name}.h"\n'
                "    export *\n    module * { export * }\n}\n")

    def libfreetype(self):
        source, made = self.src / "freetype", self.made("freetype")
        # One line for each module, in the order in which they are asked
        (made / "modules.h").write_text("".join(
            "FT_USE_MODULE( {}, {} )\n".format(*one.split(":")) for one in FREETYPE_MODULES))
        objects = self.b.compile("FreeType", [Unit(source / f"src/{name}.c", []) for name in FREETYPE_UNITS], [
            *"-O2 -std=gnu11 -fno-common -DFT2_BUILD_LIBRARY -DFT_CONFIG_OPTION_SYSTEM_ZLIB".split(),
            # Pictures of letters, as fonts of emoji have them, are PNG files.
            "-DFT_CONFIG_OPTION_USE_PNG", f"-I{self.src}/libpng", f"-I{self.made('png')}",
            f'-DFT_CONFIG_MODULES_H="{made}/modules.h"', f"-I{source}/include"])
        self.b.dylib("FreeType", objects, self.b.root, FREETYPE,
                     [*self.system, *(str(self.b.root / path[1:]) for path in (PNG, "/usr/lib/libz.1.dylib"))])

    def libpng(self):
        source, made = self.src / "libpng", self.made("png")
        shutil.copy(source / "scripts/pnglibconf.h.prebuilt", made / "pnglibconf.h")
        # What is for one processor alone is asked for in the code by the names of its compilers.
        objects = self.b.compile("PNG", [Unit(source / f"{name}.c", []) for name in PNG_UNITS], [
            *"-O2 -std=gnu11 -fno-common -DPNG_ARM_NEON_OPT=0 -DPNG_INTEL_SSE_OPT=0".split(), f"-I{made}"])
        self.b.dylib("PNG", objects, self.b.root, PNG, [*self.system, str(self.b.root / "usr/lib/libz.1.dylib")])

    def libjpeg(self):
        source, made = self.src / "libjpeg-turbo", self.made("jpeg")
        text = (source / "CMakeLists.txt").read_text()
        version = re.search(r"^set\(VERSION ([\d.]+)\)", text, flags=re.M)[1]
        number = "".join(f"{int(part):03}" for part in version.split(".")).lstrip("0")
        values = {
            "JPEG_LIB_VERSION": "62", "VERSION": version, "LIBJPEG_TURBO_VERSION_NUMBER": number, "BUILD": "GalapagOS",
            "HIDDEN": '__attribute__((visibility("hidden")))', "INLINE": "inline __attribute__((always_inline))",
            "THREAD_LOCAL": "__thread", "CMAKE_PROJECT_NAME": "libjpeg-turbo", "SIZE_T": "8", "SIMD_ARCHITECTURE": "NONE",
            "COPYRIGHT_YEAR": re.search(r"^set\(COPYRIGHT_YEAR \"([^\"]+)\"\)", text, flags=re.M)[1]}
        set_here = {"C_ARITH_CODING_SUPPORTED", "D_ARITH_CODING_SUPPORTED", "HAVE_BUILTIN_CTZL"}
        for name in ("jconfig.h", "jconfigint.h", "jversion.h"):
            lines = []
            for line in (source / f"src/{name}.in").read_text().splitlines():
                if match := re.match(r"#cmakedefine (\w+)(.*)", line):
                    line = f"#define {match[1]}{match[2]}" if match[1] in set_here else f"/* no {match[1]} */"
                lines.append(re.sub(r"@(\w+)@", lambda found: values[found[1]], line))
            (made / name).write_text("\n".join(lines) + "\n")
        listed = re.search(r"^set\(JPEG_SOURCES (src/jcapimin.c[^)]*)\)", text, flags=re.M)[1].split()
        objects = self.b.compile("JPEG", [Unit(source / name, []) for name in (
            *listed, "src/jaricom.c", "src/jcarith.c", "src/jdarith.c")], [
            *"-O3 -std=gnu11 -fno-common".split(), f"-I{made}", f"-I{source}/src"])
        self.b.dylib("JPEG", objects, self.b.root, JPEG, self.system)

    def harfbuzz(self):
        source = self.src / "harfbuzz/src"
        objects = self.b.compile("HarfBuzz", [Unit(source / "harfbuzz.cc", [])], [
            *"-O2 -std=c++17 -fno-exceptions -fno-rtti -fno-threadsafe-statics -fno-common -DHAVE_PTHREAD=1".split(),
            "-DHB_NO_LEGACY=1", f"-I{source}"])
        self.b.dylib("HarfBuzz", objects, self.b.root, HARFBUZZ, self.system)

    def colorsync(self):
        # The layer below Onyx2D, and both write profiles: what does it is in each.
        shared = [self.here / f"Onyx2D/{name}.m" for name in ("O2ColorConversion", "O2ColorICC")]
        objects = self.b.compile("ColorSync", [Unit(self.here / "ColorSync/ColorSync.c", []),
                                               *(Unit(path, ["-fvisibility=hidden"]) for path in shared)], [
            *"-Os -std=gnu11 -fblocks -fno-common -fconstant-cfstrings".split(), f"-I{self.here}/Onyx2D/include"])
        self.place(self.b.root, "ColorSync")
        self.b.dylib("ColorSync", objects, self.b.root, installed("ColorSync"), self.foundation)
        self.information("ColorSync")

    def included(self):
        return [*FLAGS, *(f"-I{folder}" for folder in (
            self.here / "compat", self.here / "Onyx2D/include", self.here / "Onyx2D",
            self.here / "CoreGraphics/include", self.here / "CoreGraphics", self.src / "freetype/include",
            self.src / "libpng", self.made("png"), self.src / "libjpeg-turbo/src", self.made("jpeg")))]

    def onyx2d(self):
        units = [Unit(path, []) for path in sorted((self.here / "Onyx2D").glob("*.m"))
                 if path.stem not in LEFT_OUT["Onyx2D"]]
        units.append(Unit(self.here / "compat/fontconfig/fonts.m", []))
        objects = self.b.compile("Onyx2D", units, self.included())
        self.place(self.b.root, "Onyx2D")
        self.b.dylib("Onyx2D", objects, self.b.root, installed("Onyx2D"), [
            *self.foundation, *(str(self.b.root / path[1:]) for path in (
                FREETYPE, PNG, JPEG, installed("ColorSync"), "/usr/lib/libz.1.dylib", frameworks.ICU))])
        self.information("Onyx2D")

    def coregraphics(self):
        folder = self.here / "CoreGraphics"
        units = [Unit(next(folder.glob(f"{name}.[cm]")), ["-x", "objective-c"]) for name in COREGRAPHICS]
        for unit in units:
            # It needs exact zeros from a * b - c * d, which a fused multiply-add does not give.
            if unit.source.stem == "CGPathClipper":
                unit.flags.append("-ffp-contract=off")
        objects = self.b.compile("CoreGraphics", units, self.included())
        self.place(self.b.root, "CoreGraphics")
        self.b.dylib("CoreGraphics", objects, self.b.root, installed("CoreGraphics"), [
            *self.foundation, *(str(self.b.root / installed(name)[1:]) for name in ("Onyx2D", "ColorSync"))],
            "1070.22", "64")
        self.information("CoreGraphics")

    def named_unicode(self):
        made = self.made("icu")
        if not (made / "unicode").is_symlink():
            (made / "unicode").symlink_to(self.b.sdk / "usr/local/include/_foundation_unicode")
        return made

    def coretext(self):
        folder = self.here / "CoreText"
        units = [Unit(next(folder.glob(f"{name}.[cm]")), ["-x", "objective-c"]) for name in CORETEXT]
        objects = self.b.compile("CoreText", units, [
            *self.included(), f"-I{folder}/include", f"-I{folder}", f"-I{self.src}/harfbuzz/src",
            # The name this has for ICU's headers
            f"-I{self.named_unicode()}"])
        self.place(self.b.root, "CoreText")
        self.b.dylib("CoreText", objects, self.b.root, installed("CoreText"), [
            *self.foundation, *(str(self.b.root / path[1:]) for path in (
                installed("CoreGraphics"), installed("Onyx2D"), FREETYPE, HARFBUZZ, frameworks.ICU))])
        self.information("CoreText")

    def fonts(self):
        into, google = self.b.root / INSTALLED_FONTS[1:], self.src / "google-fonts/ofl"
        # Its own letters under names that say what they are for. Lists of fonts leave this folder out.
        (into / ".System").mkdir(parents=True, exist_ok=True)
        for suffix in ("", "-Italic"):
            shutil.copy(google / f"inter/Inter{suffix}[opsz,wght].ttf", into / f".System/SystemFont{suffix}.ttf")
        for path in (*(path for name in FONTS for path in (google / name).glob("*.ttf")),
                     *(self.src / "noto-cjk/Sans/SubsetOTF/KR").glob("*.otf")):
            shutil.copy(path, into / path.name.replace("[wght]", ""))

    def information(self, name):
        resources = self.place(self.b.root, name) / "Resources"
        resources.mkdir(exist_ok=True)
        (resources / "Info.plist").write_bytes(plistlib.dumps({
            "CFBundleDevelopmentRegion": "en", "CFBundleExecutable": name,
            "CFBundleIdentifier": f"com.apple.{name}", "CFBundleInfoDictionaryVersion": "6.0",
            "CFBundleName": name, "CFBundlePackageType": "FMWK", "CFBundleVersion": "1"}))

    def checked(self):
        """What Libsystem checks of its files, for these."""
        made = [FREETYPE, PNG, JPEG, HARFBUZZ, *(installed(name) for name in FOLDERS)]
        looked = check.Check(self.b, {})
        contents = {}
        for path in (*(self.b.root / "usr/lib").rglob("*.dylib"), *(self.b.root / name[1:] for name in (
                frameworks.installed("CoreFoundation"), frameworks.installed("Foundation"), *made))):
            install = "/" + str(path.relative_to(self.b.root))
            if not path.exists():
                looked.say(install, "was not built")
                continue
            contents[install] = path.read_bytes()
            looked.files[install] = macho.File(contents[install])
        check.MAY_START |= set(contents)
        for install in made:
            if install in contents:
                looked.common(install, looked.files[install], contents[install])
                looked.library(install, looked.files[install])
                if left := looked.undefined(install, looked.files[install], self.b.root / install[1:]):
                    looked.say(install, f"needs names nobody has: {' '.join(left)}")
        return looked.wrong


def build(here, processor, work, base, galapagos, look):
    """Everything for one processor. Whether nothing went wrong."""
    macos, _ = frameworks.pins(galapagos)
    folder = work / processor.name
    for part in ("sdk", "root", "out"):
        shutil.rmtree(folder / part, ignore_errors=True)
    # The base's files are the same files here, and nothing changes them.
    for part in ("sdk", "root"):
        shutil.copytree(base / processor.name / part, folder / part, symlinks=True, copy_function=os.link)
    llvm = os.environ.get("LIBSYSTEM_LLVM") or pathlib.Path(subprocess.run(
        ["clang-20", "-print-prog-name=clang"], check=True, text=True, stdout=subprocess.PIPE).stdout.strip()).parent
    builder = Builder(here, work / "src", folder, processor, macos, llvm,
                      int(os.environ.get("LIBSYSTEM_JOBS") or os.cpu_count()))
    parts = Drawing(here, builder)
    wrong = []
    try:
        for step in (parts.headers, parts.libpng, parts.libfreetype, parts.libjpeg, parts.harfbuzz, parts.colorsync,
                     parts.onyx2d, parts.coregraphics, parts.coretext, parts.fonts):
            step()
        wrong = parts.checked() if look else []
    except Exception:  # noqa: BLE001: the summary is still written
        wrong = [traceback.format_exc()]
    text = builder.summary() + "".join(f"  {line}\n" for line in wrong)
    (builder.out / "summary.txt").write_text(text)
    print(f"{processor.name}\n\n{text}", flush=True)
    return not builder.failures and not wrong


def licences(here, work, galapagos):
    """The licences of these sources and of this repository, for whoever is given the files."""
    _, sources = frameworks.pins(galapagos)
    known = {f"{name}_{part}": source[key] for name, source in sources.items()
             for part, key in (("url", "url"), ("revision", "commit"))}
    into = work / "licences"
    shutil.rmtree(into, ignore_errors=True)
    # FreeType offers two licences, and this is the one taken. The fonts all have one and the same.
    fonts = work / "src/google-fonts/ofl"
    named = {"freetype": [work / "src/freetype/docs/FTL.TXT"],
             "google-fonts": [fonts / name / "OFL.txt" for name in ("inter", *FONTS) if name != "tinos"]}
    wrong = [f"{name}: neither the source nor a file of it names a licence"
             for name in texts.write(work / "src", known, into) if name not in named]
    for name, files in named.items():
        (into / f"{name}.txt").write_text("\n\n".join(path.read_text(encoding="utf-8") for path in files))
    for name in ("LICENSE", "THIRD-PARTY-NOTICES.md"):
        shutil.copy(here / name, into / f"AppKit-{name}")
    return wrong
