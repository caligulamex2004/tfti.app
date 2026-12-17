import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:web/web.dart' as web;

import 'pwa_install_service_stub.dart' show PwaInstallSnapshot;

export 'pwa_install_service_stub.dart' show PwaInstallSnapshot;

JSObject? _getBridge() {
  final JSObject win = web.window;
  if (!win.has('__tftiPwaInstall')) return null;
  final JSAny? bridge = win.getProperty<JSAny?>('__tftiPwaInstall'.toJS);
  if (bridge != null && bridge.isA<JSObject>()) {
    return bridge as JSObject;
  }
  return null;
}

bool _readBoolProp(JSObject obj, String prop) {
  if (!obj.has(prop)) return false;
  return obj.getProperty<JSAny?>(prop.toJS)?.dartify() == true;
}

PwaInstallSnapshot readWebPwaInstallSnapshot() {
  try {
    final bridge = _getBridge();
    if (bridge == null) return const PwaInstallSnapshot();

    final JSAny? stateAny = bridge.callMethod<JSAny?>('getState'.toJS);
    final bool canPrompt =
        bridge.callMethod<JSAny?>('canNativePrompt'.toJS)?.dartify() == true;
    if (stateAny == null || !stateAny.isA<JSObject>()) {
      return PwaInstallSnapshot(canNativePrompt: canPrompt);
    }

    final stateObj = stateAny as JSObject;
    return PwaInstallSnapshot(
      isStandalone: _readBoolProp(stateObj, 'isStandalone'),
      isIos: _readBoolProp(stateObj, 'isIos'),
      isIosSafari: _readBoolProp(stateObj, 'isIosSafari'),
      isInAppBrowser: _readBoolProp(stateObj, 'isInAppBrowser'),
      canNativePrompt: canPrompt,
    );
  } catch (_) {
    return const PwaInstallSnapshot();
  }
}

/// Invokes the browser's Web Install API (`navigator.install()`) or deferred
/// `beforeinstallprompt` synchronously on call so transient user activation is preserved.
Future<String> triggerWebNativeInstallPrompt() {
  final completer = Completer<String>();
  try {
    final bridge = _getBridge();
    if (bridge == null) {
      return Future.value('unavailable');
    }
    final JSFunction onDone = ((JSAny? outcome) {
      if (!completer.isCompleted) {
        completer.complete(outcome?.dartify()?.toString() ?? 'unavailable');
      }
    }).toJS;
    bridge.callMethod<JSAny?>('promptInstall'.toJS, onDone);
  } catch (_) {
    if (!completer.isCompleted) {
      completer.complete('unavailable');
    }
  }
  return completer.future.timeout(
    const Duration(seconds: 60),
    onTimeout: () => 'unavailable',
  );
}

bool _listenerAttached = false;

void subscribeWebPwaInstallStateChanges(void Function() onChanged) {
  if (_listenerAttached) return;
  _listenerAttached = true;
  web.window.addEventListener(
    'tfti-pwa-install-state',
    ((web.Event _) => onChanged()).toJS,
  );
}
