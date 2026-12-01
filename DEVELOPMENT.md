# Sidebar Organiser 0.6.3 — development preview (build 13)

A native macOS utility for managing Finder favourites. This is a source update to 0.5.0, not a compiled or notarised release. Requires macOS 14 or newer and Apple Command Line Tools (or Xcode) for building.

## Build and try

1. Unzip into a new folder, keeping 0.5.0 and its backups. Quit the old app.
2. Open Terminal, type `zsh ` (including the trailing space), drag `build.sh` in and press Return. The script prefers SDK 26.5 where installed to avoid the observed SDK 27 linker error. No global security changes are needed.
3. Open `../output/Sidebar Organiser 0.6.3.app`. It uses the same local settings and Finder list as the existing app; it is not a sandbox. Test with a disposable local folder and separator first.
4. Select a shortcut and click **Edit Icon…**. Choose Default, SF Symbol (preset or type its name), Local SVG or Blank separator icon. Finder is selected by default for visible shortcuts; untick to save inside the app only. The icon picker has illustrated presets and the main table has a separate preview column. The slider changes icon size inside the app only.

SVG import needs [SwiftDraw](https://github.com/swhitty/SwiftDraw), installed separately via `brew install swiftdraw` (Homebrew required). It is detected at `/opt/homebrew/bin/swiftdraw` or `/usr/local/bin/swiftdraw`. Native SVG and blank icon experiments additionally need `xcrun actool` (usually full Xcode). No tools are downloaded or installed automatically. Built-in SF Symbols need neither SwiftDraw nor actool.

If you enable **Also apply to Finder sidebar (experimental)**, the app attempts to register an inert helper and update the existing Finder favourite's private icon property. It never changes a source file or folder icon, starts no helper processes and does not restart Finder automatically. If Finder shows a stale icon, use More → Relaunch Finder after ensuring file operations are finished. This is always explicitly confirmed. Native Finder glyphs are monochrome; the app retains SVG colour. A blank icon may be rejected by the compiler or Finder; if so use a small SF Symbol such as `minus`. Native custom icon display, reset, and compatibility remain unverified.

## Add applications

Choose Add → Application… to select one or more .app bundles. The picker opens in /Applications; other locations can be browsed. Applications are added through the existing Finder favourite path with a backup, duplicate check and normal removal controls. Finder acceptance and launching from its sidebar require macOS testing. This does not enable dropping documents onto application shortcuts in Finder.

## Existing features

Show/hide, reorder, add/remove favourites, undo removals, add server shortcuts, alias-based separators, app-only collapsible groups, export/import setups, automatic local backups, themes and font settings. Removing shortcuts does not delete original files. The separate Rename file in Finder command changes the actual file/folder name as in 0.5.0. Finder grouping is not implemented. Existing separators remain aliases and their labels are unchanged. The app hides their default document icon in its own list. To try a blank in Finder, select an existing separator and explicitly apply Blank separator icon to Finder.

## Data and reset

The same `~/Library/Application Support/Sidebar Manager` location is used. `Shortcut Icons.plist` stores imported SVG and PNG preview data, symbol names and local native bindings. `Icon Helpers/` contains inert per-icon registration bundles. Existing external native overrides are not overwritten. Select an icon and choose Default to attempt to clear an override owned by this app. The app retains previously registered bundles so existing hidden or backed-up rows can continue referencing them; helper cleanup is deferred. Setups include local icon artwork, but imported native bindings are not automatically reinstalled. Backups are snapshots, not a full restore of Finder's private properties. The development build shares existing preferences; back up that support directory and your existing setup before testing.

## Removing unavailable shortcuts

Select the unresolved shortcut and use Remove, then explicitly confirm. The app backs up the available metadata and removes only the Finder favourite record by its ID. It never deletes the target. Undo is not available for an unresolved destination; reconnect the drive/server first if you may need the shortcut. The Location button shows the Finder ID, and removal failures show the OSStatus. The regular hide and drag-out safeguards remain unchanged.

## Test checklist on macOS

- Add → Application…: select multiple apps, cancel, test duplicate selection and verify Finder shortcuts and removal.
- Build opens; window title and About show 0.6.3; old build remains available.
- Check translucent controls and text across all themes. Cancel unavailable-item removal, then try it on an intentionally disposable offline shortcut; verify Finder list and existing targets.
- Finder theme is first, removed themes are absent, existing shortcuts retain order.
- Try a disposable folder: change an app-only SF Symbol, then native SF Symbol; verify actual Finder and original folder icon separately.
- Hide/show, move, remove/undo; confirm the icon and order remain correct. Reset to default, restart Finder manually, and confirm.
- Import a simple coloured SVG, check app colour, then opt into native monochrome conversion. Verify failures leave row unchanged. Try blank icon on a disposable separator.
- Quit/relaunch; export setup and check imported app-only artwork. Check another tool's existing override is refused.

## Credits / limitations

Native override design informed by [SidebarFavorites](https://github.com/ivg-design/SidebarFavorites) (MIT), by Ilya Gusinski, particularly its public architecture documentation. This implementation is independently written in Objective-C; no upstream source or binary is included. SwiftDraw (zlib licence) is an optional separately installed external tool, not redistributed. The private Finder mechanism may change in future macOS updates. This package was edited and statically inspected on Linux; macOS compilation and all native Finder/UI tests are pending. Do not distribute commercially before signing, notarisation and regression testing.
