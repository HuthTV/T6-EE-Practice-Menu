#!/usr/bin/env python3
"""Builds the practice menu of each map into one compiled script. Standard library only.

    python build.py                    Build every map into build/. Does not touch the game.
    python build.py -map od            Only Origins and Die Rise (letters t o d m b, or names).
    python build.py -deploy            Build, then install each map's script into the game.
    python build.py -deploy -source    Install the plain sources instead. Plutonium compiles
                                       them, so an edit only needs a map restart.
    python build.py -full              Keep the source names in the release, so script errors
                                       name the real functions.
    python build.py -tools             Also compile each z_tools/*.gsc on its own.
    python build.py -public            Build as public whatever the version says (see Dev builds).

Flags take one or two dashes, in any case.

Local places, the environment variable first, then the key in build.local.json (untracked):
    deploy folder   T6_DEPLOY_DIR, "deploy_dir", or -deploy-dir. Default on Windows:
                    %LOCALAPPDATA%/Plutonium/storage/t6/scripts/zm
    share folder    T6_SHARE_DIR, "share_dir". Each release build is copied there over the
                    last one. None set: no copy.
gsc-tool: bin/gsc-tool.exe, bin/gsc-tool, then PATH. Built with 1.5.1.

Dev builds: a map whose version (the string its entry passes to practice_main) contains "dev", in any
case, is a dev build for testers: its <map folder>/dev/*.gsc files are joined in and a header line
"//#define PRAC_DEV" becomes "#define PRAC_DEV", so code in #ifdef PRAC_DEV runs. Any other version is a
public build: no dev file, no PRAC_DEV. A release version such as "1.0.0" can never carry dev code.

Each map is built in two forms, and both must compile:
  - Source: every file on its own, as Plutonium compiles a source install.
  - Release: every file joined into build/<map>/full/<entry>, then shortened by shorten.py
    (names to 1-3 characters, so the strings fit in 64 KB) into
    build/<map>/compiled/t6/<entry>, the file that is installed and shipped.
"""
import argparse
import dataclasses
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

import shorten

ROOT = Path(__file__).resolve().parent
BUILD_DIR = ROOT / "build"
CORE = "utility_core"
STRING_LIMIT = 0x10000  # a compiled script names its strings by 16-bit offsets
CORE_FIRST = ["menu_utility.gsc", "menu_base.gsc"]  # joined right after the entry script
DEV_FOLDER = "dev"                   # <map folder>/dev/: dev builds only
DEV_MARKER = "//#define PRAC_DEV"    # a header line, turned on in dev builds
DEV_DEFINE = "#define PRAC_DEV"


@dataclasses.dataclass(frozen=True)
class MapInfo:
    name: str
    letter: str
    entry: str       # entry folder, the game's map name: Plutonium loads it only on that map
    entry_file: str  # entry script, the file that is installed
    folder: str      # code folder


MAPS = [
    MapInfo("origins", "o", "zm_tomb",     "o-prac-menu.gsc", "origins_menu"),
    MapInfo("mob",     "m", "zm_prison",   "m-prac-menu.gsc", "mob_menu"),
    MapInfo("buried",  "b", "zm_buried",   "b-prac-menu.gsc", "buried_menu"),
    MapInfo("dierise", "d", "zm_highrise", "d-prac-menu.gsc", "dierise_menu"),
    MapInfo("tranzit", "t", "zm_transit",  "t-prac-menu.gsc", "tranzit_menu"),
]
MAP_FOLDERS = [m.folder for m in MAPS]


class BuildError(Exception):
    pass


@dataclasses.dataclass
class Options:
    gsc_tool: str
    full: bool          # release keeps the source names (no shorten.py)
    public: bool        # public build whatever the version says
    source: bool        # install the plain sources
    deploy_dir: Path    # None: build only
    share_dir: Path     # None: no share copy
    outside: object     # shorten.Outside, what the game itself names


