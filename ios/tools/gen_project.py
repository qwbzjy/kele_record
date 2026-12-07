#!/usr/bin/env python3
"""Generate ColaRecord.xcodeproj from the Swift sources on disk.

We do not have xcodegen/tuist on this machine, so this script keeps the
project file reproducible: every .swift/.c/.m under ios/ColaRecord is added
to the target automatically, and stable UUIDs are derived from file paths.

Usage:
    python3 ios/tools/gen_project.py
"""
from __future__ import annotations

import hashlib
import re
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent          # ios/
SRC_ROOT = ROOT / "ColaRecord"
PROJECT_DIR = ROOT / f"ColaRecord.xcodeproj"
TARGET_NAME = "ColaRecord"
BUNDLE_ID = "com.qwbzjy.colarecord"
DISPLAY_NAME = "可乐成长记"
DEPLOYMENT_TARGET = "17.0"

SOURCE_EXTS = {".swift", ".c", ".m"}
HEADER_EXTS = {".h"}
RESOURCE_EXTS = {".xcassets", ".storyboard", ".xib", ".ttf", ".otf", ".strings"}
IGNORED_NAMES = {".DS_Store", "Info.plist"}

FILE_TYPES = {
    ".swift": "sourcecode.swift",
    ".c": "sourcecode.c.c",
    ".m": "sourcecode.c.objc",
    ".h": "sourcecode.c.h",
    ".xcassets": "folder.assetcatalog",
    ".storyboard": "file.storyboard",
    ".xib": "file.xib",
    ".ttf": "file",
    ".otf": "file",
    ".strings": "text.plist.strings",
}


def uid(key: str) -> str:
    return hashlib.md5(key.encode("utf-8")).hexdigest()[:24].upper()


def quote(value: str) -> str:
    if re.fullmatch(r"[A-Za-z0-9_.]+", value):
        return value
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def collect() -> tuple[list[tuple[Path, str]], list[Path]]:
    """Return (files with kind, dirs) relative to ios/ColaRecord."""
    files: list[tuple[Path, str]] = []
    for path in sorted(SRC_ROOT.rglob("*")):
        if path.name in IGNORED_NAMES:
            continue
        if path.is_dir():
            if path.suffix.lower() in RESOURCE_EXTS:
                files.append((path.relative_to(SRC_ROOT), "resource"))
            continue
        ext = path.suffix.lower()
        if ext in SOURCE_EXTS:
            kind = "source"
        elif ext in HEADER_EXTS:
            kind = "header"
        elif ext in RESOURCE_EXTS:
            kind = "resource"
        else:
            continue
        files.append((path.relative_to(SRC_ROOT), kind))

    dirs: set[Path] = {Path(".")}
    for rel, _ in files:
        for parent in rel.parents:
            dirs.add(parent)
    return files, sorted(dirs, key=lambda p: (len(p.parts), str(p)))


