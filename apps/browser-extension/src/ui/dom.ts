import type { Steps } from "../core/bytes.ts";

export function find<Type extends HTMLElement = HTMLElement>(id: string): Type {
  return document.getElementById(id) as Type;
}

export function element<Name extends keyof HTMLElementTagNameMap>(name: Name, className = "", text = ""): HTMLElementTagNameMap[Name] {
  const made = document.createElement(name);
  if (className) made.className = className;
  if (text) made.textContent = text;
  return made;
}

/** Runs long work in short turns. Returns undefined if it was stopped. */
export async function run<Result>(steps: Steps<Result>, signal?: AbortSignal): Promise<Result | undefined> {
  let turnEnd = performance.now() + 10;
  for (;;) {
    if (signal?.aborted) return undefined;
    const step = steps.next();
    if (step.done) return step.value;
    if (performance.now() < turnEnd) continue;
    await new Promise<void>((resolve) => {
      const channel = new MessageChannel(); // Unlike a timer, this has no minimum wait.
      channel.port1.onmessage = () => {
        channel.port1.close();
        resolve();
      };
      channel.port2.postMessage(null);
    });
    turnEnd = performance.now() + 10;
  }
}

/** Copies when clicked, and says so on the button. */
export function setUpCopy(button: HTMLButtonElement, getText: () => string | Blob | undefined): void {
  const label = button.textContent!;
  let timer = 0;
  button.onclick = async () => {
    const text = getText();
    if (text === undefined) return;
    try {
      if (typeof text === "string") await navigator.clipboard.writeText(text);
      else await navigator.clipboard.write([new ClipboardItem({ "text/plain": text })]);
      button.textContent = "Copied";
    } catch {
      button.textContent = "Couldn’t copy";
    }
    clearTimeout(timer);
    timer = window.setTimeout(() => (button.textContent = label), 1500);
  };
}

export function save(bytes: Uint8Array<ArrayBuffer>, name: string): void {
  const link = element("a");
  link.href = URL.createObjectURL(new Blob([bytes]));
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 60_000);
}