# ---------------------------------------------------------------- settings
def local_setting(env, key):
    """A local place: the environment variable, else the key in build.local.json, else None."""
    if os.environ.get(env):
        return Path(os.environ[env])
    local = ROOT / "build.local.json"
    if local.is_file():
        value = json.loads(local.read_text(encoding="utf-8")).get(key)
        if value:
            return Path(value)
    return None


def find_deploy_dir(arg):
    found = Path(arg) if arg else local_setting("T6_DEPLOY_DIR", "deploy_dir")
    if found is None and sys.platform == "win32" and os.environ.get("LOCALAPPDATA"):
        found = Path(os.environ["LOCALAPPDATA"]) / "Plutonium" / "storage" / "t6" / "scripts" / "zm"
    if found is None:
        raise BuildError("no deploy folder: use -deploy-dir, T6_DEPLOY_DIR or build.local.json.")
    return found


def find_gsc_tool():
    for candidate in (ROOT / "bin" / "gsc-tool.exe", ROOT / "bin" / "gsc-tool"):
        if candidate.is_file():
            return str(candidate)
    found = shutil.which("gsc-tool")
    if found:
        return found
    raise BuildError("gsc-tool not found (bin/gsc-tool[.exe] or on PATH).")


def select_maps(tokens):
    """The maps named by -map tokens (names or runs of letters), in MAPS order. None named: all."""
    if not tokens:
        return list(MAPS)
    by_name = {m.name: m for m in MAPS}
    by_letter = {m.letter: m for m in MAPS}
    chosen = set()
    for token in tokens:
        for part in token.lower().replace(",", " ").split():
            if part in by_name:
                chosen.add(part)
            elif all(c in by_letter for c in part):
                chosen.update(by_letter[c].name for c in part)
            else:
                raise BuildError(f"unknown map '{part}' (names: {', '.join(by_name)}, letters: todmb).")
    return [m for m in MAPS if m.name in chosen]


# ---------------------------------------------------------------- source files
def rel(path):
    """'origins_menu\\fullgame.gsc': the path as an #include writes it."""
    return Path(path).relative_to(ROOT).as_posix().replace("/", "\\")


def read_text(path):
    return Path(path).read_text(encoding="utf-8-sig")


_CODE_RE = re.compile(r'"(?:\\.|[^"\\])*"|//[^\r\n]*|/\*[\s\S]*?\*/')


def code_of_strings_kept(path):
    """The file without comments, strings kept."""
    return re.sub(r'"(?:\\.|[^"\\])*"|//[^\r\n]*|/\*[\s\S]*?\*/', lambda m: m.group(0) if m.group(0).startswith('"') else "", read_text(path))


def code_of(path):
    """The file without comments and with every string emptied, for finding names."""
    return _CODE_RE.sub(lambda m: '""' if m.group(0).startswith('"') else "", read_text(path))


def map_sources(info, dev):
    """A map's sources in join order: entry script, CORE_FIRST, the rest of the core, the map folder,
    then in a dev build the map folder's dev folder."""
    by_name = lambda p: p.name.lower()
    core = ROOT / CORE
    files = ([ROOT / info.entry / info.entry_file]
             + [core / name for name in CORE_FIRST]
             + sorted((p for p in core.glob("*.gsc") if p.name not in CORE_FIRST), key=by_name)
             + sorted((ROOT / info.folder).glob("*.gsc"), key=by_name))
    if dev:
        files += sorted((ROOT / info.folder / DEV_FOLDER).glob("*.gsc"), key=by_name)
    return files


def map_version(info):
    """The version string the entry script passes to practice_main."""
    m = re.search(r'practice_main\s*\(.*,\s*"([^"]*)"\s*\)\s*;', code_of_strings_kept(ROOT / info.entry / info.entry_file))
    if not m:
        raise BuildError(f"no practice_main(..., \"<version>\") in {info.entry}/{info.entry_file}.")
    return m.group(1)


def is_dev_version(version):
    return "dev" in version.lower()


def project_text(path, dev):
    """A source file's text as the build uses it: in a dev build the PRAC_DEV marker line is turned on."""
    text = read_text(path)
    if dev:
        text = re.sub(r"(?m)^[ \t]*" + re.escape(DEV_MARKER) + r"[ \t]*$", DEV_DEFINE, text)
    return text


