"use client";

import { memo, useState } from "react";
import { CircleAlert, Copy, Download, File as FileIcon, ImageOff, X } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { showAppSnack } from "@/components/common/snack";
import { useT } from "@/lib/i18n";
import { isAudioAttachment, isImageAttachment, type Attachment } from "@/lib/models/note";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { formatBytes } from "@/lib/util/mime";
import { canCopyImages, copyImageUrl, isSvg } from "../lib/image-clipboard";
import { downloadUrl } from "@/lib/browser/files";
import { ImageViewer } from "./image-viewer";
import { knownAspect, learnAspect } from "@/features/notes/card/note-image";

// What a note carries besides its text (`attachment_tiles.dart`,
// `image_mosaic.dart` in its editor style): every picture in one mosaic, then
// the other files, each group followed by placeholders for the ones still
// uploading, so a tile appears where its attachment will land. Audio is played
// by the audio body instead.
//
//   1 picture       2+ pictures (3 across once the editor is 520px wide)
//   +----------+    +----+----+
//   |  its own |    |    |    |   square tiles, at most 240px tall,
//   |  shape   |    +----+----+   gliding to their new place on a change
//   +----------+    |    |
//                   +----+

/** A file on its way up: the bytes are already here, so an image previews at once. */
export interface PendingUpload {
  readonly key: string;
  readonly name: string;
  readonly mime: string;
  readonly size: number;
  /** An object URL of the picked image, or null for other files. */
  readonly previewUrl: string | null;
}

/** A lone picture's height: its own shape, between these bounds (`_minSingleHeight`, `_editorMaxHeight`). */
const SINGLE_MIN_PX = 48;
const SINGLE_MAX_PX = 320;
/** What a lone picture is given before it has loaded and told its shape. */
const SINGLE_ESTIMATE_ASPECT = 16 / 9;

export function AttachmentTiles({
  attachments,
  uploading,
  urlOf,
  onRemove,
}: {
  attachments: readonly Attachment[];
  uploading: readonly PendingUpload[];
  urlOf(attachment: Attachment): string;
  /** Null makes the tiles read-only (a note in Trash). */
  onRemove: ((attachment: Attachment) => void) | null;
}) {
  const reduced = useReducedMotion();
  const [viewing, setViewing] = useState<number | null>(null);
  const transition = transitionFor(TRANSITION.base, reduced);
  const images = attachments.filter(isImageAttachment);
  const files = attachments.filter((a) => !isImageAttachment(a) && !isAudioAttachment(a));
  const pendingImages = uploading.filter((u) => u.mime.startsWith("image/"));
  const pendingFiles = uploading.filter((u) => !u.mime.startsWith("image/"));
  const tileCount = images.length + pendingImages.length;
  const single = tileCount === 1;
  const tileMotion = {
    layout: "position" as const,
    initial: { opacity: 0, scale: 0.96 },
    animate: { opacity: 1, scale: 1 },
    exit: { opacity: 0, scale: 0.96 },
    transition,
  };
  return (
    <div className="flex flex-col">
      <AnimatePresence initial={false}>
        {tileCount > 0 ? (
          <motion.div
            key="mosaic"
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: "auto" }}
            exit={{ opacity: 0, height: 0 }}
            transition={transition}
            className="@container"
          >
            <div className={cn("mb-3 grid gap-2", single ? "grid-cols-1" : tileCount > 2 ? "grid-cols-2 @[520px]:grid-cols-3" : "grid-cols-2")}>
              <AnimatePresence initial={false} mode="popLayout">
                {images.map((a, i) => (
                  <motion.div key={a.id} {...tileMotion}>
                    <ImageTile attachment={a} url={urlOf(a)} single={single} onOpen={() => setViewing(i)} onRemove={onRemove ? () => onRemove(a) : null} />
                  </motion.div>
                ))}
                {pendingImages.map((u) => (
                  <motion.div key={u.key} {...tileMotion}>
                    <UploadingImage upload={u} single={single} />
                  </motion.div>
                ))}
              </AnimatePresence>
            </div>
          </motion.div>
        ) : null}
        {files.map((a) => (
          <motion.div
            key={a.id}
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: "auto" }}
            exit={{ opacity: 0, height: 0 }}
            transition={transition}
            className="overflow-hidden"
          >
            <FileTile attachment={a} url={urlOf(a)} onRemove={onRemove ? () => onRemove(a) : null} />
          </motion.div>
        ))}
        {pendingFiles.map((u) => (
          <motion.div
            key={u.key}
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: "auto" }}
            exit={{ opacity: 0, height: 0 }}
            transition={transition}
            className="overflow-hidden"
          >
            <UploadingFile upload={u} />
          </motion.div>
        ))}
      </AnimatePresence>
      <ImageViewer images={images} index={viewing} urlOf={urlOf} onClose={() => setViewing(null)} />
    </div>
  );
}

/** The box a tile fills: a lone picture's own shape, or a square of the grid. */
function tileBox(single: boolean, aspect: number | null): { className: string; style: React.CSSProperties } {
  if (!single) {
    return { className: "aspect-square max-h-60 w-full", style: {} };
  }
  return { className: "w-full", style: { aspectRatio: aspect ?? SINGLE_ESTIMATE_ASPECT, minHeight: SINGLE_MIN_PX, maxHeight: SINGLE_MAX_PX } };
}

const OVERLAY_BUTTON = "text-white hover:bg-white/15 hover:text-white";

