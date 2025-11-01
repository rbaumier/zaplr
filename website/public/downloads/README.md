# Downloads Directory

This directory contains the Zaplr.dmg file for distribution.

## Setup Instructions

To build and place the DMG file:

1. **Build the app in Xcode:**
   - Open `Zaplr.xcodeproj` in Xcode
   - Select "Product" → "Archive"
   - In the Organizer, select "Distribute App"
   - Choose "Copy App" or "Developer ID" distribution

2. **Create DMG (if needed):**
   ```bash
   # Using hdiutil to create a DMG from the .app
   hdiutil create -volname "Zaplr" -srcfolder /path/to/Zaplr.app -ov -format UDZO Zaplr.dmg
   ```

3. **Place the DMG here:**
   ```bash
   cp /path/to/Zaplr.dmg website/public/downloads/Zaplr.dmg
   ```

The website download button will serve this file from `/downloads/Zaplr.dmg`.

## Note

The .dmg file is gitignored (large binary file). Make sure to:
- Build a new DMG for each release
- Update the version on the website if needed
- Test the download link after deploying