def fail_on(problems, message):
    for p in problems:
        print("ERROR " + p)
    if problems:
        raise BuildError(message)


def check_folders(files, info):
    """The core never includes or names map code, and a map never includes another map's folder."""
    problems = []
    for f in files:
        is_core = rel(f).startswith(CORE + "\\")
        for m in re.finditer(r"(?m)^\s*#(?:include|inline)\s+scripts\\zm\\(\w+)\\", read_text(f)):
            folder = m.group(1)
            if is_core and folder != CORE:
                problems.append(f"{rel(f)} (core) includes the map folder {folder}")
            elif not is_core and folder in MAP_FOLDERS and folder != info.folder:
                problems.append(f"{rel(f)} includes another map's folder {folder}")
        hit = is_core and re.search(r"maps\\mp\\zm_\w+", code_of(f))
        if hit:
            problems.append(f"{rel(f)} (core) names the map script {hit.group(0)}")
    fail_on(problems, "folder rule broken.")


def check_includes(files):
    """Each file #includes the project files whose functions it calls (Plutonium compiles a
    source install file by file), and no function is defined twice."""
    owner, code = {}, {}
    for f in files:
        code[f] = code_of(f)
        for m in re.finditer(r"(?m)^([A-Za-z_]\w*)\s*\([^;{]*\)\s*$", code[f]):
            name = m.group(1)
            if owner.get(name, f) != f:
                raise BuildError(f"{name}() is defined in both {rel(owner[name])} and {rel(f)}.")
            owner[name] = f
    problems = []
    for f in files:
        included = set(re.findall(r"(?m)^\s*#include\s+scripts\\zm\\(\w+(?:\\\w+)+)\s*;", read_text(f)))
        missing = set()
        unqualified = re.sub(r"[\w\\]+::\w+", "", code[f])  # maps\...::name names its own script
        for m in re.finditer(r"::(\w+)|\b(\w+)\s*\(", unqualified):
            name = m.group(1) or m.group(2)
            if owner.get(name, f) == f:
                continue
            target = rel(owner[name])[:-len(".gsc")]
            if target not in included and target not in missing:
                missing.add(target)
                problems.append(f"{rel(f)} calls {name}() but does not #include scripts\\zm\\{target}")
    fail_on(problems, "missing project #includes.")


# ---------------------------------------------------------------- compiling
def run_gsc_tool(gsc_tool, folder, file, line_map=None):
    """Compiles file (relative to folder) and returns the compiled file. With a line_map
    (from join_sources), errors name the source file and line."""
    proc = subprocess.run([gsc_tool, "--mode", "comp", "--game", "t6", "--system", "pc", str(file)],
                          cwd=str(folder), capture_output=True, text=True, errors="replace")
    for text in (proc.stdout + proc.stderr).splitlines():
        if not text.startswith("[ERROR]"):
            continue
        m = re.match(r"^\[ERROR\]:\w+:[^:]+:(\d+):(\d+): (.*)$", text)
        if line_map and m:
            text = f"ERROR {source_line(line_map, int(m.group(1)))}:{m.group(2)}: {m.group(3)}"
        print(text)
    if proc.returncode != 0:
        raise BuildError(f"gsc-tool could not compile {file}.")
    return Path(folder) / "compiled" / "t6" / Path(str(file).replace("\\", "/")).name


def string_area(compiled):
    """Bytes before the code segment (GSC_OBJ.cseg_offset), which must stay under STRING_LIMIT."""
    return int.from_bytes(Path(compiled).read_bytes()[20:24], "little")


def kb(size):
    return f"{size / 1024:.1f} KB"


