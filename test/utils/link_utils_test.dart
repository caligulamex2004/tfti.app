import 'package:flutter_test/flutter_test.dart';
import 'package:tftiapp/services/app_toast.dart';
import 'package:tftiapp/utils/link_utils.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  group('LinkUtils.parseTextSegments', () {
    test('returns empty list for empty string', () {
      expect(LinkUtils.parseTextSegments(''), isEmpty);
    });

    test('returns single plain segment when no links are present', () {
      final segments = LinkUtils.parseTextSegments('Meet at the park at 7pm!');
      expect(segments, hasLength(1));
      expect(segments.first.isLink, isFalse);
      expect(segments.first.text, 'Meet at the park at 7pm!');
    });

    test('parses explicit http, https, uppercase scheme, and www links', () {
      final segments = LinkUtils.parseTextSegments(
        'A https://example.com/a B HTTP://foo.org C HTTPS://bar.tickets/buy D www.tfti.app/home',
      );
      final links = segments.where((s) => s.isLink).toList();
      expect(links.map((s) => s.text), [
        'https://example.com/a',
        'HTTP://foo.org',
        'HTTPS://bar.tickets/buy',
        'www.tfti.app/home',
      ]);
      expect(links.map((s) => s.uri.toString()), [
        'https://example.com/a',
        'http://foo.org',
        'https://bar.tickets/buy',
        'https://www.tfti.app/home',
      ]);
    });

    test('parses common bare domains and normalizes to https', () {
      final segments = LinkUtils.parseTextSegments(
        'RSVP on partiful.com/e/123 or tfti.app?ref=abc and lu.ma/party or bit.ly/xyz',
      );
      final links = segments.where((s) => s.isLink).toList();
      expect(links.map((s) => s.text), [
        'partiful.com/e/123',
        'tfti.app?ref=abc',
        'lu.ma/party',
        'bit.ly/xyz',
      ]);
      expect(links.map((s) => s.uri.toString()), [
        'https://partiful.com/e/123',
        'https://tfti.app?ref=abc',
        'https://lu.ma/party',
        'https://bit.ly/xyz',
      ]);
    });

    test('strips trailing punctuation while preserving balanced parentheses', () {
      final s1 = LinkUtils.parseTextSegments('Check https://example.com.');
      expect(s1.map((s) => (s.text, s.isLink)), [
        ('Check ', false),
        ('https://example.com', true),
        ('.', false),
      ]);

      final s2 = LinkUtils.parseTextSegments('(https://example.com/path).');
      expect(s2.map((s) => (s.text, s.isLink)), [
        ('(', false),
        ('https://example.com/path', true),
        (').', false),
      ]);

      final s3 = LinkUtils.parseTextSegments(
        'See https://en.wikipedia.org/wiki/Flutter_(software)!',
      );
      expect(s3.map((s) => (s.text, s.isLink)), [
        ('See ', false),
        ('https://en.wikipedia.org/wiki/Flutter_(software)', true),
        ('!', false),
      ]);

      final s4 = LinkUtils.parseTextSegments(
        '(see https://en.wikipedia.org/wiki/Flutter_(software)).',
      );
      expect(s4.map((s) => (s.text, s.isLink)), [
        ('(see ', false),
        ('https://en.wikipedia.org/wiki/Flutter_(software)', true),
        (').', false),
      ]);
    });

    test('does not falsely match emails, decimals, abbreviations, or typos', () {
      const text =
          'Email alice@example.com or joe.co@gmail.com or my.app.test@gmail.com or john.co.uk@gmail.com at 2.5pm (v1.2, e.g. Dr.Smith). Join the party.Live music at 8. On my way.to the spot, text.me when you go.in!';
      final segments = LinkUtils.parseTextSegments(text);
      expect(segments.where((s) => s.isLink), isEmpty);
      expect(segments.map((s) => s.text).join(), text);
    });

    test('normalizeUri rejects non-HTTP schemes, userinfo spoofing, and invalid ports', () {
      expect(LinkUtils.normalizeUri('tel:12345'), isNull);
      expect(LinkUtils.normalizeUri('mailto:alice@example.com'), isNull);
      expect(LinkUtils.normalizeUri('javascript:alert(1)'), isNull);
      expect(LinkUtils.normalizeUri('file:///etc/passwd'), isNull);
      expect(LinkUtils.normalizeUri('https://tfti-app.web.app@evil.com'), isNull);
      expect(LinkUtils.normalizeUri('https://example.com:99999'), isNull);
      expect(LinkUtils.normalizeUri('localhost'), isNull);
      expect(
        LinkUtils.normalizeUri('https://tfti-app.web.app:443/events'),
        Uri.parse('https://tfti-app.web.app:443/events'),
      );
    });
  });

  group('LinkUtils.launchExternalUrl', () {
    test('uses LaunchMode.externalApplication first and stops on success', () async {
      final modes = <LaunchMode>[];
      final uri = Uri.parse('https://tfti.app');

      final result = await LinkUtils.launchExternalUrl(
        uri,
        launcher: (u, {mode = LaunchMode.platformDefault}) async {
          modes.add(mode);
          return true;
        },
      );

      expect(result, isTrue);
      expect(modes, [LaunchMode.externalApplication]);
    });

    test('falls back to LaunchMode.platformDefault when externalApplication fails', () async {
      final modes = <LaunchMode>[];
      final uri = Uri.parse('https://tfti.app');

      final result = await LinkUtils.launchExternalUrl(
        uri,
        launcher: (u, {mode = LaunchMode.platformDefault}) async {
          modes.add(mode);
          return mode == LaunchMode.platformDefault;
        },
      );

      expect(result, isTrue);
      expect(modes, [
        LaunchMode.externalApplication,
        LaunchMode.platformDefault,
      ]);
    });

    test('emits AppToast.error and returns false when all launch modes fail', () async {
      final toasts = <AppToastMessage>[];
      final sub = AppToast.onToast.listen(toasts.add);
      addTearDown(sub.cancel);

      final result = await LinkUtils.launchExternalUrl(
        Uri.parse('https://tfti.app'),
        launcher: (u, {mode = LaunchMode.platformDefault}) async => false,
      );

      await Future<void>.delayed(Duration.zero);
      expect(result, isFalse);
      expect(toasts, hasLength(1));
      expect(toasts.first.type, AppToastType.error);
      expect(toasts.first.message, 'Could not open link.');
    });

    test('emits AppToast.error and returns false when launcher throws', () async {
      final toasts = <AppToastMessage>[];
      final sub = AppToast.onToast.listen(toasts.add);
      addTearDown(sub.cancel);

      final result = await LinkUtils.launchExternalUrl(
        Uri.parse('https://tfti.app'),
        launcher: (u, {mode = LaunchMode.platformDefault}) async {
          throw Exception('Platform failure');
        },
      );

      await Future<void>.delayed(Duration.zero);
      expect(result, isFalse);
      expect(toasts, hasLength(1));
      expect(toasts.first.type, AppToastType.error);
    });

    test('rejects non-http(s) URIs before invoking platform launcher', () async {
      final toasts = <AppToastMessage>[];
      final sub = AppToast.onToast.listen(toasts.add);
      addTearDown(sub.cancel);

      bool called = false;
      for (final badUri in [
        Uri.parse('javascript:alert(1)'),
        Uri.parse('tel:+15551234567'),
        Uri.parse('file:///tmp/secret'),
        Uri.parse('https://trusted.com@evil.com/path'),
      ]) {
        final ok = await LinkUtils.launchExternalUrl(
          badUri,
          launcher: (u, {mode = LaunchMode.platformDefault}) async {
            called = true;
            return true;
          },
        );
        expect(ok, isFalse);
      }
      expect(called, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(toasts.length, 4);
    });
  });
}
