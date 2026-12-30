import { showAppSnack } from "@/components/common/snack";
import { L10n } from "@/lib/i18n";
import { CircleAlert, Copy } from "@/lib/theme/material-icons";

// Copying a picture (`util/image_clipboard.dart`): the clipboard takes PNG
// everywhere, so anything else is drawn onto a canvas first. SVG is a drawing
// rather than pixels, and is not offered.

export function canCopyImages(): boolean {
  return typeof ClipboardItem !== "undefined" && typeof navigator !== "undefined" && typeof navigator.clipboard?.write === "function";
}

export function isSvg(mime: string, filename: string): boolean {
  return mime === "image/svg+xml" || filename.toLowerCase().endsWith(".svg");
}

async function asPng(blob: Blob): Promise<Blob> {
  if (blob.type === "image/png") {
    return blob;
  }
  const bitmap = await createImageBitmap(blob);
  const canvas = document.createElement("canvas");
  canvas.width = bitmap.width;
  canvas.height = bitmap.height;
  canvas.getContext("2d")?.drawImage(bitmap, 0, 0);
  bitmap.close();
  return new Promise((resolve, reject) => canvas.toBlob((png) => (png ? resolve(png) : reject(new Error("encode"))), "image/png"));
}

/** Puts the picture at [url] on the clipboard; false when the browser would not. */
async function copyImageUrl(url: string): Promise<boolean> {
  try {
    const response = await fetch(url);
    if (!response.ok) {
      return false;
    }
    const png = await asPng(await response.blob());
    await navigator.clipboard.write([new ClipboardItem({ "image/png": png })]);
    return true;
  } catch {
    return false;
  }
}

/** Copies the picture at [url] and says whether it worked. */
export async function copyImage(url: string): Promise<void> {
  const copied = await copyImageUrl(url);
  const t = L10n.current;
  showAppSnack(copied ? t.imageCopied : t.imageCopyFailed, { icon: copied ? Copy : CircleAlert, kind: copied ? "normal" : "danger" });
}
