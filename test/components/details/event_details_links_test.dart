import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tftiapp/components/details/details_bottom_sheets.dart';
import 'package:tftiapp/components/details/event_details_card.dart';
import 'package:tftiapp/components/shared/linkified_text.dart';

/// Computes the global tap coordinate of the midpoint of [substring] within the
/// first [RichText] rendered inside [LinkifiedText].
Offset _centerOfSubstringInLinkifiedText(
  WidgetTester tester,
  String substring,
) {
  final richTextFinder = find.descendant(
    of: find.byType(LinkifiedText),
    matching: find.byType(RichText),
  );
  final richTextElement = tester.element(richTextFinder.first);
  final renderParagraph = richTextElement.renderObject as RenderBox;
  final richTextWidget = tester.widget<RichText>(richTextFinder.first);

  final fullText = richTextWidget.text.toPlainText();
  final start = fullText.indexOf(substring);
  expect(start, isNot(-1), reason: 'Substring "$substring" not found in "$fullText"');

  final textPainter = TextPainter(
    text: richTextWidget.text,
    textDirection: TextDirection.ltr,
    maxLines: richTextWidget.maxLines,
  )..layout(maxWidth: renderParagraph.size.width);

  final boxes = textPainter.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: start + substring.length),
  );
  expect(boxes, isNotEmpty);

  final localCenter = boxes.first.toRect().center;
  return renderParagraph.localToGlobal(localCenter);
}

void main() {
  group('EventDetailsCard link behavior', () {
    testWidgets('tapping a hyperlink opens URL directly without opening FullDetailsSheet',
        (tester) async {
      final tappedUris = <Uri>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EventDetailsCard(
              eventData: const {
                'details': 'Tickets available at https://example.com/tickets today.',
              },
              onLinkTap: (uri) async => tappedUris.add(uri),
            ),
          ),
        ),
      );

      final linkOffset = _centerOfSubstringInLinkifiedText(
        tester,
        'https://example.com/tickets',
      );
      await tester.tapAt(linkOffset);
      await tester.pumpAndSettle();

      expect(tappedUris, [Uri.parse('https://example.com/tickets')]);
      expect(find.byType(FullDetailsSheet), findsNothing);
    });

    testWidgets('tapping non-link text opens FullDetailsSheet without launching a URL',
        (tester) async {
      final tappedUris = <Uri>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EventDetailsCard(
              eventData: const {
                'details': 'Bring snacks! Info at https://example.com/info',
              },
              onLinkTap: (uri) async => tappedUris.add(uri),
            ),
          ),
        ),
      );

      final plainTextOffset = _centerOfSubstringInLinkifiedText(
        tester,
        'Bring snacks!',
      );
      await tester.tapAt(plainTextOffset);
      await tester.pumpAndSettle();

      expect(tappedUris, isEmpty);
      expect(find.byType(FullDetailsSheet), findsOneWidget);
    });

    testWidgets('tapping a bare domain normalizes to https and styles link underlined',
        (tester) async {
      final tappedUris = <Uri>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EventDetailsCard(
              eventData: const {
                'details': 'RSVP at partiful.com/e/123 soon!',
              },
              onLinkTap: (uri) async => tappedUris.add(uri),
            ),
          ),
        ),
      );

      final richText = tester.widget<RichText>(
        find.descendant(
          of: find.byType(LinkifiedText),
          matching: find.byType(RichText),
        ),
      );
      TextSpan? linkSpan;
      richText.text.visitChildren((span) {
        if (span is TextSpan && span.text == 'partiful.com/e/123') {
          linkSpan = span;
          return false;
        }
        return true;
      });
      expect(linkSpan, isNotNull);
      expect(linkSpan!.style?.decoration, TextDecoration.underline);
      expect(linkSpan!.recognizer, isA<TapGestureRecognizer>());

      final linkOffset = _centerOfSubstringInLinkifiedText(
        tester,
        'partiful.com/e/123',
      );
      await tester.tapAt(linkOffset);
      await tester.pumpAndSettle();

      expect(tappedUris, [Uri.parse('https://partiful.com/e/123')]);
    });
  });

  group('FullDetailsSheet link behavior', () {
    testWidgets('preserves SelectionArea and triggers onLinkTap when link is tapped',
        (tester) async {
      final tappedUris = <Uri>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FullDetailsSheet(
              details: 'Parking map: https://maps.example.com/lot-a\nDoor code: 1234',
              onLinkTap: (uri) async => tappedUris.add(uri),
            ),
          ),
        ),
      );

      expect(find.byType(SelectionArea), findsOneWidget);

      final linkOffset = _centerOfSubstringInLinkifiedText(
        tester,
        'https://maps.example.com/lot-a',
      );
      await tester.tapAt(linkOffset);
      await tester.pumpAndSettle();

      expect(tappedUris, [Uri.parse('https://maps.example.com/lot-a')]);
    });

    testWidgets('opening FullDetailsSheet from EventDetailsCard forwards onLinkTap',
        (tester) async {
      final tappedUris = <Uri>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EventDetailsCard(
              eventData: const {
                'details': 'Tap here for full details\nLink: www.tfti.app',
              },
              onLinkTap: (uri) async => tappedUris.add(uri),
            ),
          ),
        ),
      );

      // Open sheet via "Read more"
      await tester.tap(find.text('Read more'));
      await tester.pumpAndSettle();
      expect(find.byType(FullDetailsSheet), findsOneWidget);

      // Tap the link inside FullDetailsSheet
      final sheetRichTextFinder = find.descendant(
        of: find.byType(FullDetailsSheet),
        matching: find.byType(RichText),
      );
      // Find the RichText belonging to LinkifiedText inside FullDetailsSheet
      final sheetLinkifiedRichText = find.descendant(
        of: find.descendant(
          of: find.byType(FullDetailsSheet),
          matching: find.byType(LinkifiedText),
        ),
        matching: find.byType(RichText),
      );
      expect(sheetRichTextFinder, findsWidgets);
      final element = tester.element(sheetLinkifiedRichText.first);
      final renderBox = element.renderObject as RenderBox;
      final richText = tester.widget<RichText>(sheetLinkifiedRichText.first);
      final fullText = richText.text.toPlainText();
      const target = 'www.tfti.app';
      final start = fullText.indexOf(target);
      final painter = TextPainter(
        text: richText.text,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: renderBox.size.width);
      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + target.length),
      );
      await tester.tapAt(renderBox.localToGlobal(boxes.first.toRect().center));
      await tester.pumpAndSettle();

      expect(tappedUris, [Uri.parse('https://www.tfti.app')]);
    });
  });

  group('LinkifiedText lifecycle', () {
    testWidgets('updates link recognizers cleanly when text prop changes',
        (tester) async {
      final tappedUris = <Uri>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LinkifiedText(
              text: 'Visit https://first.example.com',
              onLinkTap: (uri) async => tappedUris.add(uri),
            ),
          ),
        ),
      );

      await tester.tapAt(
        _centerOfSubstringInLinkifiedText(tester, 'https://first.example.com'),
      );
      await tester.pumpAndSettle();
      expect(tappedUris, [Uri.parse('https://first.example.com')]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LinkifiedText(
              text: 'Visit https://second.example.com',
              onLinkTap: (uri) async => tappedUris.add(uri),
            ),
          ),
        ),
      );

      await tester.tapAt(
        _centerOfSubstringInLinkifiedText(tester, 'https://second.example.com'),
      );
      await tester.pumpAndSettle();
      expect(tappedUris, [
        Uri.parse('https://first.example.com'),
        Uri.parse('https://second.example.com'),
      ]);
    });
  });
}
