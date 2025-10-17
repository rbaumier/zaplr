#!/usr/bin/env python3
"""
Script to fix library search paths in Xcode project.
"""

import re

def fix_library_search_paths(pbxproj_path):
    """Add library search paths to the Xcode project"""

    with open(pbxproj_path, 'r') as f:
        content = f.read()

    # Find the build configurations and add library search paths
    # We need to add LIBRARY_SEARCH_PATHS to both Debug and Release configs

    # Pattern to find XCBuildConfiguration sections
    config_pattern = r'(/\* Debug \*/.*?buildSettings = \{)(.*?)(\};)'

    def add_library_search_paths(match):
        prefix = match.group(1)
        settings = match.group(2)
        suffix = match.group(3)

        # Check if LIBRARY_SEARCH_PATHS already exists
        if 'LIBRARY_SEARCH_PATHS' not in settings:
            # Add LIBRARY_SEARCH_PATHS
            new_setting = '''
				LIBRARY_SEARCH_PATHS = (
					"$(inherited)",
					"$(PROJECT_DIR)/ZAPLR/Frameworks",
				);'''
            settings += new_setting

        return prefix + settings + suffix

    content = re.sub(config_pattern, add_library_search_paths, content, flags=re.DOTALL)

    # Do the same for Release configuration
    config_pattern_release = r'(/\* Release \*/.*?buildSettings = \{)(.*?)(\};)'
    content = re.sub(config_pattern_release, add_library_search_paths, content, flags=re.DOTALL)

    with open(pbxproj_path, 'w') as f:
        f.write(content)

    print("✅ Added LIBRARY_SEARCH_PATHS to Xcode project")

def main():
    pbxproj_path = "/Users/rbaumier/www/zaplr/ZAPLR.xcodeproj/project.pbxproj"

    print("Fixing library search paths...")
    fix_library_search_paths(pbxproj_path)

    print("\n✅ Library search paths configured!")

if __name__ == "__main__":
    main()
