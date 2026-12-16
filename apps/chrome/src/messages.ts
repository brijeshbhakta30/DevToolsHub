import type { Language } from "./core/format.ts";

export type Tool = "formatter" | "jwt" | "base64";
export type Selection = { tool: Tool; text: string };

export type FormatRequest = { bytes: Uint8Array<ArrayBuffer>; language: Language; indent: string | null };
export type FormatResponse = { bytes: Uint8Array<ArrayBuffer> } | { error: string; offset: number | undefined };