const ImageTile = memo(function ImageTile({
  attachment,
  url,
  single,
  onOpen,
  onRemove,
}: {
  attachment: Attachment;
  url: string;
  single: boolean;
  onOpen(): void;
  onRemove: (() => void) | null;
}) {
  const t = useT();
  const [broken, setBroken] = useState(false);
  // A picture the card already showed opens at its shape, with no resize.
  const [aspect, setAspect] = useState<number | null>(() => knownAspect(attachment.id));
  const [loaded, setLoaded] = useState(false);
  const name = attachment.filename || t.imageWord;
  const box = tileBox(single, aspect);
  const copy = async (): Promise<void> => {
    const copied = await copyImageUrl(url);
    showAppSnack(copied ? t.imageCopied : t.imageCopyFailed, { icon: copied ? Copy : CircleAlert, kind: copied ? "normal" : "danger" });
  };
  return (
    <div
      className={cn(
        "group relative overflow-hidden rounded-md bg-surface-container-highest transition-[aspect-ratio] duration-240 ease-standard",
        box.className,
      )}
      style={box.style}
    >
      <button
        type="button"
        className="absolute inset-0 outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50 focus-visible:ring-inset"
        aria-label={t.viewThing(name)}
        onClick={onOpen}
      >
        {broken ? (
          <span className="flex size-full items-center justify-center text-on-surface-variant">
            <ImageOff aria-hidden className="size-6" />
          </span>
        ) : (
          <img
            src={url}
            alt={name}
            loading="lazy"
            decoding="async"
            onLoad={(e) => {
              const img = e.currentTarget;
              if (img.naturalWidth > 0 && img.naturalHeight > 0) {
                const ratio = img.naturalWidth / img.naturalHeight;
                learnAspect(attachment.id, ratio);
                setAspect(ratio);
              }
              setLoaded(true);
            }}
            onError={() => setBroken(true)}
            className={cn("picture-edge size-full rounded-md object-cover transition-opacity duration-240 ease-standard", loaded ? "opacity-100" : "opacity-0")}
          />
        )}
      </button>
      <div className="absolute top-2 right-2 flex overflow-hidden rounded-md bg-black/55 opacity-100 transition-opacity duration-150 ease-standard sm:opacity-0 sm:group-focus-within:opacity-100 sm:group-hover:opacity-100">
        {canCopyImages() && !isSvg(attachment.mime, attachment.filename) ? (
          <IconButton size="sm" label={t.copyImage} icon={<Copy />} className={OVERLAY_BUTTON} onClick={() => void copy()} />
        ) : null}
        <IconButton size="sm" label={t.downloadImage} icon={<Download />} className={OVERLAY_BUTTON} onClick={() => void downloadUrl(url, name)} />
        {onRemove ? <IconButton size="sm" label={t.removeImage} icon={<X />} className={OVERLAY_BUTTON} onClick={onRemove} /> : null}
      </div>
    </div>
  );
});

function UploadingImage({ upload, single }: { upload: PendingUpload; single: boolean }) {
  const t = useT();
  const box = tileBox(single, null);
  return (
    <div className={cn("relative flex items-center justify-center overflow-hidden rounded-md bg-surface-container-highest", box.className)} style={box.style}>
      {upload.previewUrl ? <img src={upload.previewUrl} alt="" className="absolute inset-0 size-full object-cover opacity-50" /> : null}
      <span
        role="status"
        aria-label={t.uploading(formatBytes(upload.size))}
        className="absolute size-7 animate-spin-pulse rounded-full border-[2.5px] border-white/40 border-t-primary"
      />
    </div>
  );
}

function UploadingFile({ upload }: { upload: PendingUpload }) {
  const t = useT();
  return (
    <div className="mb-2 flex items-center gap-2.5 rounded-md bg-on-surface/6 px-3 py-2">
      <FileIcon aria-hidden className="size-5 text-on-surface-variant/60" />
      <span className="min-w-0 flex-1">
        <span className="block truncate text-sm text-on-surface-variant">{upload.name || t.fileWord}</span>
        <span className="block text-2xs text-on-surface-variant">{t.uploading(formatBytes(upload.size))}</span>
      </span>
      <span
        role="status"
        aria-label={t.uploading(formatBytes(upload.size))}
        className="size-4 animate-spin-pulse rounded-full border-2 border-on-surface-variant/30 border-t-primary"
      />
    </div>
  );
}

const FileTile = memo(function FileTile({ attachment, url, onRemove }: { attachment: Attachment; url: string; onRemove: (() => void) | null }) {
  const t = useT();
  const name = attachment.filename || t.fileWord;
  return (
    <div className="mb-2 flex items-center gap-1 rounded-md bg-on-surface/6 transition-colors duration-150 ease-standard hover:bg-on-surface/9">
      <button
        type="button"
        aria-label={t.saveFile(name)}
        onClick={() => void downloadUrl(url, name)}
        className="flex min-w-0 flex-1 items-center gap-2.5 rounded-md px-3 py-2 text-left outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
      >
        <FileIcon aria-hidden className="size-5 shrink-0 text-on-surface-variant" />
        <span className="min-w-0 flex-1">
          <span className="block truncate text-sm text-on-surface">{name}</span>
          <span className="block text-2xs text-on-surface-variant">{formatBytes(attachment.size)}</span>
        </span>
        <Download aria-hidden className="size-4 shrink-0 text-on-surface-variant" />
      </button>
      {onRemove ? <IconButton size="sm" label={t.removeFile} icon={<X />} className="mr-1" onClick={onRemove} /> : null}
    </div>
  );
});
