# DevTools Hub

A free, open-source menu bar app for macOS that brings everyday developer utilities together.

**Status:** early development. The developer tools are built. Clipboard history, window management and the switcher are next.

## Tools

- **UUID:** generate up to 1,000 at once, v4 or v7
- **Password:** secure random passwords with a strength estimate
- **Base64:** encode and decode text and files, including URL-safe
- **JWT:** decode, check signatures and create tokens with HS, RS, PS and ES algorithms
- **Formatter:** format JSON, HTML, CSS, XML, YAML and TOML; minify the first four; convert YAML and TOML to JSON
- **Diff:** compare text side by side or inline, with changed words highlighted

Everything runs on your Mac.

## Planned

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
| `App/Tools/` | One file for each tool's screen |
| `Packages/DevToolsHubKit/Sources/Core/` | Shortcuts, permissions and the tool list |
| `Packages/DevToolsHubKit/Sources/DevTools/` | What the tools do, without any screens |
| `Vendor/formatters/` | Builds the bundled Prettier file. Only needed to update it |
| `Packages/DevToolsHubKit/Tests/` | Tests: `swift test --package-path Packages/DevToolsHubKit` |

## License

[MIT](LICENSE). Bundled packages and their licenses are listed in [ThirdPartyNotices.txt](Packages/DevToolsHubKit/Sources/DevTools/Resources/ThirdPartyNotices.txt).
