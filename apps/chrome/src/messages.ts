import type { Language } from "./core/format.ts";

export type Tool = "formatter" | "jwt" | "base64";
/** Where the app opens. */
export type Place = "panel" | "tab";

export async function usePlace(place: Place): Promise<void> {
  await chrome.storage.local.set({ place });
  await chrome.sidePanel.setOptions({ path: "app.html?panel", enabled: place === "panel" });
}

/**
 * What the app should show. Passed through session storage, which stays in memory: a token in the
 * address would end up in the browsing history.
 */
export type OpenRequest = { id: string } & (
  | { kind: "page"; tabId: number }
  | { kind: "selection"; tool: Tool; text: string }
  | { kind: "move" } // Takes over from the app in another place.
);
export const panelKey = (windowId: number): string => `panel-${windowId}`;

export type FormatRequest = { bytes: Uint8Array<ArrayBuffer>; language: Language; indent: string | null };
export type FormatResponse = { bytes: Uint8Array<ArrayBuffer> } | { error: string; offset: number | undefined };
