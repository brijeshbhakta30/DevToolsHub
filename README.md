# DevTools Hub

A free, open-source menu bar app for macOS that brings everyday developer utilities together.

**Status:** early development. The developer tools are built. So is clipboard history. Window management and the switcher are next.

## Tools

- **UUID:** generate up to 1,000 at once, v4 or v7
- **Password:** secure random passwords with a strength estimate
- **Base64:** encode and decode text and files, including URL-safe
- **JWT:** decode, check signatures and create tokens with HS, RS, PS and ES algorithms
- **Formatter:** format JSON, HTML, CSS, XML, YAML and TOML; minify the first four; convert YAML and TOML to JSON
- **Diff:** compare text side by side or inline, with changed words highlighted
- **Clipboard history:** off until you turn it on. Press ⌥⌘V in any app to search and paste text, links, images and files

Everything runs on your Mac.

## Planned

- **Window management** with keyboard shortcuts
- **Window switcher** that shows individual windows

## Run it

You need macOS 15 or later and Xcode 16 or later. Open `DevToolsHub.xcodeproj` and press ⌘R, or:

```sh
xcodebuild -project DevToolsHub.xcodeproj -scheme DevToolsHub -derivedDataPath build build
open build/Build/Products/Debug/DevToolsHub.app
```

Look for the nut icon in the menu bar. Press ⌃⌥⌘D to show or hide the window.

### Keep permissions between builds

By default, macOS forgets the app's permissions each time you rebuild. To avoid that, create a self-signed code-signing certificate (Keychain Access > Certificate Assistant > Create a Certificate, type **Code Signing**), then put its name in `Config/Local.xcconfig`:

```
CODE_SIGN_IDENTITY = Your Certificate Name
```

Git ignores this file.

## Code layout

| Folder | What it holds |
|---|---|
| `App/` | Windows, menus and screens |
| `App/Clipboard/` | The clipboard pop-up, its screen and settings |
| `App/Tools/` | One file for each tool's screen |
| `Packages/DevToolsHubKit/Sources/Core/` | Shortcuts, permissions and the tool list |
| `Packages/DevToolsHubKit/Sources/Clipboard/` | Watching, storing and searching what you copy |
| `Packages/DevToolsHubKit/Sources/DevTools/` | What the tools do, without any screens |
| `Design/` | The app icon and the script that exports it |
| `Vendor/file-icons/` | Builds the bundled file icons. Only needed to update them |
| `Vendor/formatters/` | Builds the bundled Prettier file. Only needed to update it |
| `Packages/DevToolsHubKit/Tests/` | Tests: `swift test --package-path Packages/DevToolsHubKit` |

## License

[MIT](LICENSE). Bundled packages and their licenses are listed in [ThirdPartyNotices.txt](Packages/DevToolsHubKit/Sources/DevTools/Resources/ThirdPartyNotices.txt) and [FileIconsLicense.txt](Packages/DevToolsHubKit/Sources/Clipboard/Resources/FileIconsLicense.txt).
