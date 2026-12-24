# DevTools Hub for Chrome

The developer tools from DevTools Hub, beside any page in Chrome: JSON and XML, JWT, Base64, UUIDs, passwords, diff, timestamps, regular expressions, hashes, URLs, cron, colors, text and QR codes. Everything stays on your computer: the extension's own rules block it from connecting to the internet.

## What it does

- **Open a page's JSON or XML:** click the DevTools Hub icon while looking at it.
- **Panel or full tab:** it opens in a panel beside the page, which you can drag wider. **Open in tab** gives it the whole window and **Open in panel** moves it back, along with your work. It opens in the same place next time.
- **Right-click selected text** to format it, decode it as a JWT, Base64 or a URL, convert a timestamp or color, hash it, sort it or make a QR code.
- **Formatter:** paste, drop or open a file. JSON can be shown as a tree, and the search looks in both sides. Key order and large numbers stay exactly as written.
- **JWT:** shows the header, payload and dates, checks the signature with your key, and signs new tokens.
- **Base64:** decodes and encodes text, including the URL-safe kind.
- **UUID and Password:** make up to 1,000 random (v4) or time-ordered (v7) UUIDs, or a password with the length and characters you choose.
- **Diff:** compares two texts, inline or side by side, and marks the changed words.
- **Timestamp:** converts Unix time and dates between formats and time zones.
- **Regex Tester:** uses JavaScript's own regular expressions, shows matches and groups, and previews a replace. A pattern that takes over 3 seconds is stopped.
- **Hash:** MD5, SHA and HMAC for text and files up to 1 GB, and checks a checksum you paste.
- **URL:** encodes, decodes and splits a URL into its parts.
- **Cron:** explains a schedule in words and lists its next runs.
- **Color:** converts HEX, RGB and HSL, picks a color from the screen, and checks contrast.
- **Text:** sorts, removes duplicates from and changes the case of lines or lists such as `b, a, c`, and counts words.
- **QR Code:** makes a code you can copy or save.

The Mac app does a few things the extension doesn't: formatting HTML, CSS, YAML and TOML, Base64 for files, and hashing files over 1 GB.

Files of around 100 MB work. For documents that large, open the file instead of viewing it in a tab first, because Chrome itself can stop responding while showing it.

## Try it

You need Node.js 24 or later.

```sh
cd apps/browser-extension
npm install
npm run build
```

Then open `chrome://extensions`, turn on **Developer mode**, click **Load unpacked** and choose `apps/browser-extension/dist`. After changing the code, build again and click the reload arrow on the extension's card.

## Permissions

| Permission | Why |
| --- | --- |
| `activeTab`, `scripting` | Read the page you're on, only when you click the icon or a menu item |
| `contextMenus` | Add the right-click items |
| `storage` | Remember whether to open as a panel or a tab, and pass the selected text to it. The text stays in memory and is removed once read |
| `sidePanel` | Open beside the page |

## Code

| Folder | What's there |
| --- | --- |
| `src/core/` | What the tools do, without any screens. It follows the same rules as the Mac app |
| `src/ui/` | The screens |
| `src/tools.ts` | The list of tools |
| `src/tool-worker.ts` | Runs the diff, regex, hash and text tools in the background |
| `src/background.ts` | The icon and the right-click menu |
| `src/worker.ts` | Formats in the background, so the page doesn't freeze |
| `static/` | The manifest, page, styles and icons |
| `test/` | Tests: `npm test` |
