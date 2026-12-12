// Saving, picking and copying in the browser: exports, backups, imports,
// attachment downloads and picked images.

// The download has its own copy once the click returns; revoke after a beat.
const REVOKE_DELAY_MS = 1000;

/** Hand [data] to the browser as a download named [filename]. */
export function downloadFile(filename: string, data: BlobPart, mime: string): void {
  saveBlob(filename, new Blob([data], { type: mime }));
}

/** Saves [url] as [filename]: through a blob, since `download` is ignored cross-origin. */
export async function downloadUrl(url: string, filename: string): Promise<void> {
  try {
    const response = await fetch(url);
    if (!response.ok) {
      throw new Error(String(response.status));
    }
    saveBlob(filename, await response.blob());
  } catch {
    window.open(url, "_blank", "noopener");
  }
}

function saveBlob(filename: string, blob: Blob): void {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  anchor.rel = "noopener";
  document.body.append(anchor);
  anchor.click();
  anchor.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), REVOKE_DELAY_MS);
}

/** Opens the system file dialog; resolves with the picked files (empty on cancel). */
export function pickFiles(options: { accept?: string; multiple?: boolean } = {}): Promise<File[]> {
  return new Promise((resolve) => {
    const input = document.createElement("input");
    input.type = "file";
    if (options.accept) {
      input.accept = options.accept;
    }
    input.multiple = options.multiple ?? false;
    let settled = false;
    const finish = (files: File[]): void => {
      if (!settled) {
        settled = true;
        resolve(files);
      }
    };
    input.addEventListener("change", () => finish(Array.from(input.files ?? [])));
    input.addEventListener("cancel", () => finish([]));
    input.click();
  });
}

/** Ask for one file; null when the picker is dismissed. */
export async function pickFile(accept: string): Promise<File | null> {
  const [file] = await pickFiles({ accept });
  return file ?? null;
}

/**
 * Copy [text] to the clipboard; false when the browser refuses. The async
 * clipboard exists only on HTTPS or localhost, and Chrome also refuses it
 * when the document is not focused, so a self-hosted server on plain HTTP
 * falls back to the older selection copy.
 */
export async function copyText(text: string): Promise<boolean> {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch {
    return copyBySelection(text);
  }
}

/**
 * Copies through a hidden text area. It goes beside the focused element, so
 * an open modal dialog, which keeps focus inside itself, lets it be selected.
 */
function copyBySelection(text: string): boolean {
  const area = document.createElement("textarea");
  area.value = text;
  area.setAttribute("readonly", "");
  area.style.position = "fixed";
  area.style.top = "0";
  area.style.left = "0";
  area.style.opacity = "0";
  const focused = document.activeElement;
  const host = focused instanceof HTMLElement && focused !== document.body ? (focused.parentElement ?? document.body) : document.body;
  host.appendChild(area);
  area.focus();
  area.select();
  let copied = false;
  try {
    copied = document.execCommand("copy");
  } catch {
    copied = false;
  }
  area.remove();
  if (focused instanceof HTMLElement) {
    focused.focus();
  }
  return copied;
}
