# Sidebar Organiser

**Take control of your Mac Finder sidebar.**

Sidebar Organiser is a native macOS utility for organising and personalising Finder sidebar favourites. Manage frequently used files, folders, applications and network locations from one interface, with custom icons, separators, themes and backup tools.

**Current development preview:** v0.6.3 (Build 13)

## Features

- Add, remove, reorder, show and hide Finder favourites.
- Add multiple files, folders or applications, and create server shortcuts.
- Drag and drop files and folders to add shortcuts.
- Organise shortcuts with separators and collapsible groups within the app.
- Customise icons using Apple SF Symbols or locally imported SVG artwork.
- Preview icons in the icon picker and main shortcut list.
- Adjust icon scale within the app and use full-colour SVG artwork in its interface.
- Choose from Finder, Acid Trip, Ocean, Anime, Neon, Mint, Mono, Tron Grid and Midnight themes.
- Export and import sidebar setups, create automatic backups and undo supported shortcut removals.
- Remove unavailable shortcuts after confirmation, without deleting original files or folders.

## Requirements

- macOS 14 Sonoma or later.
- Apple Command Line Tools or Xcode to compile from source.
- Optional: [SwiftDraw](https://github.com/swhitty/SwiftDraw) for SVG import; Apple's `actool` for experimental native SVG and blank icons.

## Build from source

1. Download or clone the repository and open Terminal in the source directory.
2. Run:

   ```sh
   zsh build.sh
   ```

3. Open `Sidebar Organiser 0.6.3.app` in the adjacent `output` directory. Finder reveals the build when compilation succeeds.

For SVG import, install SwiftDraw separately using Homebrew, if available:

```sh
brew install swiftdraw
```

The build script prefers compatible SDKs already installed on the Mac, including SDK 26.5, to avoid the observed SDK 27.0 linker incompatibility.

## Finder integration and limitations

Native Finder icon customisation is experimental and uses private macOS interfaces. Finder may need to be relaunched to display changes; native sidebar glyphs are monochrome with the current approach. Full-colour SVG previews are supported inside Sidebar Organiser. Custom collapsible sections are currently available within the app only.

Removing shortcuts does not delete their targets. However, the separate Rename file in Finder command renames the actual target. Unresolved destinations cannot be restored using Undo. Setup exports preserve local icon artwork, but native icon bindings are not automatically reinstated on import.

This is a development preview, not a signed and notarised distribution release. Back up your existing setup before testing. Native Finder integration and compatibility require further macOS testing.

## Development roadmap

### Planned for v0.6.4

- Batch icon changes and an Apply button in the bottom-right corner.
- Investigate refreshing Finder icons without restarting Finder.
- Move Edit Icon to the top menu and Help to the far-left of the top toolbar.
- Move More into the macOS menu bar, between Sidebar Organiser and Edit.
- Replace the theme strip with a Themes menu and pop-out submenu.
- Add Edit → Restore Original Mac OS Sidebar… with confirmation.
- Verify native custom SVG and separator icons, theme contrast and shortcut removal.

### Future development

- Searchable SF Symbols library.
- Independent shortcut renaming and native collapsible sections, subject to Finder limitations.
- Investigate full-colour native Finder sidebar icons.
- Switch between saved sidebar configurations.
- Standard and Pro editions; feature split and licensing to be determined.
- Developer ID signing, notarisation and DMG distribution.

## Credits

Developed by Alex G Cooney.

The native icon override approach was informed by [SidebarFavorites](https://github.com/ivg-design/SidebarFavorites) by Ilya Gusinski (MIT licence). The current implementation is independently written in Objective-C. SwiftDraw is an optional external dependency and is not bundled.

Sidebar Organiser is an independent utility and is not affiliated with Apple Inc.

## Developer notes

See [DEVELOPMENT.md](DEVELOPMENT.md) for detailed build instructions, data storage, safety limitations and the macOS test checklist. See [CHANGELOG.md](CHANGELOG.md) for version history.

## Licence

A distribution licence for Sidebar Organiser has not yet been selected. Third-party projects are credited above; their respective licences apply to their own code.
