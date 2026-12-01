# Changelog

## 0.6.3 development preview — build 13
- Add → Application… opens an application-only, multi-select picker in /Applications.
- Reuses existing favourite insertion, backup and duplicate checks; no changes to Finder icon logic or themes.

## 0.6.2 development preview — build 12
- Translucent toolbar buttons and contrast-aware headings/status; preserves the themed backgrounds.
- Explicitly confirmed removal of unresolved Finder favourites by ID, with a metadata backup and no Undo for unknown destinations.
- Location panel shows unresolved item ID; removal failures report Finder status.
- Window title shows version to distinguish development builds.

## 0.6.1 development preview — build 11
- Opaque system-colour control panels and table background across themes.
- Visual SF Symbol picker and dedicated larger icon preview column.
- Finder icon option selected for visible shortcuts; clearer status and explicit Finder relaunch command.
- Validate the registered icon type before writing Finder settings. Native rendering remains unverified.
- Prefer SDK 26.5 when installed, separate 0.6.1 app output.

## 0.6.0 development preview — build 10
- New shortcut icon editor with SF Symbol presets/name entry, local SVG artwork and preview scaling.
- Experimental opt-in Finder override and reset; external overrides are not replaced.
- Default blank separator icon inside the manager; original alias and label untouched.
- Preserve native icon property in hide/show and remove/undo records; include local artwork in exported setups and snapshots.
- Cleaner folder glyphs; custom icon display in main list and app groups.
- Settings theme menu aligned with main menu; removed themes migrate to Finder theme.
- Dynamic SDK path and versioned development output; double-click build launcher.
- Pending: macOS compilation, actual Finder appearance, native blank/SVG validation, native scale adjustment, helper cleanup, full-colour native Finder icons (not supported by the documented approach).
