import { encode } from "../core/bytes.ts";
import type { Selection, Tool } from "../messages.ts";
import { setBase64, setJWT, setUpDecoders } from "./decoders.ts";
import { find } from "./dom.ts";
import { setLoading, setSource, setUpFormatter, showError } from "./formatter.ts";
import { readPage } from "./page-reader.ts";

const tools: Record<Tool, string> = { formatter: "Formatter", jwt: "JWT", base64: "Base64" };
const fields: Record<Tool, string> = { formatter: "source", jwt: "jwt-source", base64: "base64-source" };

function showTool(): void {
  const hash = location.hash.slice(1);
  const tool: Tool = hash in tools ? (hash as Tool) : "formatter";
  for (const id of Object.keys(tools)) find(id).hidden = id !== tool;
  for (const link of document.querySelectorAll("nav a")) {
    if (link.getAttribute("href") === `#${tool}`) link.setAttribute("aria-current", "page");
    else link.removeAttribute("aria-current");
  }
  document.title = `${tools[tool]} – DevTools Hub`;
  find(fields[tool]).focus();
}

async function start(): Promise<void> {
  const query = new URLSearchParams(location.search);
  const tabId = Number(query.get("tab"));
  const selectionID = query.get("selection");
  // So that reloading doesn't read a tab that has changed since.
  history.replaceState(null, "", location.pathname + location.hash);
  setUpFormatter();
  setUpDecoders();

  if (selectionID) {
    const stored = await chrome.storage.session.get(selectionID);
    await chrome.storage.session.remove(selectionID);
    const selection = stored[selectionID] as Selection | undefined;
    if (selection) {
      location.hash = selection.tool;
      if (selection.tool === "jwt") setJWT(selection.text);
      else if (selection.tool === "base64") setBase64(selection.text);
      else void setSource(encode(selection.text));
    }
  }
  showTool();
  if (!tabId) return;
  let bytes: Uint8Array<ArrayBuffer> | undefined;
  setLoading(true, "Reading the page…");
  try {
    bytes = await readPage(tabId);
  } catch {
    // Chrome doesn't let extensions read some pages, such as settings and new tabs.
    const tab = await chrome.tabs.get(tabId).catch(() => undefined);
    if (tab?.url?.startsWith("file:")) showError("To read files you open in Chrome, turn on “Allow access to file URLs” for DevTools Hub in chrome://extensions, or drop the file here.");
    return;
  } finally {
    setLoading(false);
  }
  if (bytes) await setSource(bytes);
}

addEventListener("hashchange", showTool);
void start();