# ---------------------------------------------------------------- source form
def build_source_form(info, files, gsc_tool, map_build, dev):
    """Compiles every file on its own from a copy laid out like the game's storage/t6 folder,
    which is returned (a -source install copies from it)."""
    source_dir = map_build / "source"
    if source_dir.exists():
        shutil.rmtree(source_dir)
    folders = [info.entry, CORE, info.folder]
    if dev and (ROOT / info.folder / DEV_FOLDER).is_dir():
        folders.append(info.folder + "/" + DEV_FOLDER)
    for folder in folders:
        target = source_dir / "scripts" / "zm" / folder
        target.mkdir(parents=True)
        for p in (ROOT / folder).iterdir():
            if p.is_file() and p.suffix in (".gsc", ".gsh"):
                (target / p.name).write_text(project_text(p, dev), encoding="utf-8", newline="\n")
    for f in files:
        run_gsc_tool(gsc_tool, source_dir, "scripts\\zm\\" + rel(f))
    print(f"[{info.name}] Checked {len(files)} source files")
    return source_dir


# ---------------------------------------------------------------- release form
def join_sources(files, out_file, info, dev):
    """Joins files into out_file: every vanilla #include once at the top, then each project
    header (#inline) once, then each file. Project #include and #inline lines become blank, so
    lines keep their place. Returns the line map: (file, first line, line count) per file."""
    includes, headers, bodies = [], [], []
    for f in files:
        body = project_text(f, dev).splitlines()
        assert_ascii(f, body)
        for i, line in enumerate(body):
            m = re.match(r"^\s*#include\s+(\S+?)\s*;", line)
            if m:
                if not m.group(1).startswith("scripts\\zm\\") and m.group(1) not in includes:
                    includes.append(m.group(1))
                body[i] = ""
                continue
            m = re.match(r"^\s*#inline\s+scripts\\zm\\(\w+\\\w+)\s*;", line)
            if m:
                if m.group(1) not in headers:
                    headers.append(m.group(1))
                body[i] = ""
        bodies.append((rel(f), body))

    out = [f"// Generated by build.py from {info.entry}\\{info.entry_file},{CORE}\\ and {info.folder}\\. Do not edit."]
    out += [f"#include {path};" for path in includes]
    for header in headers:
        header_file = ROOT / (header.replace("\\", "/") + ".gsh")
        lines = project_text(header_file, dev).splitlines()
        assert_ascii(header_file, lines)
        out += ["", f"// ===== {header}.gsh ====="] + lines
    line_map = []
    for name, body in bodies:
        out += ["", f"// ===== {name} ====="]
        line_map.append((name, len(out) + 1, len(body)))
        out += body
    Path(out_file).write_text("\n".join(out) + "\n", encoding="ascii", newline="\n")
    return line_map


def assert_ascii(path, lines):
    for i, line in enumerate(lines):
        if re.search(r"[^\x00-\x7F]", line):
            raise BuildError(f"{rel(path)}:{i + 1}: non-ASCII character.")


def source_line(line_map, line):
    """'origins_menu\\prewind.gsc:120' for a line of the joined file."""
    for name, start, count in line_map:
        if start <= line < start + count:
            return f"{name}:{line - start + 1}"
    return f"joined file:{line}"


def build_release(info, files, opts, map_build, dev):
    """Joins and compiles the release, shortened unless opts.full. Returns (compiled file,
    shorten report or None)."""
    joined_dir = map_build if opts.full else map_build / "full"
    joined_dir.mkdir(parents=True, exist_ok=True)
    joined = joined_dir / info.entry_file
    line_map = join_sources(files, joined, info, dev)
    if not dev and any(DEV_DEFINE in line for line in joined.read_text(encoding="ascii").splitlines() if not line.lstrip().startswith("//")):
        raise BuildError(f"{joined} is a public build but turns PRAC_DEV on.")
    compiled = run_gsc_tool(opts.gsc_tool, joined_dir, info.entry_file, line_map)
    full_size = string_area(compiled)
    if opts.full:
        print(f"[{info.name}] Built {compiled} (full names, string area {kb(full_size)} of 64)")
        if full_size >= STRING_LIMIT:
            print(f"[{info.name}] WARNING: past 64 KB, this script will not load. Build without -full.")
        return compiled, None

    try:
        text, report = shorten.shorten(joined.read_text(encoding="ascii"), opts.outside)
    except ValueError as error:
        raise BuildError(f"shorten.py: {error}")
    short = map_build / info.entry_file
    short.write_text(text, encoding="ascii", newline="\n")
    write_names(report, map_build / "names.txt")
    compiled = run_gsc_tool(opts.gsc_tool, map_build, info.entry_file, line_map)
    size = string_area(compiled)
    if report["outside"]:
        what = f"{len(report['strings'])} flag/notify strings, {len(report['fields'])} fields (from {report['outside']})"
    else:
        what = "no strings or fields (no ..\\t6-scripts-main and no shorten_owned.txt)"
    print(f"[{info.name}] Built {compiled}: {len(report['functions'])} functions, {report['locals']} local names, {what} renamed, "
          f"string area {kb(full_size)} -> {kb(size)} of 64 (saved {kb(full_size - size)})")
    if size >= STRING_LIMIT:
        raise BuildError(f"{compiled} is past 64 KB of strings and will not load.")
    return compiled, report


