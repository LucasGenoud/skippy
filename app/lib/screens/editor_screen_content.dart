part of 'editor_screen.dart';

/// The editor's body: title, text, audio, chips and link previews.
extension _EditorContent on _EditorScreenState {
  Widget _titleField({required bool trashed}) {
    return TextField(
      controller: _titleController,
      focusNode: _titleFocus,
      readOnly: trashed || _rewriting,
      enabled: !trashed,
      maxLines: null,
      // Flutter defaults to `none`, which tells the keyboard to stop
      // capitalizing. A title is a line someone writes, so ask for what the
      // platform would do anyway.
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.next,
      // Enter moves on to the body. A checklist has no single body field, so
      // `next` traversal carries the caret to its new-item row instead.
      onSubmitted: (_) {
        if (_kind != NoteKind.checklist) {
          _contentFocus.requestFocus();
        }
      },
      contentInsertionConfiguration: PasteFileArea.insertionOf(context),
      style: Theme.of(
        context,
      ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: context.l10n.title,
        border: InputBorder.none,
      ),
    );
  }

  Widget? _linkPreviews(Note? note) {
    if (note == null || findUrls(noteLinkText(note)).isEmpty) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: LinkPreviewList(
        text: noteLinkText(note),
        onSummarize: NoteAvailability(_store, note).canSummarizeLinks
            ? _summarizeUrl
            : null,
        summarizingUrls: _summaryAborts.keys.toSet(),
        onStopSummarize: _stopSummarizing,
      ),
    );
  }

  /// What sits under the note while composing: the link picker, the markdown
  /// toolbar, upload progress, and the bottom bar.
  List<Widget> _composeBars(
    Note? note,
    SettingsStore settings, {
    required bool trashed,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return [
      AnimatedReveal(
        child: _linkQuery == null || trashed
            ? null
            : NoteLinkPicker(
                notes: _store.linkTargets(_linkQuery!, excludeId: _noteId),
                query: _linkQuery!,
                onPick: _insertNoteLink,
              ),
      ),
      // Formatting accessory bar while writing markdown. The tap region stops
      // a click on it from counting as a click away from the body.
      ComposeBarReveal(
        child:
            _kind == NoteKind.markdown &&
                _formatBarShown &&
                !_previewMarkdown &&
                !_finding &&
                !trashed
            ? TextFieldTapRegion(
                child: Focus(
                  focusNode: _formatBarFocus,
                  child: Padding(
                    // Lined up with the bottom bar's buttons, clear of its
                    // hairline below.
                    padding: const EdgeInsets.fromLTRB(
                      kSpaceMd,
                      kSpaceXs,
                      kSpaceMd,
                      kSpaceSm,
                    ),
                    child: MarkdownToolbar(
                      controller: _contentController,
                      focusNode: _contentFocus,
                      span: _EditorExpansion.of(context)?.value ?? false
                          ? MarkdownToolbarSpan.hug
                          : MarkdownToolbarSpan.fill,
                    ),
                  ),
                ),
              )
            : null,
      ),
      AnimatedReveal(
        child: _uploading ? const LinearProgressIndicator(minHeight: 2) : null,
      ),
      DecoratedBox(
        key: widget.modal ? null : const Key('editor-bottom-separator'),
        decoration: BoxDecoration(
          border: widget.modal
              ? null
              : Border(top: BorderSide(color: hairlineColor(scheme))),
        ),
        // A frame after the app bar's buttons, for the same reason.
        child: DeferredBuild(
          frames: 2,
          placeholder: EditorBottomBar.placeholder(context),
          child: EditorBottomBar(
            trashed: trashed,
            purpose: _can.isTemplate ? NotePurpose.template : NotePurpose.note,
            editedStamp: note == null
                ? ''
                : context.l10n.editedStamp(
                    settings.editedLabel(note.updatedAt),
                  ),
            onPalette: trashed
                ? null
                : () => ColorPickerSheet.show(
                    context,
                    selected: () => _note?.color ?? 'default',
                    onSelect: _setColor,
                    selectedPattern: () => _note?.pattern ?? NotePattern.none,
                    onSelectPattern: _setPattern,
                  ),
            // Labelling is available from the first moment, like colour and
            // pin: filing a note is often the first thing you do, and the draft
            // materializes on demand.
            onLabels: trashed ? null : _editLabels,
            onReminder: _can.canUseAsNote ? _editReminder : null,
            onImage: !_can.canUseAsNote || _uploading ? null : _pickImage,
            onAttach: !_can.canUseAsNote || _uploading ? null : _pickFile,
            onUndo: trashed || !_history.canUndo ? null : _undo,
            onRedo: trashed || !_history.canRedo ? null : _redo,
          ),
        ),
      ),
    ];
  }

  /// The note's main content area: checklist rows, rendered markdown
  /// preview, or the (highlightable) plain text field.
  Widget _contentEditor({required bool trashed, required String query}) {
    if (_kind == NoteKind.audio) {
      return _audioEditor(trashed: trashed, query: query);
    }
    if (_kind == NoteKind.drawing) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: kSpaceMd),
        child: DrawingCanvas(
          drawing: Drawing.parse(_contentController.text),
          onChanged: trashed
              ? null
              : (drawing) => _setDataContent(drawing.encode()),
        ),
      );
    }
    if (_kind == NoteKind.tracker) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: kSpaceMd),
        child: TrackerEditor(
          tracker: Tracker.parse(_contentController.text),
          today: DateTime.now(),
          onChanged: trashed
              ? null
              : (tracker) => _setDataContent(tracker.encode()),
        ),
      );
    }
    if (_kind == NoteKind.checklist) {
      return AnimatedChecklist(
        items: _items,
        readOnly: trashed || _rewriting,
        autofocusNew: widget.addChecklistItem && !trashed,
        highlightQuery: query,
        // Suggestions come from THIS note's checked history only, never
        // from other notes.
        suggestionsFor: (q, exclude) =>
            _store.suggestionsFor(_noteId, q, exclude: exclude),
        onToggle: _toggleItem,
        onItemTextChanged: _updateItemText,
        onRemove: _removeItem,
        onClearChecked: _clearCheckedItems,
        onAdd: _addItem,
        onInsertAfter: _insertItemAfter,
        onReorderItems: _setItems,
        reminders: _note?.itemReminders ?? const {},
        onSetReminder: _can.canUseAsNote ? _editItemReminder : null,
        onIndentItem: trashed ? null : _indentItem,
        showChecked: _settings.showCheckedItems,
        onShowCheckedChanged: _settings.setShowCheckedItems,
        focusComposer: _composerFocusRequests,
      );
    }
    if (_kind == NoteKind.markdown) {
      // Source and preview cross-fade in place rather than cutting over.
      return AnimatedSwap(
        state: _previewMarkdown,
        inPlace: InPlaceResize.follow,
        child: _previewMarkdown
            ? _markdownPreview(trashed: trashed)
            : _textEditor(trashed: trashed, query: query),
      );
    }
    return _textEditor(trashed: trashed, query: query);
  }

  Widget _markdownPreview({required bool trashed}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      // MarkdownBody's selectable mode owns the selection paint and gesture
      // handling. Wrapping it in a SelectionArea creates a second, offset
      // selection highlight on web.
      child: MarkdownBody(
        data: _contentController.text.isEmpty
            ? '*${context.l10n.nothingToPreview}*'
            : separateInlineImages(
                markdownNoteLinks(
                  _contentController.text,
                  titleFor: _store.linkTitleFor,
                ),
              ),
        selectable: true,
        styleSheet: noteMarkdownStyle(Theme.of(context)),
        builders: noteMarkdownBuilders(CodeBlockMode.interactive),
        inlineSyntaxes: noteInlineSyntaxes,
        imageBuilder: inlineImageBuilder(
          attachments: _note?.attachments ?? const [],
          urlFor: _store.fileUrl,
        ),
        checkboxBuilder: _previewTaskBox(trashed: trashed),
        // A tap on preview text returns to its markdown source. Drag and
        // long-press gestures remain owned by the selectable text.
        onTapText: trashed ? null : _editMarkdownFromPreview,
        onTapLink: (text, href, title) {
          if (href == null) {
            return;
          }
          if (noteIdFromHref(href) case final String id) {
            _openLinkedNote(id);
            return;
          }
          launchSafeLink(href);
        },
      ),
    );
  }

  /// Draws the preview's task boxes, tappable to tick without leaving the
  /// preview. The renderer hands over only checked or not, in document order,
  /// so each box takes the next position as it is drawn; the modulo keeps that
  /// right should the renderer draw the same document twice.
  MarkdownCheckboxBuilder _previewTaskBox({required bool trashed}) {
    final count = taskCount(_contentController.text);
    var next = 0;
    return (checked) {
      final index = count == 0 ? 0 : next++ % count;
      return PreviewTaskBox(
        checked: checked,
        onTap: trashed || _rewriting ? null : () => _toggleTask(index),
      );
    };
  }

  /// Ticks a task from the preview. The source changes like any typed edit,
  /// so it is saved, versioned and undoable the same way.
  void _toggleTask(int index) {
    final text = toggleTask(_contentController.text, index);
    if (text == _contentController.text) {
      return;
    }
    _contentController.value = _contentController.value.copyWith(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: TextRange.empty,
    );
  }

  Widget _textEditor({required bool trashed, required String query}) {
    return HighlightedTextField(
      controller: _contentController,
      focusNode: _contentFocus,
      readOnly: trashed || _rewriting,
      query: query,
      monospace: _kind == NoteKind.markdown,
      // Focus is requested after the open transition settles (see initState)
      // so iOS doesn't raise the keyboard mid-animation.
      autofocus: false,
    );
  }

  /// Switches a markdown note between its rendered and source forms.
  /// Grows the modal to fill the window, or back to its floating size.
  Widget _expandButton(ValueNotifier<bool> expansion) => StateCrossFade(
    state: expansion.value,
    alignment: AlignmentDirectional.center,
    child: AppIconButton(
      icon: Icon(
        expansion.value ? Icons.close_fullscreen : Icons.open_in_full,
        size: 20,
      ),
      tooltip: expansion.value
          ? context.l10n.exitFullScreen
          : context.l10n.fullScreen,
      onPressed: () => expansion.value = !expansion.value,
    ),
  );

  /// Says this is the template itself rather than a note, and offers the note.
  Widget _templateBanner() {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpaceSm),
      child: SizedBox(
        height: kMinInteractiveDimension,
        child: Row(
          children: [
            Icon(
              Icons.dashboard_customize_outlined,
              size: kCompactIconSize,
              color: muted,
            ),
            const SizedBox(width: kSpaceSm),
            Expanded(
              child: Text(
                context.l10n.template,
                style: theme.textTheme.labelLarge?.copyWith(color: muted),
              ),
            ),
            if (_can.canStartNote)
              TextButton(
                onPressed: _useTemplate,
                child: Text(context.l10n.useTemplate),
              ),
          ],
        ),
      ),
    );
  }

  Widget _markdownModeButton() => StateCrossFade(
    state: _previewMarkdown,
    alignment: AlignmentDirectional.center,
    child: AppIconButton(
      icon: Icon(
        _previewMarkdown ? Icons.edit_outlined : Icons.visibility_outlined,
      ),
      tooltip: _previewMarkdown
          ? context.l10n.editMarkdown
          : context.l10n.preview,
      onPressed: () => _setMarkdownPreview(!_previewMarkdown),
    ),
  );

  /// The bar follows focus into its own buttons, so keyboard users can reach it.
  void _syncFormatBar() {
    final shown = _contentFocus.hasFocus || _formatBarFocus.hasFocus;
    if (shown == _formatBarShown || !mounted) {
      return;
    }

    _rebuild(() => _formatBarShown = shown);
  }

  void _setMarkdownPreview(bool preview) {
    if (_previewMarkdown == preview) return;
    if (preview) _contentFocus.unfocus();
    _rebuild(() => _previewMarkdown = preview);
    if (!preview) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _contentFocus.requestFocus();
      });
    }
  }

  void _editMarkdownFromPreview() {
    _setMarkdownPreview(false);
  }

  /// Whether the menu offers to run Whisper again: an editable audio note
  /// with a clip, in a workspace that transcribes, not already transcribing.
  bool _canTranscribe(Note? note, NoteAvailability can) {
    if (note == null || note.trashed || !can.canEdit) {
      return false;
    }
    return note.audioClip != null &&
        !note.transcribing &&
        _settings.transcriptionReadyIn(_store.aiIn(note.workspaceId));
  }

  /// Audio note: the clip player on top, then the transcript, a live
  /// "Transcribing…" animation while Whisper runs, a retry affordance if it
  /// failed, otherwise the transcript as an editable text field.
  Widget _audioEditor({required bool trashed, required String query}) {
    final note = _note;
    final clip = note?.audioClip;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (clip != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: AudioPlayerBar(url: _store.fileUrl(clip)),
          ),
        // Transcribing, failed, and the transcript itself come and go as the
        // server works; each grows in or out rather than jumping.
        AnimatedPresence(
          layout: (children) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
          children: [
            if (note?.transcribing ?? false)
              const Padding(
                key: ValueKey('transcribing'),
                padding: EdgeInsets.only(top: 8, bottom: 8),
                child: TranscribingIndicator(),
              ),
            if (!(note?.transcribing ?? false) &&
                (note?.transcriptFailed ?? false))
              Padding(
                key: const ValueKey('transcript-failed'),
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: TranscriptFailed(
                  onRetry: _canTranscribe(note, NoteAvailability(_store, note))
                      ? () => _store.retranscribe(_noteId!)
                      : null,
                ),
              ),
            if (!(note?.transcribing ?? false))
              HighlightedTextField(
                key: const ValueKey('transcript'),
                controller: _contentController,
                focusNode: _contentFocus,
                readOnly: trashed,
                query: query,
                autofocus: false,
              ),
          ],
        ),
      ],
    );
  }

  /// Reminder and label chips shown under the note content.
  Widget _metaChips(Note note, SettingsStore settings, List<Label> labels) {
    final trashed = note.trashed;
    final chips = <Widget>[
      if (note.reminderAt != null)
        InputChip(
          key: const ValueKey('reminder'),
          avatar: const Icon(Icons.calendar_today_outlined, size: 16),
          label: Text(_reminderLabel(note, settings)),
          visualDensity: VisualDensity.compact,
          onPressed: trashed ? null : _editReminder,
          onDeleted: trashed
              ? null
              : () {
                  _store.setReminder(note.id, null);
                },
        ),
      if (settings.locationReminderForNote(note.id)
          case final locationReminder?)
        if (settings.savedLocationById(locationReminder.locationId)
            case final location?)
          InputChip(
            key: const ValueKey('location-reminder'),
            avatar: const Icon(Icons.location_on_outlined, size: 16),
            label: Text('${locationReminder.label} · ${location.name}'),
            visualDensity: VisualDensity.compact,
            onPressed: trashed ? null : _editReminder,
            onDeleted: trashed
                ? null
                : () {
                    settings.removeLocationReminder(note.id);
                  },
          ),
      for (final label in labels) _labelChip(context, label, trashed, note.id),
    ];
    return ChipRow(chips: chips, padding: const EdgeInsets.only(top: 12));
  }

  String _reminderLabel(Note note, SettingsStore settings) =>
      '${settings.reminderLabel(note.reminderAt!)}'
      '${note.reminderRepeat == null ? '' : ' · ${note.reminderRepeat!.label}'}';

  /// One label chip in the editor: a neutral chip led by the label's icon
  /// (custom or default) in its colour.
  Widget _labelChip(
    BuildContext context,
    Label label,
    bool trashed,
    String noteId,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final tint = labelColor(label, scheme.onSurfaceVariant);
    return InputChip(
      key: ValueKey('label-${label.id}'),
      avatar: Icon(labelIcon(label), size: 16, color: tint),
      label: Text(label.name),
      visualDensity: VisualDensity.compact,
      onDeleted: trashed
          ? null
          : () => _store.toggleLabelOnNote(noteId, label.id),
      onPressed: trashed ? null : () => LabelsSheet.show(context, noteId),
    );
  }
}