def main() -> None:
    files, dirs = collect()

    file_ref = {rel: uid(f"fileref:{rel}") for rel, _ in files}
    build_file = {rel: uid(f"buildfile:{rel}") for rel, kind in files if kind != "header"}
    group_id = {rel: uid(f"group:{rel}") for rel in dirs}

    product_ref = uid("product:ColaRecord.app")
    project_id = uid("project")
    target_id = uid("target")
    main_group = uid("group:main")
    products_group = uid("group:products")
    sources_phase = uid("phase:sources")
    frameworks_phase = uid("phase:frameworks")
    resources_phase = uid("phase:resources")
    project_cfg_list = uid("cfglist:project")
    target_cfg_list = uid("cfglist:target")
    project_debug = uid("cfg:project:debug")
    project_release = uid("cfg:project:release")
    target_debug = uid("cfg:target:debug")
    target_release = uid("cfg:target:release")

    # ---- groups -----------------------------------------------------------
    children: dict[Path, list[tuple[str, Path]]] = defaultdict(list)
    for rel, kind in files:
        children[rel.parent].append(("file", rel))
    for rel in dirs:
        if rel != Path("."):
            children[rel.parent].append(("group", rel))

    def emit_group(rel: Path) -> list[str]:
        lines = []
        for kind, child in sorted(children[rel], key=lambda item: (item[0], item[1].name)):
            if kind == "group":
                lines.append(f"\t\t\t\t{group_id[child]} /* {child.name} */,")
            else:
                lines.append(f"\t\t\t\t{file_ref[child]} /* {child.name} */,")
        return lines

    group_sections = []
    for rel in dirs:
        gid = group_id[rel]
        name = "ColaRecord" if rel == Path(".") else rel.name
        path_value = "ColaRecord" if rel == Path(".") else rel.name
        path_line = f"\n\t\t\tpath = {quote(path_value)};"
        body = "\n".join(emit_group(rel))
        group_sections.append(
            f"\t\t{gid} /* {name} */ = {{\n"
            f"\t\t\tisa = PBXGroup;\n"
            f"\t\t\tchildren = (\n{body}\n\t\t\t);{path_line}\n"
            f"\t\t\tsourceTree = \"<group>\";\n"
            f"\t\t}};"
        )

    # ---- build files ------------------------------------------------------
    build_file_sections = []
    for rel, kind in files:
        if kind == "header":
            continue
        build_file_sections.append(
            f"\t\t{build_file[rel]} /* {rel.name} in {'Sources' if kind == 'source' else 'Resources'} */ = {{\n"
            f"\t\t\tisa = PBXBuildFile;\n"
            f"\t\t\tfileRef = {file_ref[rel]} /* {rel.name} */;\n"
            f"\t\t}};"
        )

    # ---- file references --------------------------------------------------
    file_ref_sections = []
    for rel, _ in files:
        ftype = FILE_TYPES.get(rel.suffix.lower(), "file")
        file_ref_sections.append(
            f"\t\t{file_ref[rel]} /* {rel.name} */ = {{\n"
            f"\t\t\tisa = PBXFileReference;\n"
            f"\t\t\tlastKnownFileType = {ftype};\n"
            f"\t\t\tpath = {quote(rel.name)};\n"
            f"\t\t\tsourceTree = \"<group>\";\n"
            f"\t\t}};"
        )

    product_section = (
        f"\t\t{product_ref} /* {TARGET_NAME}.app */ = {{\n"
        f"\t\t\tisa = PBXFileReference;\n"
        f"\t\t\texplicitFileType = wrapper.application;\n"
        f"\t\t\tincludeInIndex = 0;\n"
        f"\t\t\tpath = {TARGET_NAME}.app;\n"
        f"\t\t\tsourceTree = BUILT_PRODUCTS_DIR;\n"
        f"\t\t}};"
    )

    source_build_ids = "\n".join(
        f"\t\t\t\t{build_file[rel]} /* {rel.name} in Sources */,"
        for rel, kind in files if kind == "source"
    )
    resource_build_ids = "\n".join(
        f"\t\t\t\t{build_file[rel]} /* {rel.name} in Resources */,"
        for rel, kind in files if kind == "resource"
    )

    # ---- build settings ---------------------------------------------------
    project_settings_common = [
        "ALWAYS_SEARCH_USER_PATHS = NO;",
        "CLANG_ANALYZER_NONNULL = YES;",
        "CLANG_ENABLE_MODULES = YES;",
        "CLANG_ENABLE_OBJC_ARC = YES;",
        "COPY_PHASE_STRIP = NO;",
        "ENABLE_STRICT_OBJC_MSGSEND = YES;",
        "GCC_C_LANGUAGE_STANDARD = gnu11;",
        "GCC_NO_COMMON_BLOCKS = YES;",
        "IPHONEOS_DEPLOYMENT_TARGET = 17.0;",
        "SDKROOT = iphoneos;",
        "SWIFT_VERSION = 5.0;",
        "TARGETED_DEVICE_FAMILY = \"1\";",
    ]
    project_debug_settings = project_settings_common + [
        "DEBUG_INFORMATION_FORMAT = dwarf;",
        "ENABLE_TESTABILITY = YES;",
        "GCC_DYNAMIC_NO_PIC = NO;",
        "GCC_OPTIMIZATION_LEVEL = 0;",
        "GCC_PREPROCESSOR_DEFINITIONS = (\"DEBUG=1\", \"$(inherited)\");",
        "ONLY_ACTIVE_ARCH = YES;",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;",
        "SWIFT_OPTIMIZATION_LEVEL = \"-Onone\";",
    ]
    project_release_settings = project_settings_common + [
        "DEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";",
        "ENABLE_NS_ASSERTIONS = NO;",
        "SWIFT_COMPILATION_MODE = wholemodule;",
        "SWIFT_OPTIMIZATION_LEVEL = \"-O\";",
        "VALIDATE_PRODUCT = YES;",
    ]

    header_path = SRC_ROOT / "Support/Zip/ZipShim.h"
    bridging = []
    if header_path.exists():
        bridging.append(f'SWIFT_OBJC_BRIDGING_HEADER = {quote("ColaRecord/Support/Zip/ZipShim.h")};')
        bridging.append('OTHER_LDFLAGS = ("$(inherited)", "-lz");')

    info_plist = SRC_ROOT / "Resources/Info.plist"
    target_settings = [
        "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;",
        "CODE_SIGN_STYLE = Automatic;",
        "CURRENT_PROJECT_VERSION = 1;",
        'DEVELOPMENT_TEAM = "";',
        "ENABLE_PREVIEWS = YES;",
        f"IPHONEOS_DEPLOYMENT_TARGET = {DEPLOYMENT_TARGET};",
        'LD_RUNPATH_SEARCH_PATHS = ("$(inherited)", "@executable_path/Frameworks");',
        "MARKETING_VERSION = 1.0;",
        f"PRODUCT_BUNDLE_IDENTIFIER = {quote(BUNDLE_ID)};",
        "PRODUCT_NAME = \"$(TARGET_NAME)\";",
        "SWIFT_EMIT_LOC_STRINGS = YES;",
    ]

    if info_plist.exists():
        target_settings += [
            "GENERATE_INFOPLIST_FILE = NO;",
            f"INFOPLIST_FILE = {quote('ColaRecord/Resources/Info.plist')};",
        ]
    else:
        target_settings += [
            "GENERATE_INFOPLIST_FILE = YES;",
            f"INFOPLIST_KEY_CFBundleDisplayName = {quote(DISPLAY_NAME)};",
            'INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.lifestyle";',
            "INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;",
            "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;",
            "INFOPLIST_KEY_UILaunchScreen_Generation = YES;",
            'INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = UIInterfaceOrientationPortrait;',
        ]

    target_settings += bridging

    def config_block(cid: str, name: str, settings: list[str]) -> str:
        body = "\n".join(f"\t\t\t\t{line}" for line in settings)
        return (
            f"\t\t{cid} /* {name} */ = {{\n"
            f"\t\t\tisa = XCBuildConfiguration;\n"
            f"\t\t\tbuildSettings = {{\n{body}\n\t\t\t}};\n"
            f"\t\t\tname = {name};\n"
            f"\t\t}};"
        )

    project = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(build_file_sections)}
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{chr(10).join(file_ref_sections)}
{product_section}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{main_group} = {{
			isa = PBXGroup;
			children = (
				{group_id[Path('.')]} /* ColaRecord */,
				{products_group} /* Products */,
			);
			sourceTree = "<group>";
		}};
		{products_group} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{product_ref} /* {TARGET_NAME}.app */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
{chr(10).join(group_sections)}
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{target_id} /* {TARGET_NAME} */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {target_cfg_list} /* Build configuration list for PBXNativeTarget "{TARGET_NAME}" */;
			buildPhases = (
				{sources_phase} /* Sources */,
				{frameworks_phase} /* Frameworks */,
				{resources_phase} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = {TARGET_NAME};
			productName = {TARGET_NAME};
			productReference = {product_ref} /* {TARGET_NAME}.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{project_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1510;
				LastUpgradeCheck = 1510;
				TargetAttributes = {{
					{target_id} = {{
						CreatedOnToolsVersion = 15.1;
					}};
				}};
			}};
			buildConfigurationList = {project_cfg_list} /* Build configuration list for PBXProject "{TARGET_NAME}" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = {main_group};
			productRefGroup = {products_group} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{target_id} /* {TARGET_NAME} */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{resources_phase} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{resource_build_ids}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{source_build_ids}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
{config_block(project_debug, "Debug", project_debug_settings)}
{config_block(project_release, "Release", project_release_settings)}
{config_block(target_debug, "Debug", target_settings)}
{config_block(target_release, "Release", target_settings)}
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{project_cfg_list} /* Build configuration list for PBXProject "{TARGET_NAME}" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{project_debug} /* Debug */,
				{project_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{target_cfg_list} /* Build configuration list for PBXNativeTarget "{TARGET_NAME}" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{target_debug} /* Debug */,
				{target_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {project_id} /* Project object */;
}}
"""

    scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1510" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
            <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_id}" BuildableName="{TARGET_NAME}.app" BlueprintName="{TARGET_NAME}" ReferencedContainer="container:{TARGET_NAME}.xcodeproj"/>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
      <Testables/>
   </TestAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_id}" BuildableName="{TARGET_NAME}.app" BlueprintName="{TARGET_NAME}" ReferencedContainer="container:{TARGET_NAME}.xcodeproj"/>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_id}" BuildableName="{TARGET_NAME}.app" BlueprintName="{TARGET_NAME}" ReferencedContainer="container:{TARGET_NAME}.xcodeproj"/>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration="Debug"/>
   <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
"""

    (PROJECT_DIR / "xcshareddata" / "xcschemes").mkdir(parents=True, exist_ok=True)
    (PROJECT_DIR / "project.pbxproj").write_text(project, encoding="utf-8")
    (PROJECT_DIR / "xcshareddata" / "xcschemes" / f"{TARGET_NAME}.xcscheme").write_text(
        scheme, encoding="utf-8"
    )

    print(f"Wrote {PROJECT_DIR / 'project.pbxproj'}")
    print(f"  sources: {sum(1 for _, k in files if k == 'source')}")
    print(f"  resources: {sum(1 for _, k in files if k == 'resource')}")
    print(f"  headers: {sum(1 for _, k in files if k == 'header')}")
    print(f"  bridging header: {'yes' if header_path.exists() else 'no'}")


if __name__ == "__main__":
    main()
