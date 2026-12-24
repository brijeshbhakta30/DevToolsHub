import { encode } from "../core/bytes.ts";
import { panelKey, type OpenRequest, type Tool } from "../messages.ts";
import { setBase64, setJWT, setUpDecoders } from "./decoders.ts";
import { find } from "./dom.ts";
import { setLoading, setSource, setUpFormatter, showError } from "./formatter.ts";
import { place, setUpMove, takeOver } from "./move.ts";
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
  const requestKey = new URLSearchParams(location.search).get("request");
  if (requestKey) history.replaceState(null, "", location.pathname + location.hash);
  setUpFormatter();
  setUpDecoders();
  showTool();
  const { id: windowId } = await chrome.windows.getCurrent();
  setUpMove(windowId!);

  const key = place === "panel" ? panelKey(windowId!) : requestKey;
  if (!key) return;
  // The panel stays open, so more requests can arrive.
  if (place === "panel") {
    chrome.storage.session.onChanged.addListener((changes) => {
      if (changes[key]?.newValue) void takeRequest(key);
    });
  }
  await takeRequest(key);
}

let lastRequest = "";

async function takeRequest(key: string): Promise<void> {
  const request = (await chrome.storage.session.get(key))[key] as OpenRequest | undefined;
  if (!request || request.id === lastRequest) return;
  lastRequest = request.id;
  await chrome.storage.session.remove(key);
  if (request.kind === "page") await openPage(request.tabId);
  else if (request.kind === "move") takeOver(request.id);
  else {
    location.hash = request.tool;
    if (request.tool === "jwt") setJWT(request.text);
    else if (request.tool === "base64") setBase64(request.text);
    else await setSource(encode(request.text));
  }
}

async function openPage(tabId: number): Promise<void> {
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
  if (!bytes) return; // Keeps what's already here, because the page has no JSON or XML.
  location.hash = "formatter";
  await setSource(bytes);
}

addEventListener("hashchange", showTool);
void start();
