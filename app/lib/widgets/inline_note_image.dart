import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/note.dart';
import '../state/inline_images.dart';
import '../theme.dart';
import '../util/attachment_image.dart';
import '../util/motion.dart';
import '../util/note_image.dart';

/// Draws the pictures a markdown note places in its text: its own
/// attachments by id, and plain web images as the renderer always has.
MarkdownImageBuilder inlineImageBuilder({
  required List<Attachment> attachments,
  required String Function(Attachment attachment) urlFor,
}) {
  return (uri, title, alt) {
    final id = attachmentIdFromSrc(uri);
    if (id == null) {
      return _webImage(uri);
    }

    final attachment = attachments.where((a) => a.id == id).firstOrNull;
    if (attachment == null) {
      return const _MissingImage();
    }
    return InlineNoteImage(attachment: attachment, url: urlFor(attachment));
  };
}

Widget _webImage(Uri uri) {
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    return const SizedBox.shrink();
  }
  return Image.network(
    uri.toString(),
    errorBuilder: (context, _, _) => const SizedBox.shrink(),
  );
}

/// One attachment drawn at its own shape, as wide as the text, under a
/// height cap so a tall screenshot does not take over the note.
class InlineNoteImage extends StatelessWidget {
  final Attachment attachment;
  final String url;

  const InlineNoteImage({
    super.key,
    required this.attachment,
    required this.url,
  });

  static const double _maxHeight = 480;

  /// Room held for the picture until it decodes, so text below it moves
  /// once, smoothly, rather than jumping from nothing.
  static const double _placeholderHeight = 120;

  /// About a wide editor's text column, in logical pixels; the decoder
  /// needs no more.
  static const double _decodeWidth = 640;
  static const int _maxDecode = 1280;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpaceXs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: _maxHeight),
        child: AnimatedSize(
          duration: Motion.reduced(context) ? Duration.zero : Motion.base,
          curve: Motion.standard,
          alignment: Alignment.topCenter,
          child: ClipRRect(
            borderRadius: kBorderRadius,
            child: isSvgAttachment(attachment) ? _svg() : _raster(context),
          ),
        ),
      ),
    );
  }

  Widget _svg() => SvgPicture.network(
    url,
    width: double.infinity,
    fit: BoxFit.contain,
    alignment: Alignment.centerLeft,
    placeholderBuilder: (context) => _placeholder(context),
  );

  Widget _raster(BuildContext context) {
    final pixels = MediaQuery.devicePixelRatioOf(context) * _decodeWidth;
    return Image(
      image: ResizeImage.resizeIfNeeded(
        pixels.round().clamp(0, _maxDecode),
        null,
        AttachmentImage(attachmentId: attachment.id, url: url),
      ),
      width: double.infinity,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      semanticLabel: attachment.filename,
      // The placeholder cross-fades into the picture while [AnimatedSize]
      // above eases the height between them.
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        final loaded = frame != null || wasSynchronouslyLoaded;
        return AnimatedSwitcher(
          duration: Motion.reduced(context) ? Duration.zero : Motion.base,
          child: loaded
              ? KeyedSubtree(key: const ValueKey('image'), child: child)
              : KeyedSubtree(
                  key: const ValueKey('placeholder'),
                  child: _placeholder(context),
                ),
        );
      },
      errorBuilder: (context, _, _) => const _MissingImage(),
    );
  }

  Widget _placeholder(BuildContext context) => SizedBox(
    height: _placeholderHeight,
    width: double.infinity,
    child: ColoredBox(color: NoteImage.placeholderOf(context)),
  );
}

/// A picture the note no longer has, or one that failed to load.
class _MissingImage extends StatelessWidget {
  const _MissingImage();

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.broken_image_outlined,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}
