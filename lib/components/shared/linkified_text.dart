import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../utils/link_utils.dart';

/// Renders [text] with automatically detected web URLs styled as tappable
/// hyperlinks, properly managing [TapGestureRecognizer] lifecycles.
class LinkifiedText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final TextStyle? linkStyle;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign textAlign;
  final Future<void> Function(Uri uri)? onLinkTap;

  const LinkifiedText({
    super.key,
    required this.text,
    this.style,
    this.linkStyle,
    this.maxLines,
    this.overflow,
    this.textAlign = TextAlign.start,
    this.onLinkTap,
  });

  @override
  State<LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<LinkifiedText> {
  late List<LinkTextSegment> _segments;
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _rebuildSegmentsAndRecognizers();
  }

  @override
  void didUpdateWidget(covariant LinkifiedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _rebuildSegmentsAndRecognizers();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  void _rebuildSegmentsAndRecognizers() {
    _disposeRecognizers();
    _segments = LinkUtils.parseTextSegments(widget.text);
    for (final segment in _segments) {
      final uri = segment.uri;
      if (uri != null) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => _handleLinkTap(uri);
        _recognizers.add(recognizer);
      }
    }
  }

  Future<void> _handleLinkTap(Uri uri) async {
    HapticFeedback.lightImpact();
    if (widget.onLinkTap != null) {
      try {
        await widget.onLinkTap!(uri);
      } catch (e) {
        debugPrint('LinkifiedText onLinkTap error: $e');
      }
      return;
    }
    await LinkUtils.launchExternalUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final effectiveLinkStyle = widget.linkStyle ??
        (widget.style ?? const TextStyle()).copyWith(
          color: primaryColor,
          fontWeight: FontWeight.bold,
          decoration: TextDecoration.underline,
          decorationColor: primaryColor,
        );

    int recognizerIndex = 0;
    final List<TextSpan> spans = _segments.map((segment) {
      if (!segment.isLink) {
        return TextSpan(text: segment.text, style: widget.style);
      }
      final recognizer = _recognizers[recognizerIndex++];
      return TextSpan(
        text: segment.text,
        style: effectiveLinkStyle,
        recognizer: recognizer,
        mouseCursor: SystemMouseCursors.click,
      );
    }).toList();

    return Text.rich(
      TextSpan(style: widget.style, children: spans),
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      textAlign: widget.textAlign,
    );
  }
}
