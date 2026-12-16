import { panelKey, usePlace, type OpenRequest, type Place, type Tool } from "./messages.ts";

const menus: Record<Tool, string> = {
  formatter: "Format as JSON or XML",
  jwt: "Decode JWT",
  base64: "Decode Base64",
};

chrome.runtime.onInstalled.addListener(async () => {
  await chrome.contextMenus.removeAll();
  for (const [id, title] of Object.entries(menus)) chrome.contextMenus.create({ id, title, contexts: ["selection"] });
});

async function restorePlace(): Promise<void> {
  const { place } = await chrome.storage.local.get<{ place?: Place }>("place");
  await usePlace(place ?? "panel");
}
chrome.runtime.onInstalled.addListener(restorePlace);
chrome.runtime.onStartup.addListener(restorePlace);

/**
 * Opens the app where it was last used. Chrome opens the panel only directly after a click, so
 * there's no time to look up where that was. Instead, the panel is off while the app uses tabs.
 */
async function openApp(from: chrome.tabs.Tab, request: OpenRequest | Promise<OpenRequest>): Promise<void> {
  const isPanelOpen = await chrome.sidePanel.open({ windowId: from.windowId }).then(() => true, () => false);
  if (isPanelOpen) {
    await chrome.storage.session.set({ [panelKey(from.windowId)]: await request });
    return;
  }
  const key = crypto.randomUUID();
  await chrome.storage.session.set({ [key]: await request });
  await chrome.tabs.create({ url: `app.html?request=${key}`, index: from.index + 1, openerTabId: from.id!, windowId: from.windowId });
}

// The app reads the document itself, because it can be too large for a message.
chrome.action.onClicked.addListener((tab) => openApp(tab, { id: crypto.randomUUID(), kind: "page", tabId: tab.id! }));

chrome.contextMenus.onClicked.addListener((info, tab) => {
  if (tab) void openApp(tab, readSelection(info, tab));
});

async function readSelection(info: chrome.contextMenus.OnClickData, tab: chrome.tabs.Tab): Promise<OpenRequest> {
  let text = info.selectionText ?? "";
  try {
    // Unlike selectionText, this keeps line breaks.
    const [result] = await chrome.scripting.executeScript({
      target: { tabId: tab.id!, frameIds: [info.frameId ?? 0] },
      func: () => getSelection()?.toString(),
    });
    text = result?.result || text;
  } catch {} // Some pages don't allow scripts.
  return { id: crypto.randomUUID(), kind: "selection", tool: info.menuItemId as Tool, text };
}
