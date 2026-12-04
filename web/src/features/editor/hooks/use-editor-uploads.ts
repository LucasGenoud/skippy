"use client";

import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { CircleAlert } from "@/lib/theme/material-icons";
import { showAppSnack } from "@/components/common/snack";
import { filesWithinLimit } from "@/features/notes/note-actions";
import { clipboardHandles } from "@/lib/browser/data-transfer";
import { useT } from "@/lib/i18n";
import type { Attachment } from "@/lib/models";
import { useNotesController } from "@/lib/store";
import { DURATION } from "@/lib/theme/motion";
import { newId } from "@/lib/util/id";
import { mimeFromName, pastedFileName } from "@/lib/util/mime";
import type { PendingUpload } from "../parts/attachments";

// A local preview outlives its upload until the tile has faded out.
const PREVIEW_REVOKE_DELAY_MS = DURATION.slow * 2;

export interface EditorUploads {
  /** Files on their way up, shown as tiles. */
  readonly pending: readonly PendingUpload[];
  /** Whether anything (a tile or a picture going into the text) is uploading. */
  readonly busy: boolean;
  /** Uploads [files], over-size ones left out; [failure] is what a failure says. */
  upload(files: readonly File[], failure: string): Promise<void>;
}

/**
 * Attaching files to the open note: from the pickers, a drop, or a paste.
 * A markdown note places a picture in its text ([placeInline]) instead of
 * tiling it; the progress bar stands in while it uploads.
 */
export function useEditorUploads(
  noteId: string,
  options: { readonly acceptsPaste: boolean; readonly placeInline: (attachment: Attachment) => void },
): EditorUploads {
  const t = useT();
  const notes = useNotesController();
  const [pending, setPending] = useState<readonly PendingUpload[]>([]);
  const [inline, setInline] = useState(0);

  const fail = (message: string): void => {
    showAppSnack(message, { icon: CircleAlert, kind: "danger" });
  };

  // A markdown note places a picture in its text, so no tile stands in for
  // it; the progress bar does.
  const uploadInline = async (file: File, mime: string, failure: string): Promise<boolean> => {
    setInline((n) => n + 1);
    try {
      options.placeInline(await notes.uploadFile(noteId, file, mime, file.name));
      return true;
    } catch {
      fail(failure);
      return false;
    } finally {
      setInline((n) => n - 1);
    }
  };

  const uploadTile = async (file: File, mime: string, failure: string): Promise<boolean> => {
    const previewUrl = mime.startsWith("image/") ? URL.createObjectURL(file) : null;
    const upload: PendingUpload = { key: newId(), name: file.name, mime, size: file.size, previewUrl };
    setPending((u) => [...u, upload]);
    try {
      await notes.uploadFile(noteId, file, mime, file.name);
      return true;
    } catch {
      fail(failure);
      return false;
    } finally {
      setPending((u) => u.filter((x) => x !== upload));
      if (previewUrl) {
        setTimeout(() => URL.revokeObjectURL(previewUrl), PREVIEW_REVOKE_DELAY_MS);
      }
    }
  };

  const upload = async (files: readonly File[], failure: string): Promise<void> => {
    for (const file of filesWithinLimit(files)) {
      const mime = file.type || mimeFromName(file.name);
      const placed = notes.noteById(noteId)?.kind === "markdown" && mime.startsWith("image/");
      const ok = placed ? await uploadInline(file, mime, failure) : await uploadTile(file, mime, failure);
      if (!ok) {
        return;
      }
    }
  };

  // The paste listener lives for the whole session; it calls the latest upload.
  const uploadRef = useRef(upload);
  useLayoutEffect(() => {
    uploadRef.current = upload;
  });

  // Files on the clipboard attach to this note; a plain text paste is left alone.
  const pasteFailure = t.pasteUploadFailed;
  useEffect(() => {
    if (!options.acceptsPaste) {
      return;
    }
    const onPaste = (event: ClipboardEvent): void => {
      const files = clipboardHandles(event.clipboardData);
      if (files.length === 0) {
        return;
      }
      event.preventDefault();
      event.stopImmediatePropagation();
      const named = files.map((f) => new File([f], pastedFileName(f.type || mimeFromName(f.name), f.name), { type: f.type }));
      void uploadRef.current(named, pasteFailure);
    };
    window.addEventListener("paste", onPaste, true);
    return () => window.removeEventListener("paste", onPaste, true);
  }, [options.acceptsPaste, pasteFailure]);

  return { pending, busy: pending.length > 0 || inline > 0, upload };
}
