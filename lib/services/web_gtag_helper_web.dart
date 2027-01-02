import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

@JS('window')
external JSObject get _window;

String? runtimeGtagId() {
  try {
    final val = _window.getProperty<JSAny?>('__RUELLA_GA_ID__'.toJS);
    if (val != null && val.typeofEquals('string')) {
      final id = (val as JSString).toDart.trim();
      if (id.isNotEmpty) return id;
    }
  } catch (_) {}
  return null;
}

bool hasRuntimeGtag() {
  try {
    final fn = _window.getProperty<JSAny?>('gtag'.toJS);
    return fn != null && fn.typeofEquals('function');
  } catch (_) {
    return false;
  }
}

void _callGtag(List<JSAny?> args) {
  try {
    final fn = _window.getProperty<JSFunction?>('gtag'.toJS);
    if (fn == null) return;
    fn.callMethodVarArgs<JSAny?>('apply'.toJS, <JSAny?>[null, args.toJS]);
  } catch (_) {}
}

void sendRuntimeGtagEvent(String name, Map<String, Object> params) {
  if (!hasRuntimeGtag()) return;
  try {
    _callGtag(<JSAny?>['event'.toJS, name.toJS, params.jsify()]);
  } catch (_) {}
}

void setRuntimeGtagUserId(String? uid) {
  if (!hasRuntimeGtag()) return;
  final id = runtimeGtagId();
  if (id == null) return;
  try {
    _callGtag(<JSAny?>[
      'config'.toJS,
      id.toJS,
      <String, Object?>{'user_id': (uid != null && uid.isNotEmpty) ? uid : null}
          .jsify(),
    ]);
  } catch (_) {}
}

void setRuntimeGtagUserProperties(Map<String, String> props) {
  if (!hasRuntimeGtag() || props.isEmpty) return;
  try {
    _callGtag(<JSAny?>['set'.toJS, 'user_properties'.toJS, props.jsify()]);
  } catch (_) {}
}

void setRuntimeGtagDisabled(bool disabled) {
  final id = runtimeGtagId();
  if (id == null) return;
  try {
    _window.setProperty('ga-disable-$id'.toJS, disabled.toJS);
  } catch (_) {}
}

Map<String, String> readLandingUtmCookie() {
  try {
    final raw = web.document.cookie;
    final match = RegExp(r'(?:^|;\s*)ruella_utm=([^;]+)').firstMatch(raw);
    if (match == null) return const {};
    final decoded = json.decode(Uri.decodeComponent(match.group(1)!));
    if (decoded is! Map) return const {};
    final out = <String, String>{};
    decoded.forEach((k, v) {
      if (k is String && v is String && v.trim().isNotEmpty) {
        out[k] = v.trim();
      }
    });
    return out;
  } catch (_) {
    return const {};
  }
}

String readWebReferrer() {
  try {
    final ref = web.document.referrer.trim();
    if (ref.isEmpty) return '';
    final uri = Uri.tryParse(ref);
    final host = uri?.host.toLowerCase() ?? '';
    if (host == 'ruella.app' || host == 'www.ruella.app') return '';
    return host.isNotEmpty ? host : ref;
  } catch (_) {
    return '';
  }
}

String readWebAnonId() {
  try {
    return web.window.localStorage.getItem('ruella.anonId.v1')?.trim() ?? '';
  } catch (_) {
    return '';
  }
}
