# DevTools Hub for Chrome

Format JSON and XML, and decode JWT and Base64, beside any page in Chrome. Everything stays on your computer: the extension's own rules block it from connecting to the internet.

## What it does

- **Open a page's JSON or XML:** click the DevTools Hub icon while looking at it.
- **Panel or full tab:** it opens in a panel beside the page, which you can drag wider. **Open in tab** gives it the whole window and **Open in panel** moves it back, along with your work. It opens in the same place next time.
- **Right-click selected text** to format it, or to decode it as a JWT or Base64.
- **Formatter:** paste, drop or open a file. JSON can be shown as a tree, and the search looks in both sides. Key order and large numbers stay exactly as written.
- **JWT:** shows the header, payload and dates. It doesn't check the signature.
- **Base64:** decodes and encodes, including the URL-safe kind.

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
| `src/background.ts` | The icon and the right-click menu |
| `src/worker.ts` | Formats in the background, so the page doesn't freeze |
| `static/` | The manifest, page, styles and icons |
| `test/` | Tests: `npm test` |
