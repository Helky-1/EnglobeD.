#!/usr/bin/env python3
"""Static coherence checks for Englobed Package.swift / project.yml / Sources.

Run with: python3 -I scripts/verify-static.py
Prints OK on success; file:line diagnostics on failure (exit != 0).
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

REMOVED_MODULES = frozenset(
    {
        "TraktService",
        "SimklService",
        "AniListService",
        "MALService",
        "LastFmService",
        "WetrakrService",
        "CoreTrackerAuth",
        "PublicMetaDBService",
        "SeerService",
        "ProviderShare",
        "FeatureShareOnboarding",
        "MediaTransportCore",
        "MediaTransportFTP",
        "MediaTransportHTTP",
        "MediaTransportNFS",
        "MediaTransportSFTP",
        "MediaTransportSMB",
        "MediaTransportWebDAV",
        "TransportNFS",
        "ProviderPlex",
        "ProviderJellyfin",
        "ProviderSilo",
        "ProviderSubsonic",
        "FeatureMusic",
        "MediaDownloads",
        "FeatureSyncCloud",
        "FeatureSyncSetup",
        "DiscNavigation",
        "CrashReporting",
        "AppShelliOS",
        "PlozziOS",
        "SMBClient",
        "AetherEngineSMB",
    }
)

REMOVED_PROVIDER_CASES = frozenset(
    {".plex", ".jellyfin", ".emby", ".silo", ".subsonic", ".mediaShare"}
)

# Generous Apple / Swift toolchain modules — prefer false negatives over CI noise.
KNOWN_SYSTEM_MODULES = frozenset(
    {
        "Swift",
        "Combine",
        "Observation",
        "RegexBuilder",
        "Synchronization",
        "Atomics",
        "Collections",
        "OrderedCollections",
        "DequeModule",
        "HeapModule",
        "BitCollections",
        "HashTreeCollections",
        "SystemPackage",
        "System",
        "Testing",
        "XCTest",
        "Cxx",
        "CxxStdlib",
        "Foundation",
        "FoundationNetworking",
        "FoundationXML",
        "CoreFoundation",
        "SwiftUI",
        "UIKit",
        "TVUIKit",
        "AppKit",
        "Cocoa",
        "AVFoundation",
        "AVFAudio",
        "AVKit",
        "CoreMedia",
        "CoreAudio",
        "CoreAudioTypes",
        "AudioToolbox",
        "AudioUnit",
        "MediaPlayer",
        "MediaAccessibility",
        "MediaToolbox",
        "VideoToolbox",
        "CoreVideo",
        "CoreImage",
        "CoreGraphics",
        "CoreText",
        "ImageIO",
        "QuartzCore",
        "Metal",
        "MetalKit",
        "MetalPerformanceShaders",
        "Accelerate",
        "simd",
        "Spatial",
        "Darwin",
        "Dispatch",
        "os",
        "OSLog",
        "Network",
        "NetworkExtension",
        "CryptoKit",
        "CryptoTokenKit",
        "Security",
        "LocalAuthentication",
        "AuthenticationServices",
        "CommonCrypto",
        "MachO",
        "zlib",
        "Compression",
        "Glibc",
        "Musl",
        "SQLite3",
        "sqlite3",
        "notify",
        "dnssd",
        "TVServices",
        "TVMLKit",
        "WidgetKit",
        "AppIntents",
        "AppIntentsCore",
        "Intents",
        "UniformTypeIdentifiers",
        "CoreData",
        "CloudKit",
        "StoreKit",
        "WebKit",
        "MapKit",
        "GameController",
        "GameplayKit",
        "SpriteKit",
        "SceneKit",
        "ModelIO",
        "ARKit",
        "RealityKit",
        "Photos",
        "PhotosUI",
        "Contacts",
        "ContactsUI",
        "EventKit",
        "MessageUI",
        "MultipeerConnectivity",
        "NaturalLanguage",
        "ShazamKit",
        "Speech",
        "Vision",
        "VisionKit",
        "CoreML",
        "CreateML",
        "BackgroundTasks",
        "UserNotifications",
        "PushKit",
        "CallKit",
        "CarPlay",
        "HomeKit",
        "HealthKit",
        "CoreLocation",
        "CoreBluetooth",
        "CoreMotion",
        "CoreNFC",
        "ExternalAccessory",
        "IOKit",
        "OpenGLES",
        "GLKit",
        "MetricKit",
        "ObjectiveC",
        "_Concurrency",
        "_StringProcessing",
        "_Differentiation",
    }
)

# XcodeGen / hosted-test modules that are not SwiftPM targets.
KNOWN_XCODE_MODULES = frozenset(
    {
        "PlozzFocusHost",
        "FocusHost",
        "Englobed",
        "Plozz",
    }
)

IMPORT_RE = re.compile(
    r"^(?:@\w+\s+)*import\s+(?:(?:struct|class|enum|protocol|typealias|func|var|let)\s+)?(\w+)"
)
PRODUCT_DEP_RE = re.compile(
    r'\.product\(\s*name:\s*"([^"]+)"\s*,\s*package:\s*"([^"]+)"'
)
TARGET_NAME_RE = re.compile(
    r'\.(?:target|testTarget|executableTarget|binaryTarget)\(\s*name:\s*"([^"]+)"'
)
LIBRARY_PRODUCT_RE = re.compile(
    r'\.library\(\s*name:\s*"([^"]+)"\s*,\s*(?:type:\s*\.[^,]+,\s*)?targets:\s*\[([^\]]*)\]',
    re.DOTALL,
)
STRING_RE = re.compile(r'"([^"]+)"')
PACKAGE_PATH_RE = re.compile(r'\.package\(\s*path:\s*"([^"]+)"')
PACKAGE_URL_RE = re.compile(r'\.package\([^)]*?url:\s*"([^"]+)"', re.DOTALL)
PACKAGE_ID_FROM_URL_RE = re.compile(r"/([^/]+?)(?:\.git)?$")

# Strings that appear inside target() blocks but are not dependencies.
IGNORE_DEP_STRINGS = frozenset(
    {
        "COPYING",
        "UPSTREAM.json",
        "FreeType-LICENSE.txt",
        "HarfBuzz-LICENSE.txt",
        "FriBidi-LICENSE.txt",
        "libunibreak-LICENSE.txt",
        "DolbyVisionFelCurves",
        "TrueHDObjectAudio",
        "DTSXObjectAudio",
        "DualLayerDolbyVision",
    }
)


class Failure:
    __slots__ = ("path", "line", "message")

    def __init__(self, path: Path, line: int, message: str) -> None:
        self.path = path
        self.line = line
        self.message = message

    def format(self) -> str:
        try:
            rel = self.path.relative_to(ROOT)
        except ValueError:
            rel = self.path
        return f"{rel}:{self.line}: {self.message}"


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def line_no(text: str, index: int) -> int:
    return text.count("\n", 0, index) + 1


def is_code_line(line: str) -> bool:
    stripped = line.strip()
    if not stripped:
        return False
    if stripped.startswith("//"):
        return False
    if stripped.startswith("/*") or stripped.startswith("*") or stripped.startswith("*/"):
        return False
    return True


def package_identity_from_url(url: str) -> str:
    m = PACKAGE_ID_FROM_URL_RE.search(url.rstrip("/"))
    return m.group(1) if m else url


def parse_local_package(pkg_swift: Path) -> tuple[set[str], set[str], set[str]]:
    """Return (targets, products, package_idents) for a Package.swift."""
    text = read_text(pkg_swift)
    targets = {m.group(1) for m in TARGET_NAME_RE.finditer(text)}
    products = {m.group(1) for m in LIBRARY_PRODUCT_RE.finditer(text)}
    idents: set[str] = set()
    for m in PACKAGE_PATH_RE.finditer(text):
        idents.add(Path(m.group(1)).name)
    for m in PACKAGE_URL_RE.finditer(text):
        idents.add(package_identity_from_url(m.group(1)))
    return targets, products, idents


def parse_root_package() -> dict:
    path = ROOT / "Package.swift"
    text = read_text(path)
    targets: dict[str, int] = {}
    for m in TARGET_NAME_RE.finditer(text):
        targets[m.group(1)] = line_no(text, m.start(1))

    products: dict[str, tuple[list[str], int]] = {}
    for m in LIBRARY_PRODUCT_RE.finditer(text):
        name = m.group(1)
        target_names = STRING_RE.findall(m.group(2))
        products[name] = (target_names, line_no(text, m.start(1)))

    packages: set[str] = set()
    for m in PACKAGE_PATH_RE.finditer(text):
        packages.add(Path(m.group(1)).name)
    for m in PACKAGE_URL_RE.finditer(text):
        packages.add(package_identity_from_url(m.group(1)))

    external_products: dict[str, str] = {}
    external_targets: set[str] = set()
    for pkg_dir in sorted((ROOT / "Packages").glob("*")):
        pkg_swift = pkg_dir / "Package.swift"
        if not pkg_swift.is_file():
            continue
        tnames, pnames, idents = parse_local_package(pkg_swift)
        packages.add(pkg_dir.name)
        packages.update(idents)
        for p in pnames:
            external_products[p] = pkg_dir.name
        external_targets.update(tnames)
        # Transitive products from nested Package.swift dependencies are named
        # explicitly when imported (AetherEngine via AetherEngineFeatures).
        for nested in idents:
            # Best-effort: if the nested package is also vendored locally, scan it.
            nested_path = ROOT / "Packages" / nested / "Package.swift"
            if nested_path.is_file():
                nt, np, _ = parse_local_package(nested_path)
                external_targets.update(nt)
                for p in np:
                    external_products.setdefault(p, nested)

    # Known upstream products re-exported / imported by Englobed.
    for name in (
        "AetherEngine",
        "AetherEngineFeatures",
        "AetherFFmpegBuild",
        "Dovi",
        "TrueHD",
        "StremioKit",
        "TwitchKit",
        "EnglobeDCore",
    ):
        external_products.setdefault(name, name)

    # Parse dependencies with a lightweight state machine over target blocks.
    deps_by_target: dict[str, list[tuple[str, str, int]]] = {}
    # Match each target's dependencies: [...] cubically — find name then deps.
    for m in re.finditer(
        r'\.(?:target|testTarget|executableTarget)\(\s*name:\s*"([^"]+)"',
        text,
    ):
        tname = m.group(1)
        # Look ahead for dependencies: [ ... ] before the next top-level .target /
        # closing of this call. Bound the search window.
        window = text[m.end() : m.end() + 4000]
        dm = re.search(r"dependencies:\s*\[", window)
        if not dm:
            deps_by_target[tname] = []
            continue
        start = dm.end()
        depth = 1
        i = start
        while i < len(window) and depth:
            ch = window[i]
            if ch == "[":
                depth += 1
            elif ch == "]":
                depth -= 1
            i += 1
        block = window[start : i - 1]
        block_abs = m.end() + start
        entries: list[tuple[str, str, int]] = []
        for pm in PRODUCT_DEP_RE.finditer(block):
            entries.append(
                ("product", pm.group(1), line_no(text, block_abs + pm.start(1)))
            )
            entries.append(
                (
                    "product_package",
                    pm.group(2),
                    line_no(text, block_abs + pm.start(2)),
                )
            )
        for sm in re.finditer(r'\.target\(\s*name:\s*"([^"]+)"', block):
            entries.append(
                ("target", sm.group(1), line_no(text, block_abs + sm.start(1)))
            )
        # Bare string dependencies (not inside .product / .target / resources).
        # Remove .product(...) and .target(...) spans first.
        cleaned = PRODUCT_DEP_RE.sub("", block)
        cleaned = re.sub(r'\.target\(\s*name:\s*"[^"]+"[^)]*\)', "", cleaned)
        cleaned = re.sub(r"\.product\([^)]*\)", "", cleaned)
        for sm in re.finditer(r'"([^"]+)"', cleaned):
            dep = sm.group(1)
            if dep in IGNORE_DEP_STRINGS:
                continue
            # Skip path-like or resource-like strings.
            if "/" in dep or dep.endswith((".txt", ".json", ".md", ".c", ".h")):
                continue
            entries.append(("target", dep, line_no(text, block_abs + sm.start(1))))
        deps_by_target[tname] = entries

    return {
        "path": path,
        "text": text,
        "targets": targets,
        "products": products,
        "packages": packages,
        "external_products": external_products,
        "external_targets": external_targets,
        "deps_by_target": deps_by_target,
    }


def allowed_import_names(pkg: dict) -> set[str]:
    names = set(KNOWN_SYSTEM_MODULES)
    names.update(KNOWN_XCODE_MODULES)
    names.update(pkg["targets"])
    names.update(pkg["products"])
    names.update(pkg["external_products"])
    names.update(pkg["external_targets"])
    # Binary libass stack is imported as Libass etc.
    names.update(
        {
            "Libass",
            "Libfreetype",
            "Libfribidi",
            "Libharfbuzz",
            "Libunibreak",
            "AetherEngine",
            "AetherEngineFeatures",
            "StremioKit",
            "TwitchKit",
            "EnglobeDCore",
        }
    )
    return names


def iter_swift_files() -> list[Path]:
    files: list[Path] = []
    for base in ("Sources", "Tests", "App"):
        root = ROOT / base
        if root.is_dir():
            files.extend(p for p in root.rglob("*.swift") if p.is_file())
    return files


def check_imports(
    pkg: dict, failures: list[Failure], file_lines: dict[Path, list[str]]
) -> None:
    allowed = allowed_import_names(pkg)
    for path, lines in file_lines.items():
        for i, line in enumerate(lines, 1):
            if not is_code_line(line):
                continue
            m = IMPORT_RE.match(line.strip())
            if not m:
                continue
            name = m.group(1)
            if name in REMOVED_MODULES:
                failures.append(
                    Failure(path, i, f"import of removed module '{name}'")
                )
            elif name not in allowed:
                failures.append(
                    Failure(
                        path,
                        i,
                        f"import '{name}' is not a Package.swift target/product "
                        f"or known system module",
                    )
                )


def check_package_graph(pkg: dict, failures: list[Failure]) -> None:
    targets = pkg["targets"]
    products = pkg["products"]
    packages = {p for p in pkg["packages"]} | {p.lower() for p in pkg["packages"]}
    path = pkg["path"]

    known_products = (
        set(products)
        | set(pkg["external_products"])
        | {
            "AetherEngine",
            "AetherEngineFeatures",
            "StremioKit",
            "TwitchKit",
            "EnglobeDCore",
            "Dovi",
            "TrueHD",
            "AetherFFmpegBuild",
        }
    )

    for prod, (tnames, line) in products.items():
        for t in tnames:
            if t not in targets:
                failures.append(
                    Failure(
                        path,
                        line,
                        f"product '{prod}' references missing target '{t}'",
                    )
                )

    for tname, entries in pkg["deps_by_target"].items():
        seen: set[tuple[str, str]] = set()
        for kind, dep, line in entries:
            key = (kind, dep)
            if key in seen:
                continue
            seen.add(key)
            if kind == "product":
                if dep not in known_products and dep not in targets:
                    failures.append(
                        Failure(
                            path,
                            line,
                            f"target '{tname}' depends on missing product '{dep}'",
                        )
                    )
            elif kind == "product_package":
                if dep not in packages and dep.lower() not in packages:
                    failures.append(
                        Failure(
                            path,
                            line,
                            f"target '{tname}' .product package '{dep}' is not declared",
                        )
                    )
            elif kind == "target":
                if dep in REMOVED_MODULES:
                    failures.append(
                        Failure(
                            path,
                            line,
                            f"target '{tname}' depends on removed module '{dep}'",
                        )
                    )
                elif dep not in targets and dep not in known_products:
                    failures.append(
                        Failure(
                            path,
                            line,
                            f"target '{tname}' depends on missing target/product '{dep}'",
                        )
                    )


def check_project_yml(pkg: dict, failures: list[Failure]) -> None:
    path = ROOT / "project.yml"
    if not path.is_file():
        return
    text = read_text(path)
    lines = text.splitlines()

    package_keys: set[str] = set()
    for i, line in enumerate(lines):
        if line.strip() == "packages:":
            j = i + 1
            while j < len(lines):
                child = lines[j]
                if child and not child[0].isspace():
                    break
                m = re.match(r"^  ([A-Za-z0-9_.-]+):\s*$", child)
                if m:
                    package_keys.add(m.group(1))
                j += 1
            break

    # Also collect XcodeGen target names (test hosts, etc.).
    xcode_targets: set[str] = set()
    in_targets = False
    for line in lines:
        if line.strip() == "targets:":
            in_targets = True
            continue
        if in_targets:
            if line and not line[0].isspace() and line.strip() not in {"", "schemes:", "schemes"}:
                if not line.startswith(" ") and line.strip().endswith(":"):
                    # top-level key after targets
                    if line.strip() != "schemes:" and not line.startswith(" "):
                        if line.split(":")[0] not in {"schemes"}:
                            pass
            m = re.match(r"^  ([A-Za-z0-9_.-]+):\s*$", line)
            if m and in_targets:
                xcode_targets.add(m.group(1))
            if line.startswith("schemes:"):
                in_targets = False

    known_packages = package_keys | set(pkg["packages"]) | {
        "Plozz",
        "StremioKit",
        "TwitchKit",
        "EnglobeDCore",
        "AetherEngine",
        "AetherEngineFeatures",
    }
    known_products = (
        set(pkg["products"])
        | set(pkg["external_products"])
        | set(pkg["targets"])
        | xcode_targets
        | KNOWN_XCODE_MODULES
        | {
            "AetherEngine",
            "AetherEngineFeatures",
            "StremioKit",
            "TwitchKit",
            "EnglobeDCore",
            "AppShell",
            "FeatureLiveTV",
            "FeaturePlayback",
            "EnginePlozzigen",
        }
    )

    for i, line in enumerate(lines, 1):
        if not is_code_line(line) and line.strip().startswith("#"):
            continue
        m = re.search(r"package:\s*([A-Za-z0-9_.-]+)", line)
        if m and m.group(1) not in known_packages:
            failures.append(
                Failure(
                    path,
                    i,
                    f"project.yml references missing package '{m.group(1)}'",
                )
            )
        m = re.search(r"product:\s*([A-Za-z0-9_.-]+)", line)
        if m and m.group(1) not in known_products:
            failures.append(
                Failure(
                    path,
                    i,
                    f"project.yml references missing product '{m.group(1)}'",
                )
            )
        m = re.search(r"target:\s*([A-Za-z0-9_.-]+)", line)
        if m and m.group(1) not in known_products and m.group(1) not in xcode_targets:
            # Soft: only flag if it looks like a removed module.
            if m.group(1) in REMOVED_MODULES:
                failures.append(
                    Failure(
                        path,
                        i,
                        f"project.yml references removed target '{m.group(1)}'",
                    )
                )


def check_removed_module_mentions(
    failures: list[Failure], file_lines: dict[Path, list[str]]
) -> None:
    """Fail on non-comment removed-module identifiers in Package.swift / project.yml,
    and on import / dependency-like strings in Sources/Tests/App.
    """
    removed_re = {
        name: re.compile(rf"\b{re.escape(name)}\b") for name in REMOVED_MODULES
    }
    import_re = {
        name: re.compile(rf"\bimport\s+{re.escape(name)}\b") for name in REMOVED_MODULES
    }
    string_re = {
        name: re.compile(rf'"{re.escape(name)}"') for name in REMOVED_MODULES
    }

    for rel in ("Package.swift", "project.yml"):
        path = ROOT / rel
        if not path.is_file():
            continue
        for i, line in enumerate(read_text(path).splitlines(), 1):
            if not is_code_line(line):
                continue
            if line.lstrip().startswith("#"):
                continue
            for name, rx in removed_re.items():
                if rx.search(line):
                    failures.append(
                        Failure(
                            path,
                            i,
                            f"removed module name '{name}' appears in {rel}",
                        )
                    )

    dep_hint = re.compile(r"product|target|dependencies|package|import", re.I)
    for path, lines in file_lines.items():
        for i, line in enumerate(lines, 1):
            if not is_code_line(line):
                continue
            for name in REMOVED_MODULES:
                if import_re[name].search(line):
                    failures.append(
                        Failure(path, i, f"removed module import '{name}'")
                    )
                elif string_re[name].search(line) and dep_hint.search(line):
                    failures.append(
                        Failure(
                            path,
                            i,
                            f"removed module name '{name}' in dependency-like string",
                        )
                    )


def check_undeclared_sources(pkg: dict, failures: list[Failure]) -> None:
    sources = ROOT / "Sources"
    if not sources.is_dir():
        return
    declared = set(pkg["targets"])
    for child in sorted(sources.iterdir()):
        if not child.is_dir() or child.name.startswith("."):
            continue
        if child.name not in declared:
            failures.append(
                Failure(
                    child,
                    1,
                    f"Sources/{child.name} is undeclared in Package.swift targets",
                )
            )
        if child.name in REMOVED_MODULES:
            failures.append(
                Failure(
                    child,
                    1,
                    f"Sources/{child.name} is a removed module that must not exist",
                )
            )


def check_provider_kind_switches(
    failures: list[Failure], file_lines: dict[Path, list[str]]
) -> None:
    case_line_re = re.compile(r"(?:^|\s)case\s+(.+?)(?::|where\b|$)")
    removed_case_re = {
        removed: re.compile(rf"(?:^|[\s,]){re.escape(removed)}(?=$|[\s,])")
        for removed in REMOVED_PROVIDER_CASES
    }
    for path, lines in file_lines.items():
        for i, line in enumerate(lines, 1):
            if not is_code_line(line) or "case" not in line:
                continue
            m = case_line_re.search(line)
            if not m:
                continue
            case_body = m.group(1)
            if "." not in case_body:
                continue
            for removed, rx in removed_case_re.items():
                # Match `.plex` but not `.plexGuid` / `.plexBIF` / `.plexDecision`.
                if rx.search(case_body):
                    failures.append(
                        Failure(
                            path,
                            i,
                            f"switch case references removed ProviderKind "
                            f"case '{removed}'",
                        )
                    )


def main() -> int:
    failures: list[Failure] = []
    pkg = parse_root_package()
    file_lines = {path: read_text(path).splitlines() for path in iter_swift_files()}
    check_package_graph(pkg, failures)
    check_project_yml(pkg, failures)
    check_undeclared_sources(pkg, failures)
    check_imports(pkg, failures, file_lines)
    check_removed_module_mentions(failures, file_lines)
    check_provider_kind_switches(failures, file_lines)

    seen: set[str] = set()
    unique: list[Failure] = []
    for f in failures:
        key = f.format()
        if key in seen:
            continue
        seen.add(key)
        unique.append(f)

    if unique:
        for f in unique:
            print(f.format(), file=sys.stderr)
        print(f"{len(unique)} failure(s)", file=sys.stderr)
        return 1

    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
