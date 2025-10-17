#!/usr/bin/env python3
"""
Script to add RustBridge.swift and libzaplr_ax.dylib to Xcode project.
"""

import sys
import uuid
import re

def generate_uuid():
    """Generate a UUID in the format used by Xcode"""
    return uuid.uuid4().hex[:24].upper()

def add_file_to_xcode_project(pbxproj_path, file_path, file_name, file_type, target_name="ZAPLR"):
    """Add a file to an Xcode project.pbxproj file"""

    with open(pbxproj_path, 'r') as f:
        content = f.read()

    # Generate UUIDs for the file
    file_ref_uuid = generate_uuid()
    build_file_uuid = generate_uuid()

    # Determine which section to add to based on file type
    if file_type == "sourcecode.swift":
        # Swift source file
        file_ref_section = f'\t\t{file_ref_uuid} /* {file_name} */ = {{isa = PBXFileReference; lastKnownFileType = {file_type}; path = {file_name}; sourceTree = "<group>"; }};\n'
        build_file_section = f'\t\t{build_file_uuid} /* {file_name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_ref_uuid} /* {file_name} */; }};\n'

        # Add to PBXFileReference section
        file_ref_pattern = r'(/\* Begin PBXFileReference section \*/\n)'
        content = re.sub(file_ref_pattern, r'\1' + file_ref_section, content)

        # Add to PBXBuildFile section
        build_file_pattern = r'(/\* Begin PBXBuildFile section \*/\n)'
        content = re.sub(build_file_pattern, r'\1' + build_file_section, content)

        # Add to Rust group
        rust_group_pattern = r'(/\* Rust \*/.*?children = \(\n)(.*?)(\);)'
        match = re.search(rust_group_pattern, content, re.DOTALL)
        if match:
            # Rust group exists, add to it
            new_child = f'\t\t\t\t{file_ref_uuid} /* {file_name} */,\n'
            content = re.sub(rust_group_pattern, r'\1' + new_child + r'\2\3', content, flags=re.DOTALL)
        else:
            # Create Rust group
            rust_group_uuid = generate_uuid()
            group_section = f'''\t\t{rust_group_uuid} /* Rust */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{file_ref_uuid} /* {file_name} */,
\t\t\t);
\t\t\tpath = Rust;
\t\t\tsourceTree = "<group>";
\t\t}};
'''
            # Add Rust group to ZAPLR group
            zaplr_group_pattern = r'(/\* ZAPLR \*/.*?children = \(\n)(.*?)(\);)'
            match = re.search(zaplr_group_pattern, content, re.DOTALL)
            if match:
                new_child = f'\t\t\t\t{rust_group_uuid} /* Rust */,\n'
                content = re.sub(zaplr_group_pattern, r'\1' + new_child + r'\2\3', content, flags=re.DOTALL)

                # Add group definition
                groups_end_pattern = r'(/\* End PBXGroup section \*/)'
                content = re.sub(groups_end_pattern, group_section + r'\1', content)

        # Add to PBXSourcesBuildPhase
        sources_pattern = r'(/\* Sources \*/.*?files = \(\n)(.*?)(\);)'
        match = re.search(sources_pattern, content, re.DOTALL)
        if match:
            new_file = f'\t\t\t\t{build_file_uuid} /* {file_name} in Sources */,\n'
            content = re.sub(sources_pattern, r'\1' + new_file + r'\2\3', content, flags=re.DOTALL)

    elif file_type == "compiled.mach-o.dylib":
        # Dynamic library
        file_ref_section = f'\t\t{file_ref_uuid} /* {file_name} */ = {{isa = PBXFileReference; lastKnownFileType = {file_type}; name = {file_name}; path = Frameworks/{file_name}; sourceTree = "<group>"; }};\n'
        build_file_section = f'\t\t{build_file_uuid} /* {file_name} in Frameworks */ = {{isa = PBXBuildFile; fileRef = {file_ref_uuid} /* {file_name} */; settings = {{ATTRIBUTES = (CodeSignOnCopy, ); }}; }};\n'
        embed_file_section = f'\t\t{generate_uuid()} /* {file_name} in Embed Libraries */ = {{isa = PBXBuildFile; fileRef = {file_ref_uuid} /* {file_name} */; settings = {{ATTRIBUTES = (CodeSignOnCopy, ); }}; }};\n'

        # Add to PBXFileReference section
        file_ref_pattern = r'(/\* Begin PBXFileReference section \*/\n)'
        content = re.sub(file_ref_pattern, r'\1' + file_ref_section, content)

        # Add to PBXBuildFile section
        build_file_pattern = r'(/\* Begin PBXBuildFile section \*/\n)'
        content = re.sub(build_file_pattern, r'\1' + build_file_section + embed_file_section, content)

        # Add to Frameworks group
        frameworks_pattern = r'(/\* Frameworks \*/.*?children = \(\n)(.*?)(\);)'
        match = re.search(frameworks_pattern, content, re.DOTALL)
        if match:
            new_child = f'\t\t\t\t{file_ref_uuid} /* {file_name} */,\n'
            content = re.sub(frameworks_pattern, r'\1' + new_child + r'\2\3', content, flags=re.DOTALL)

        # Add to PBXFrameworksBuildPhase
        frameworks_build_pattern = r'(/\* Frameworks \*/.*?isa = PBXFrameworksBuildPhase;.*?files = \(\n)(.*?)(\);)'
        match = re.search(frameworks_build_pattern, content, re.DOTALL)
        if match:
            new_file = f'\t\t\t\t{build_file_uuid} /* {file_name} in Frameworks */,\n'
            content = re.sub(frameworks_build_pattern, r'\1' + new_file + r'\2\3', content, flags=re.DOTALL)

        # Create or add to Embed Libraries copy files phase
        embed_uuid = generate_uuid()
        embed_phase_pattern = r'(/\* Embed Libraries \*/.*?files = \(\n)(.*?)(\);)'
        match = re.search(embed_phase_pattern, content, re.DOTALL)
        if not match:
            # Create Embed Libraries phase
            embed_phase = f'''\t\t{embed_uuid} /* Embed Libraries */ = {{
\t\t\tisa = PBXCopyFilesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tdstPath = "";
\t\t\tdstSubfolderSpec = 10;
\t\t\tfiles = (
\t\t\t);
\t\t\tname = "Embed Libraries";
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
'''
            # Add to PBXCopyFilesBuildPhase section
            copy_end_pattern = r'(/\* End PBXCopyFilesBuildPhase section \*/)'
            if re.search(copy_end_pattern, content):
                content = re.sub(copy_end_pattern, embed_phase + r'\1', content)
            else:
                # Create section
                build_phase_end = r'(/\* End PBXBuildFile section \*/\n)'
                new_section = f'''
/* Begin PBXCopyFilesBuildPhase section */
{embed_phase}/* End PBXCopyFilesBuildPhase section */
'''
                content = re.sub(build_phase_end, r'\1' + new_section, content)

            # Add to target build phases
            target_pattern = r'(/\* ' + target_name + r' \*/.*?buildPhases = \(\n)(.*?)(\);)'
            match = re.search(target_pattern, content, re.DOTALL)
            if match:
                new_phase = f'\t\t\t\t{embed_uuid} /* Embed Libraries */,\n'
                content = re.sub(target_pattern, r'\1' + new_phase + r'\2\3', content, flags=re.DOTALL)

    with open(pbxproj_path, 'w') as f:
        f.write(content)

    print(f"✅ Added {file_name} to Xcode project")

def main():
    pbxproj_path = "/Users/rbaumier/www/zaplr/ZAPLR.xcodeproj/project.pbxproj"

    # Add RustBridge.swift
    print("Adding RustBridge.swift...")
    add_file_to_xcode_project(
        pbxproj_path,
        "ZAPLR/Rust/RustBridge.swift",
        "RustBridge.swift",
        "sourcecode.swift"
    )

    # Add libzaplr_ax.dylib
    print("Adding libzaplr_ax.dylib...")
    add_file_to_xcode_project(
        pbxproj_path,
        "ZAPLR/Frameworks/libzaplr_ax.dylib",
        "libzaplr_ax.dylib",
        "compiled.mach-o.dylib"
    )

    print("\n✅ All files added to Xcode project successfully!")
    print("   Please verify the changes by opening the project in Xcode.")

if __name__ == "__main__":
    main()