def write_names(report, path):
    """The short name of every renamed function, string and field, for reading script errors."""
    names = ["# Short name <- source name: functions, then flag/notify strings, then fields. Locals are a, b, c... per function."]
    names += [f"{new} <- {old}" for old, new in report["functions"].items()]
    names += [f'"{new}" <- "{old}"' for old, new in report["strings"].items()]
    names += [f".{new} <- .{old}" for old, new in report["fields"].items()]
    path.write_text("\n".join(names) + "\n", encoding="ascii", newline="\n")


# ---------------------------------------------------------------- installing
def copy_verified(src, dst):
    Path(dst).parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)
    if hashlib.sha256(Path(src).read_bytes()).digest() != hashlib.sha256(Path(dst).read_bytes()).digest():
        raise BuildError(f"the copy differs from the build: {dst}")


def share(info, compiled, share_dir):
    """Copies the release to the share folder under its entry name, over the last one."""
    if share_dir is None or string_area(compiled) >= STRING_LIMIT:
        return
    copy_verified(compiled, share_dir / info.entry_file)
    print(f"[{info.name}] Copied the build to {share_dir / info.entry_file}")


def retire_old_menu(old, backup):
    """A menu.gsc from an old version would load a second menu: it moves into build/."""
    if old.exists():
        backup.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(str(old), str(backup))
        print(f"Moved the old {old} to {backup}")


def install(info, compiled, source_dir, opts, map_build):
    """Installs the release (or with opts.source the plain sources) and backs up the entry
    script it replaces to build/<map>/previous-<entry>."""
    entry = opts.deploy_dir / info.entry / info.entry_file
    if entry.exists():
        shutil.copy2(entry, map_build / f"previous-{info.entry_file}")
        print(f"[{info.name}] Backed up the installed {info.entry}/{info.entry_file} to build/{info.name}/previous-{info.entry_file}")
    retire_old_menu(opts.deploy_dir / info.entry / "menu.gsc", map_build / "previous-menu.gsc")
    if not opts.source:
        copy_verified(compiled, entry)
        print(f"[{info.name}] Installed {entry} (SHA-256 verified)")
        return
    # Whole folders are replaced, so a deleted source file does not stay installed.
    # The map folder's copy holds its dev folder only in a dev build.
    for folder in (CORE, info.folder):
        installed = opts.deploy_dir / folder
        if installed.exists():
            shutil.rmtree(installed)
        shutil.copytree(source_dir / "scripts" / "zm" / folder, installed)
    copy_verified(source_dir / "scripts" / "zm" / info.entry / info.entry_file, entry)
    print(f"[{info.name}] Installed the source files in {opts.deploy_dir} ({info.entry}/{info.entry_file}, {CORE}/, {info.folder}/)")


