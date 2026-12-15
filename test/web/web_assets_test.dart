import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Web Assets & App Store Compliance Tests', () {
    test(
      'web/manifest.json exists, is valid JSON, and contains TFTI branding',
      () {
        final manifestFile = File('web/manifest.json');
        expect(
          manifestFile.existsSync(),
          isTrue,
          reason: 'web/manifest.json must exist',
        );

        final content = manifestFile.readAsStringSync();
        final Map<String, dynamic> json = jsonDecode(content);

        expect(json['name'], contains('thanks for the invite'));
        expect(json['short_name'], 'tfti');
        expect(json['id'], '/');
        expect(json['start_url'], '/');
        expect(json['theme_color'], '#1D73CB');
        expect(json['background_color'], '#1D73CB');

        final List<dynamic> icons = json['icons'];
        expect(icons, isNotEmpty);
        final iconSrcs = icons.map((e) => e['src']).toList();
        expect(iconSrcs, contains('icons/Icon-192.png'));
        expect(iconSrcs, contains('icons/Icon-512.png'));

        final List<dynamic> shortcuts = json['shortcuts'];
        expect(shortcuts.length, equals(4));
        expect(
          shortcuts.map((s) => s['url']).toList(),
          equals([
            '/?shortcut=plan_hangout',
            '/?shortcut=vibe_check',
            '/?shortcut=scan_qr',
            '/?shortcut=squad',
          ]),
        );
        for (final shortcut in shortcuts) {
          final sIcons = shortcut['icons'] as List<dynamic>;
          expect(sIcons, isNotEmpty);
          final iconPath = 'web/${sIcons.first['src']}';
          final iconFile = File(iconPath);
          expect(
            iconFile.existsSync(),
            isTrue,
            reason: '$iconPath must exist for manifest shortcut',
          );
          expect(iconFile.lengthSync(), greaterThan(200));
        }
      },
    );

    test(
      'web/index.html contains social preview metadata and favicon links',
      () {
        final indexFile = File('web/index.html');
        expect(
          indexFile.existsSync(),
          isTrue,
          reason: 'web/index.html must exist',
        );

        final html = indexFile.readAsStringSync();

        expect(html, contains('<title>thanks for the invite</title>'));
        expect(html, contains('og:title'));
        expect(html, contains('og:image'));
        expect(html, contains('og:url'));
        expect(html, contains('twitter:card'));
        expect(html, contains('favicon.png'));
        expect(html, contains('favicon.ico'));
        expect(html, contains('.grecaptcha-badge'));
        expect(html, contains('opacity: 0.01;'));
        expect(html, contains('pwa-install-script'));
        expect(html, contains('beforeinstallprompt'));
        expect(html, contains('navigator.install'));
        expect(html, contains('__tftiPwaInstall'));
      },
    );

    test('web/privacy.html exists and meets store policy requirements', () {
      final file = File('web/privacy.html');
      expect(
        file.existsSync(),
        isTrue,
        reason: 'Privacy Policy page must exist',
      );

      final html = file.readAsStringSync();
      expect(html.length, greaterThan(1000));
      expect(html, contains('Privacy Policy'));
      expect(html, contains('Information We Collect'));
      expect(html, contains('Account Deletion'));
      expect(html, contains('/terms'));
      expect(html, contains('/support'));
    });

    test('web/terms.html exists and defines terms of service', () {
      final file = File('web/terms.html');
      expect(
        file.existsSync(),
        isTrue,
        reason: 'Terms of Service page must exist',
      );

      final html = file.readAsStringSync();
      expect(html.length, greaterThan(1000));
      expect(html, contains('Terms of Service'));
      expect(html, contains('User Conduct'));
      expect(html, contains('/privacy'));
    });

    test('web/support.html exists and provides help resources', () {
      final file = File('web/support.html');
      expect(file.existsSync(), isTrue, reason: 'Support page must exist');

      final html = file.readAsStringSync();
      expect(html.length, greaterThan(500));
      expect(html, contains('Support & Help'));
      expect(html, contains('Frequently Asked Questions'));
      expect(html, contains('tfti.bearmoose@gmail.com'));
    });

    test(
      'web/delete-account.html exists and meets Apple App Store Guideline 5.1.1(v)',
      () {
        final file = File('web/delete-account.html');
        expect(
          file.existsSync(),
          isTrue,
          reason: 'Account deletion page must exist',
        );

        final html = file.readAsStringSync();
        expect(html.length, greaterThan(1000));
        expect(html, contains('Delete Account'));
        expect(html, contains('Method 1: Delete Directly in the App'));
        expect(html, contains('tfti.bearmoose@gmail.com'));
      },
    );

    test('Favicon and icon image files exist and are non-empty', () {
      final faviconPng = File('web/favicon.png');
      expect(faviconPng.existsSync(), isTrue);
      expect(faviconPng.lengthSync(), greaterThan(100));

      final faviconIco = File('web/favicon.ico');
      expect(faviconIco.existsSync(), isTrue);
      expect(faviconIco.lengthSync(), greaterThan(100));

      final icon192 = File('web/icons/Icon-192.png');
      expect(icon192.existsSync(), isTrue);
      expect(icon192.lengthSync(), greaterThan(500));

      final icon512 = File('web/icons/Icon-512.png');
      expect(icon512.existsSync(), isTrue);
      expect(icon512.lengthSync(), greaterThan(1000));
    });

    test(
      'cors.json exists, is valid JSON, and configures Firebase Storage CORS headers',
      () {
        final corsFile = File('cors.json');
        expect(
          corsFile.existsSync(),
          isTrue,
          reason: 'cors.json must exist for Firebase Storage web access',
        );

        final content = corsFile.readAsStringSync();
        final List<dynamic> json = jsonDecode(content);
        expect(json, isNotEmpty);

        final entry = json.first as Map<String, dynamic>;
        final origins = List<String>.from(entry['origin'] as List);
        expect(origins, isNot(contains('*')));
        expect(origins, contains('https://tfti-app.web.app'));
        expect(origins, contains('https://tfti-app.firebaseapp.com'));
        expect(origins, isNot(contains('https://tfti.app')));
        expect(entry['method'], containsAll(['GET', 'HEAD']));
        final responseHeaders = List<String>.from(
          entry['responseHeader'] as List,
        );
        expect(responseHeaders, isNot(contains('*')));
        expect(responseHeaders, contains('Content-Type'));
        expect(entry['maxAgeSeconds'], equals(3600));
      },
    );

    test(
      'firebase.json exists, is valid JSON, and configures Hosting, Firestore, and Platforms',
      () {
        final file = File('firebase.json');
        expect(file.existsSync(), isTrue, reason: 'firebase.json must exist');

        final content = file.readAsStringSync();
        final Map<String, dynamic> json = jsonDecode(content);

        expect(json['firestore'], isNotNull);
        expect(json['firestore']['rules'], equals('firestore.rules'));
        expect(json['firestore']['indexes'], equals('firestore.indexes.json'));
        expect(File('firestore.indexes.json').existsSync(), isTrue);

        expect(json['storage'], isNotNull);
        expect(json['storage']['rules'], equals('storage.rules'));
        expect(File('storage.rules').existsSync(), isTrue);

        expect(json['hosting'], isNotNull);
        final hosting = json['hosting'] as Map<String, dynamic>;
        expect(hosting['public'], equals('build/web'));
        expect(hosting['cleanUrls'], isTrue);
        expect(hosting['rewrites'], isNotEmpty);
        expect(hosting['headers'], isNotEmpty);

        // Verify security headers on global Hosting rule
        final headers = hosting['headers'] as List<dynamic>;
        final globalRule = headers.firstWhere(
          (h) => h['source'] == '**',
          orElse: () => null,
        );
        expect(globalRule, isNotNull);
        final globalHeaderKeys = (globalRule['headers'] as List<dynamic>)
            .map((h) => h['key'])
            .toList();
        expect(
          globalHeaderKeys,
          containsAll([
            'X-Content-Type-Options',
            'X-Frame-Options',
            'Referrer-Policy',
          ]),
        );

        expect(json['flutter'], isNotNull);
        expect(json['flutter']['platforms'], contains('android'));
        expect(json['flutter']['platforms'], contains('ios'));
        expect(json['flutter']['platforms'], contains('dart'));

        // Verify firebase-messaging-sw.js cache headers
        final swHeader = headers.firstWhere(
          (h) => h['source'] == '/firebase-messaging-sw.js',
          orElse: () => null,
        );
        expect(
          swHeader,
          isNotNull,
          reason: 'firebase-messaging-sw.js must have explicit cache headers',
        );
      },
    );

    test('web/firebase-messaging-sw.js exists and configures background push', () {
      final swFile = File('web/firebase-messaging-sw.js');
      expect(
        swFile.existsSync(),
        isTrue,
        reason: 'firebase-messaging-sw.js must exist for web push',
      );

      final content = swFile.readAsStringSync();
      expect(content, contains('firebase-app-compat.js'));
      expect(content, contains('firebase-messaging-compat.js'));
      expect(content, contains('firebase.initializeApp'));
      expect(content, contains('messaging.onBackgroundMessage'));
      expect(content, contains('notificationclick'));
      expect(content, contains('clients.matchAll'));
    });

    test('secrets.json.example includes FCM_WEB_VAPID_KEY and excludes PLACES_API_KEY', () {
      final exampleFile = File('secrets.json.example');
      expect(exampleFile.existsSync(), isTrue);

      final content = exampleFile.readAsStringSync();
      final Map<String, dynamic> json = jsonDecode(content);
      expect(json, contains('FCM_WEB_VAPID_KEY'));
      expect(json, isNot(contains('PLACES_API_KEY')));
    });

    test('Native Android and iOS shortcut icon assets exist', () {
      const names = [
        'shortcut_hangout',
        'shortcut_vibe',
        'shortcut_qr',
        'shortcut_squad',
      ];
      final androidKeepFile = File('android/app/src/main/res/raw/keep.xml');
      expect(
        androidKeepFile.existsSync(),
        isTrue,
        reason: 'Android keep.xml must preserve dynamic shortcut drawables in release builds',
      );
      final keepContent = androidKeepFile.readAsStringSync();
      for (final name in names) {
        expect(keepContent, contains('@drawable/$name'));
        final androidDrawable = File(
          'android/app/src/main/res/drawable/$name.xml',
        );
        expect(
          androidDrawable.existsSync(),
          isTrue,
          reason: 'Android drawable $name.xml must exist',
        );

        final iosContents = File(
          'ios/Runner/Assets.xcassets/$name.imageset/Contents.json',
        );
        expect(
          iosContents.existsSync(),
          isTrue,
          reason: 'iOS imageset $name must exist',
        );
      }
    });
  });
}
