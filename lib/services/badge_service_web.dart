import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:web/web.dart' as web;

const String _baseTitle = 'thanks for the invite';

/// Updates both the document title (`(count) thanks for the invite`)
/// and the W3C App Badging API for installed PWAs (`navigator.setAppBadge`).
void setWebBadge(int count) {
  try {
    if (count > 0) {
      web.document.title = '($count) $_baseTitle';
    } else {
      web.document.title = _baseTitle;
    }
  } catch (_) {
    // Ignore if document access is restricted
  }

  try {
    final JSObject nav = web.window.navigator;
    if (count > 0 && nav.has('setAppBadge')) {
      nav.callMethod<JSAny?>('setAppBadge'.toJS, count.toJS);
    } else if (count <= 0) {
      if (nav.has('clearAppBadge')) {
        nav.callMethod<JSAny?>('clearAppBadge'.toJS);
      } else if (nav.has('setAppBadge')) {
        nav.callMethod<JSAny?>('setAppBadge'.toJS, 0.toJS);
      }
    }
  } catch (_) {
    // Ignore if badging API is not supported or permitted
  }
}

void clearWebBadge() {
  setWebBadge(0);
}