def build_tools(opts):
    """Each z_tools script is its own script, compiled from a copy in build/z_tools."""
    tools_build = BUILD_DIR / "z_tools"
    tools_build.mkdir(parents=True, exist_ok=True)
    for tool in sorted((ROOT / "z_tools").glob("*.gsc"), key=lambda p: p.name.lower()):
        shutil.copy2(tool, tools_build)
        compiled = run_gsc_tool(opts.gsc_tool, tools_build, tool.name)
        print(f"Built {compiled}")
        if opts.deploy_dir:
            copy_verified(compiled, opts.deploy_dir / tool.name)
            print(f"Installed {opts.deploy_dir / tool.name}")


# ---------------------------------------------------------------- main
def build_map(info, opts):
    """Checks and builds one map in both forms, shares the release and installs it with -deploy.
    Returns the shorten report (None with -full or -source)."""
    map_build = BUILD_DIR / info.name
    map_build.mkdir(parents=True, exist_ok=True)
    version = map_version(info)
    dev = is_dev_version(version) and not opts.public
    dev_files = sorted((ROOT / info.folder / DEV_FOLDER).glob("*.gsc"))
    if dev:
        print(f"[{info.name}] Dev build (version \"{version}\"): {len(dev_files)} dev files, PRAC_DEV on")
    else:
        print(f"[{info.name}] Public build (version \"{version}\"{', -public' if opts.public else ''}): no dev files, PRAC_DEV off")
    files = map_sources(info, dev)
    check_folders(files, info)
    check_includes(files)
    source_dir = build_source_form(info, files, opts.gsc_tool, map_build, dev)
    compiled, report = build_release(info, files, opts, map_build, dev)
    share(info, compiled, opts.share_dir)
    if opts.deploy_dir:
        install(info, compiled, source_dir, opts, map_build)
    return report


def parse_args(argv):
    argv = [a.lower() if a.startswith("-") else a for a in argv]  # -Map, -map and --map alike
    parser = argparse.ArgumentParser(prog="build.py", description="Builds the practice menu of each map.", allow_abbrev=False)
    parser.add_argument("-map", "--map", nargs="+", default=[], metavar="MAP", help="maps by name or letters (todmb), default all")
    parser.add_argument("-deploy", "--deploy", action="store_true", help="install into the deploy folder")
    parser.add_argument("-deploy-dir", "--deploy-dir", metavar="PATH", help="the game's scripts/zm folder")
    parser.add_argument("-source", "--source", action="store_true", help="install the plain sources instead of the release")
    parser.add_argument("-full", "--full", action="store_true", help="release with the source names (no shorten.py)")
    parser.add_argument("-tools", "--tools", action="store_true", help="also build z_tools/*.gsc")
    parser.add_argument("-public", "--public", action="store_true", help="public build whatever the version says (no dev files)")
    return parser.parse_args(argv)


def main(argv):
    args = parse_args(argv)
    full = args.full or args.source
    outside = None
    if not full:
        # The workspace beside this repo knows what the game names, CI reads shorten_owned.txt.
        outside = shorten.Outside.from_workspace() or shorten.Outside.from_file()
        if outside is None:
            print("WARNING: no ..\\t6-scripts-main and no shorten_owned.txt: fields and flag strings keep their names.")
    opts = Options(gsc_tool=find_gsc_tool(), full=full, public=args.public, source=args.source,
                   deploy_dir=find_deploy_dir(args.deploy_dir) if args.deploy else None,
                   share_dir=local_setting("T6_SHARE_DIR", "share_dir"), outside=outside)
    BUILD_DIR.mkdir(parents=True, exist_ok=True)

    reports = [build_map(info, opts) for info in select_maps(args.map)]
    if outside is not None and outside.source == "workspace":
        project = [p for folder in [CORE] + MAP_FOLDERS + [m.entry for m in MAPS] for p in (ROOT / folder).glob("*.gs[ch]")]
        if shorten.update_owned_file(reports, project):
            print("Updated shorten_owned.txt: commit it with the sources, CI renames the names it lists.")
    if opts.deploy_dir:
        retire_old_menu(opts.deploy_dir / "menu.gsc", BUILD_DIR / "previous-root-menu.gsc")
    if args.tools:
        build_tools(opts)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except BuildError as error:
        print(f"BUILD FAILED: {error}")
        sys.exit(1)
