import { panelKey, usePlace, type OpenRequest, type Place } from "../messages.ts";
import { getDecoders, setDecoders, type DecoderState } from "./decoders.ts";
import { find } from "./dom.ts";
import { getSource, setSource } from "./formatter.ts";

type Message =
  | { id: string; type: "ready" }
  | { id: string; type: "work"; tool: string; source: Uint8Array<ArrayBuffer>; decoders: DecoderState }
  | { id: string; type: "received" };

export const place: Place = new URLSearchParams(location.search).has("panel") ? "panel" : "tab";

/** The button that moves the app between the panel and a tab. */
export function setUpMove(windowId: number): void {
  const button = find<HTMLButtonElement>("move");
  button.textContent = place === "panel" ? "Open in tab" : "Open in panel";
  button.onclick = async () => {
    const request: OpenRequest = { id: crypto.randomUUID(), kind: "move" };
    const channel = new BroadcastChannel("move");
    channel.onmessage = ({ data }: MessageEvent<Message>) => {
      if (data.id !== request.id) return;
      if (data.type === "ready") {
        channel.postMessage({ id: request.id, type: "work", tool: location.hash, source: getSource(), decoders: getDecoders() } satisfies Message);
      } else if (data.type === "received") void close();
    };
    if (place === "tab") {
      try {
        await usePlace("panel");
        await chrome.sidePanel.open({ windowId });
        await chrome.storage.session.set({ [panelKey(windowId)]: request });
      } catch {
        // Some windows, such as installed web apps, don't have a panel.
        channel.close();
        await usePlace("tab");
        button.textContent = "No panel here";
        button.disabled = true;
      }
    } else {
      await chrome.storage.session.set({ [request.id]: request });
      const [tab] = await chrome.tabs.query({ active: true, windowId });
      await chrome.tabs.create({ url: `app.html?request=${request.id}`, windowId, ...(tab ? { index: tab.index + 1 } : {}) });
    }
  };
}

async function close(): Promise<void> {
  if (place === "panel") await usePlace("tab"); // Only now, because it can close the panel.
  const tab = await chrome.tabs.getCurrent(); // There's none in the panel.
  if (tab?.id !== undefined) await chrome.tabs.remove(tab.id);
  else window.close();
}

/** Continues the work from the place that asked to move. */
export function takeOver(id: string): void {
  const channel = new BroadcastChannel("move");
  channel.onmessage = ({ data }: MessageEvent<Message>) => {
    if (data.id !== id || data.type !== "work") return;
    location.hash = data.tool;
    setDecoders(data.decoders);
    void setSource(data.source);
    channel.postMessage({ id, type: "received" } satisfies Message);
    channel.close();
  };
  channel.postMessage({ id, type: "ready" } satisfies Message);
}
