import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// Programmatically clears any stale Flutter service worker registrations and browser
/// caches, forces revalidation of the core entrypoints, and reloads the page.
Future<void> reloadWebPage() async {
  try {
    final registrations =
        (await web.window.navigator.serviceWorker.getRegistrations().toDart)
            .toDart;
    for (final reg in registrations) {
      final scriptUrl =
          reg.active?.scriptURL ??
          reg.waiting?.scriptURL ??
          reg.installing?.scriptURL ??
          '';
      // Preserve firebase-messaging-sw.js so Web Push subscriptions remain active.
      if (scriptUrl.contains('firebase-messaging-sw.js')) {
        continue;
      }
      await reg.unregister().toDart;
    }
  } catch (_) {
    // Ignore if serviceWorker API is restricted or unavailable
  }

  try {
    final keys = (await web.window.caches.keys().toDart).toDart;
    for (final key in keys) {
      await web.window.caches.delete(key.toDart).toDart;
    }
  } catch (_) {
    // Ignore if CacheStorage API is restricted or unavailable
  }

  try {
    final reloadInit = web.RequestInit(cache: 'reload');
    await Future.wait([
      web.window.fetch('/flutter_bootstrap.js'.toJS, reloadInit).toDart,
      web.window.fetch('/main.dart.js'.toJS, reloadInit).toDart,
    ]).timeout(const Duration(seconds: 3));
  } catch (_) {
    // Proceed to reload even if pre-fetch times out
  }

  try {
    web.window.location.reload();
  } catch (_) {
    // Fallback if window.location access fails
  }
}
