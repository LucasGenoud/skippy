import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/note.dart';
import '../state/inline_images.dart';
import '../state/picture_shapes.dart';
import '../theme.dart';
import '../util/attachment_image.dart';
import '../util/motion.dart';
import '../util/note_image.dart';
import 'animated_swap.dart';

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
///
/// A picture seen before on this device has its room from the first frame
/// ([PictureShapes]). A new one starts as a placeholder and resizes once.
class InlineNoteImage extends StatefulWidget {
  final Attachment attachment;
  final String url;

  const InlineNoteImage({
    super.key,
    required this.attachment,
    required this.url,
  });

  @override
  State<InlineNoteImage> createState() => _InlineNoteImageState();
}

class _InlineNoteImageState extends State<InlineNoteImage> {
  static const double _maxHeight = 480;

  /// Room held for a picture never seen before, until its shape is known.
  static const double _placeholderHeight = 120;

  /// The height a known shape is described at; [_FitShape] scales it.
  static const double _shapeHeight = 1000;

  /// About a wide editor's text column, in logical pixels; the decoder
  /// needs no more.
  static const double _decodeWidth = 640;
  static const int _maxDecode = 1280;

  double? _shape;
  bool _failed = false;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    _onPicture,
    onError: (_, _) => _update(() => _failed = true),
  );

  /// The stream is answering while it is being asked, inside a build.
  bool _asking = false;

  bool get _isSvg => isSvgAttachment(widget.attachment);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _findShape();
  }

  @override
  void didUpdateWidget(InlineNoteImage old) {
    super.didUpdateWidget(old);
    if (old.attachment.id != widget.attachment.id) {
      _shape = null;
      _failed = false;
    }
    if (old.url != widget.url) {
      _failed = false;
    }
    _findShape();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  /// Takes the shape remembered for this picture, or waits for the picture.
  void _findShape() {
    _stream?.removeListener(_listener);
    _stream = null;
    _shape ??= PictureShapes.instance.ofAttachment(widget.attachment.id);
    if (_shape != null || _failed || _isSvg) {
      return;
    }

    _asking = true;
    _stream = _picture.resolve(createLocalImageConfiguration(context))
      ..addListener(_listener);
    _asking = false;
  }

  void _onPicture(ImageInfo info, bool _) {
    final shape = info.image.width / info.image.height;
    info.dispose();
    PictureShapes.instance.learnAttachment(widget.attachment.id, shape);
    _update(() => _shape = shape);
  }

  void _update(VoidCallback change) {
    if (_asking) {
      change();
    } else if (mounted) {
      setState(change);
    }
  }

  ImageProvider get _picture {
    final pixels = MediaQuery.devicePixelRatioOf(context) * _decodeWidth;
    return ResizeImage.resizeIfNeeded(
      pixels.round().clamp(0, _maxDecode),
      null,
      AttachmentImage(attachmentId: widget.attachment.id, url: widget.url),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shape = _shape;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpaceXs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: _maxHeight),
        child: AnimatedSwap(
          state: (widget.attachment.id, shape != null, _failed),
          fade: Motion.base,
          child: switch (shape) {
            final double shape => _framed(_shaped(shape)),
            null when _failed => const _MissingImage(),
            null when _isSvg => _framed(
              _svg(placeholder: _placeholder),
              onShape: (shape) => PictureShapes.instance.learnAttachment(
                widget.attachment.id,
                shape,
              ),
            ),
            null => _placeholder(context),
          },
        ),
      ),
    );
  }

  /// Corners and edge drawn on the picture itself, on the text's left, even
  /// where the height cap leaves it narrower than the text.
  Widget _framed(Widget picture, {ValueChanged<double>? onShape}) => Align(
    alignment: Alignment.topLeft,
    heightFactor: 1,
    child: _FitShape(
      onShape: onShape,
      child: ClipRRect(
        borderRadius: kBorderRadius,
        child: PictureEdge(borderRadius: kBorderRadius, child: picture),
      ),
    ),
  );

  /// A box of the picture's shape, which the picture fades into. It keeps
  /// its room when the picture cannot be loaded.
  Widget _shaped(double shape) => SizedBox(
    width: shape * _shapeHeight,
    height: _shapeHeight,
    child: ColoredBox(
      color: NoteImage.placeholderOf(context),
      child: _isSvg
          ? _svg(placeholder: (_) => const SizedBox.shrink())
          : Image(
              image: _picture,
              fit: BoxFit.contain,
              semanticLabel: widget.attachment.filename,
              frameBuilder: Motion.fadeInFrame,
              errorBuilder: (context, _, _) =>
                  const Center(child: _MissingImage()),
            ),
    ),
  );

  Widget _svg({required WidgetBuilder placeholder}) => SvgPicture.network(
    widget.url,
    fit: BoxFit.contain,
    placeholderBuilder: placeholder,
  );

  Widget _placeholder(BuildContext context) => ClipRRect(
    borderRadius: kBorderRadius,
    child: SizedBox(
      height: _placeholderHeight,
      width: double.infinity,
      child: ColoredBox(color: NoteImage.placeholderOf(context)),
    ),
  );
}

/// Gives its child the largest box of the child's own shape that fits, so a
/// picture fills the text's width or stops at the height cap, with no empty
/// room beside it.
class _FitShape extends SingleChildRenderObjectWidget {
  /// Told the child's width over height, once it has one.
  final ValueChanged<double>? onShape;

  const _FitShape({required this.onShape, required Widget super.child});

  @override
  _RenderFitShape createRenderObject(BuildContext context) =>
      _RenderFitShape(onShape);

  @override
  void updateRenderObject(BuildContext context, _RenderFitShape renderObject) {
    renderObject.onShape = onShape;
  }
}

class _RenderFitShape extends RenderProxyBox {
  ValueChanged<double>? onShape;

  _RenderFitShape(this.onShape);

  Size? _natural() {
    final natural = child!.getDryLayout(const BoxConstraints());
    return natural.isFinite && !natural.isEmpty ? natural : null;
  }

  Size _fit(BoxConstraints constraints, Size? natural) {
    // A placeholder has no shape of its own: it takes the width there is.
    if (natural == null) {
      return child!.getDryLayout(constraints);
    }
    return constraints.constrain(
      applyBoxFit(BoxFit.contain, natural, constraints.biggest).destination,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _fit(constraints, _natural());

  @override
  void performLayout() {
    final natural = _natural();
    if (natural != null) {
      onShape?.call(natural.width / natural.height);
    }
    size = _fit(constraints, natural);
    child!.layout(BoxConstraints.tight(size));
  }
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
