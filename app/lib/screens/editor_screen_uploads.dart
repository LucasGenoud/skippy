part of 'editor_screen.dart';

/// Attaching files: the picker, the paperclip, drag-drop and paste all go
/// through [_uploadAll], which enforces the size cap and reports failures.
extension _EditorUploads on _EditorScreenState {
  /// Shared upload path for the image picker, the paperclip, and drag-drop:
  /// enforces the size cap, drives the progress bar, and reports failures
  /// with [failureMessage].
  Future<void> _uploadAll(
    List<DroppedFile> files, {
    required String failureMessage,
  }) async {
    final accepted = withinUploadLimit(files);
    if (accepted.isEmpty) return;
    _ensureNote();
    final id = _noteId!;
    _rebuild(() => _uploading = true);
    try {
      for (final f in accepted) {
        // A markdown note places a picture in its text, so no mosaic tile
        // stands in for it; the progress bar does.
        final inline =
            _kind == NoteKind.markdown && f.mime.startsWith('image/');
        if (!inline) {
          _rebuild(() => _pendingUploads.add(f));
        }
        try {
          final attachment = await _store.uploadFile(
            id,
            f.bytes,
            f.mime,
            f.name,
          );
          if (inline && mounted) {
            _placeInline(attachment);
          }
        } finally {
          if (mounted) _rebuild(() => _pendingUploads.remove(f));
        }
      }
    } catch (_) {
      showAppSnack(
        failureMessage,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
    } finally {
      if (mounted) _rebuild(() => _uploading = false);
    }
  }

  /// Writes [attachment] into the markdown at the caret, on its own line.
  void _placeInline(Attachment attachment) {
    final value = _contentController.value;
    final placed = placeAsParagraph(
      value.text,
      value.selection.isValid ? value.selection.extentOffset : -1,
      inlineImageToken(attachment.id),
    );
    _contentController.value = TextEditingValue(
      text: placed.text,
      selection: TextSelection.collapsed(offset: placed.caret),
    );
  }

  Future<void> _pickImage() async {
    // Adding a picture is a deliberate step away from typing, and the picker
    // it opens is a native screen: leaving a field focused across that
    // round-trip is what leaves the keyboard stuck up over the note (and,
    // after closing it, over the grid).
    dismissKeyboard();
    _ensureNote();
    try {
      final picked = await pickNoteImages(context);
      await _uploadAll(picked, failureMessage: L10n.current.uploadImageFailed);
    } catch (_) {
      showAppSnack(
        L10n.current.uploadImageFailed,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
    }
  }

  /// Attach any files (documents, archives, audio…). Images render inline;
  /// everything else becomes a download tile.
  Future<void> _pickFile() async {
    // Same native round-trip as [_pickImage].
    dismissKeyboard();
    _ensureNote();
    try {
      await _uploadAll(
        await pickAnyFiles(),
        failureMessage: L10n.current.uploadFileFailed,
      );
    } catch (_) {
      showAppSnack(
        L10n.current.uploadFileFailed,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
    }
  }

  /// Files dragged in from the OS attach to this note (web only).
  Future<void> _addDroppedFiles(List<DroppedFile> files) async {
    if (!_can.canUseAsNote) {
      return;
    }
    await _uploadAll(files, failureMessage: L10n.current.dropUploadFailed);
  }

  /// Files on the clipboard attach to this note: a pasted screenshot renders
  /// inline like any other image, a pasted file becomes a download tile.
  Future<void> _addPastedFiles(List<DroppedFile> files) async {
    if (!_can.canUseAsNote) {
      return;
    }
    await _uploadAll(files, failureMessage: L10n.current.pasteUploadFailed);
  }
}
