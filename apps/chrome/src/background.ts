import type { Selection, Tool } from "./messages.ts";

const menus: Record<Tool, string> = {
  formatter: "Format as JSON or XML",
  jwt: "Decode JWT",
  base64: "Decode Base64",
};

chrome.runtime.onInstalled.addListener(async () => {
  await chrome.contextMenus.removeAll();
  for (const [id, title] of Object.entries(menus)) chrome.contextMenus.create({ id, title, contexts: ["selection"] });
});

function openApp(query: string, from: chrome.tabs.Tab | undefined): void {
  chrome.tabs.create({
    url: `app.html${query}`,
    ...(from?.id !== undefined && from.id >= 0 ? { index: from.index + 1, openerTabId: from.id, windowId: from.windowId } : {}),
  });
}

// The new page reads the document itself, because it can be too large for a message.
chrome.action.onClicked.addListener((tab) => openApp(`?tab=${tab.id}`, tab));

chrome.contextMenus.onClicked.addListener(async (info, tab) => {
  const tool = info.menuItemId as Tool;
  let text = info.selectionText ?? "";
  try {
    // Unlike selectionText, this keeps line breaks.
    const [result] = await chrome.scripting.executeScript({
      target: { tabId: tab!.id!, frameIds: [info.frameId ?? 0] },
      func: () => getSelection()?.toString(),
    });
    text = result?.result || text;
  } catch {} // Some pages don't allow scripts.
  // Session storage stays in memory. A token in the address would end up in the browsing history.
  const id = crypto.randomUUID();
  const selection: Selection = { tool, text };
  await chrome.storage.session.set({ [id]: selection });
  openApp(`?selection=${id}`, tab);
});
