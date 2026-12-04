import 'package:flutter/widgets.dart';

/// Glyphs Material Icons lacks, from `assets/icons/SkippyIcons.ttf`
/// (`scripts/build-icon-font.py`). They sit on Material's grid, so they
/// line up with `Icons.*` anywhere an [IconData] goes.
abstract final class SkippyIcons {
  static const _family = 'SkippyIcons';

  /// The Markdown mark: an M and a down arrow in a frame.
  static const markdown = IconData(0xE000, fontFamily: _family);
}
