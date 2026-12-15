# DevTools Hub

A free, open-source menu bar app for macOS that brings everyday developer utilities together.

**Status:** early development. The app shell works; the tools are not built yet.

## Planned

- **Developer tools:** JWT, Base64, UUID, passwords, diff, and formatting for JSON, HTML, CSS, XML, YAML and TOML
- **Clipboard history** with quick paste
- **Window management** with keyboard shortcuts
- **Window switcher** that shows individual windows

## Run it

You need macOS 15 or later and Xcode 16 or later. Open `DevToolsHub.xcodeproj` and press ⌘R, or:

```sh
xcodebuild -project DevToolsHub.xcodeproj -scheme DevToolsHub -derivedDataPath build build
open build/Build/Products/Debug/DevToolsHub.app
```

Look for the wrench icon in the menu bar. Press ⌃⌥⌘D to show or hide the window.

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
| `Packages/DevToolsHubKit/Sources/Core/` | Shortcuts, permissions and the tool list |
| `Packages/DevToolsHubKit/Tests/` | Tests: `swift test --package-path Packages/DevToolsHubKit` |

## License

[MIT](LICENSE)
