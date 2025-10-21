# Downloads Directory

This directory contains the ZAPLR.dmg file for distribution.

## Setup Instructions

To build and place the DMG file:

1. **Build the app in Xcode:**
   - Open `ZAPLR.xcodeproj` in Xcode
   - Select "Product" → "Archive"
   - In the Organizer, select "Distribute App"
   - Choose "Copy App" or "Developer ID" distribution

2. **Create DMG (if needed):**
   ```bash
   # Using hdiutil to create a DMG from the .app
   hdiutil create -volname "ZAPLR" -srcfolder /path/to/ZAPLR.app -ov -format UDZO ZAPLR.dmg
   ```

3. **Place the DMG here:**
   ```bash
   cp /path/to/ZAPLR.dmg website/public/downloads/ZAPLR.dmg
   ```

The website download button will serve this file from `/downloads/ZAPLR.dmg`.

## Note

The .dmg file is gitignored (large binary file). Make sure to:
- Build a new DMG for each release
- Update the version on the website if needed
- Test the download link after deploying
