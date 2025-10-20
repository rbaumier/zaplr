#!/usr/bin/env python3
import uuid
import re

# Read the project file
with open('ZAPLR.xcodeproj/project.pbxproj', 'r') as f:
    content = f.read()

# Generate unique IDs for the new files
test_event_file_id = str(uuid.uuid4()).replace('-', '').upper()[:24]
event_logger_file_id = str(uuid.uuid4()).replace('-', '').upper()[:24]
test_event_build_id = str(uuid.uuid4()).replace('-', '').upper()[:24]
event_logger_build_id = str(uuid.uuid4()).replace('-', '').upper()[:24]

# Find the PBXBuildFile section and add our files
build_file_section = re.search(r'(/\* Begin PBXBuildFile section \*/.*?)(/\* End PBXBuildFile section \*/)', content, re.DOTALL)
if build_file_section:
    build_files = build_file_section.group(1)
    new_build_files = f'''{build_files}\t\t{test_event_build_id} /* TestEvent.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {test_event_file_id} /* TestEvent.swift */; }};
\t\t{event_logger_build_id} /* EventLogger.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {event_logger_file_id} /* EventLogger.swift */; }};
\t\t'''
    content = content.replace(build_file_section.group(1), new_build_files)

# Find the PBXFileReference section and add our files
file_ref_section = re.search(r'(/\* Begin PBXFileReference section \*/.*?)(/\* End PBXFileReference section \*/)', content, re.DOTALL)
if file_ref_section:
    file_refs = file_ref_section.group(1)
    new_file_refs = f'''{file_refs}\t\t{test_event_file_id} /* TestEvent.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; name = TestEvent.swift; path = Core/TestEvent.swift; sourceTree = "<group>"; }};
\t\t{event_logger_file_id} /* EventLogger.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; name = EventLogger.swift; path = Core/EventLogger.swift; sourceTree = "<group>"; }};
\t\t'''
    content = content.replace(file_ref_section.group(1), new_file_refs)

# Find the Core group and add file references
# Look for the Core group (it should have UIElement.swift, etc.)
core_group_pattern = r'(.*?/\* Core \*/ = \{[^}]*children = \([^)]*)'
core_match = re.search(core_group_pattern, content, re.DOTALL)
if core_match:
    core_group = core_match.group(1)
    new_core_group = f'''{core_group}
\t\t\t\t{test_event_file_id} /* TestEvent.swift */,
\t\t\t\t{event_logger_file_id} /* EventLogger.swift */,'''
    content = content.replace(core_match.group(1), new_core_group)

# Find the Sources build phase and add our files
sources_phase_pattern = r'(.*?/\* Sources \*/ = \{[^}]*files = \([^)]*)'
sources_match = re.search(sources_phase_pattern, content, re.DOTALL)
if sources_match:
    sources_phase = sources_match.group(1)
    new_sources_phase = f'''{sources_phase}
\t\t\t\t{test_event_build_id} /* TestEvent.swift in Sources */,
\t\t\t\t{event_logger_build_id} /* EventLogger.swift in Sources */,'''
    content = content.replace(sources_match.group(1), new_sources_phase)

# Write the modified project file
with open('ZAPLR.xcodeproj/project.pbxproj', 'w') as f:
    f.write(content)

print("✅ Files added to Xcode project successfully")
print(f"   - TestEvent.swift (ID: {test_event_file_id})")
print(f"   - EventLogger.swift (ID: {event_logger_file_id})")
