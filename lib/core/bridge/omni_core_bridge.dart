import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Direct FFI client for the `omni_bridge` Rust library (wraps
/// `omni_core::api::dispatch`, the same method surface as Tauri desktop).
///
/// The library is optional. When `libomni_bridge.so` is not bundled,
/// [available] stays false and callers fall back to local Dart storage.
class OmniCoreBridge {
  OmniCoreBridge._();

  static DynamicLibrary? _lib;
  static bool _tried = false;

  static int Function(Pointer<Utf8>) _open = (_) => -1;
  static Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>) _dispatch = (_, __) => nullptr;
  static int Function() _close = () => 0;
  static void Function(Pointer<Utf8>) _free = (_) {};

  static bool get available {
    _ensureLoaded();
    return _lib != null;
  }

  static void _ensureLoaded() {
    if (_tried) return;
    _tried = true;
    if (!Platform.isAndroid && !Platform.isLinux && !Platform.isWindows && !Platform.isMacOS) {
      return;
    }
    try {
      _lib = DynamicLibrary.open('libomni_bridge.so');
      _open = _lib!.lookupFunction<Int32 Function(Pointer<Utf8>), int Function(Pointer<Utf8>)>('omni_core_open');
      _dispatch = _lib!.lookupFunction<
        Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>),
        Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>)>('omni_core_dispatch');
      _close = _lib!.lookupFunction<Int32 Function(), int Function()>('omni_core_close');
      _free = _lib!.lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>('omni_core_free');
    } catch (_) {
      _lib = null;
    }
  }

  /// Opens the core database at [path]. Returns true on success.
  static bool open(String path) {
    if (!available) return false;
    final ptr = path.toNativeUtf8();
    try {
      return _open(ptr) == 0;
    } finally {
      malloc.free(ptr);
    }
  }

  /// Calls one core method and returns the decoded JSON payload
  /// (`{"result": ...}` or `{"error": "..."}`). Returns null when the native
  /// library is not available.
  static Map<String, dynamic>? call(String method, [Map<String, dynamic> args = const {}]) {
    if (!available) return null;
    final methodPtr = method.toNativeUtf8();
    final argsPtr = jsonEncode(args).toNativeUtf8();
    try {
      final resultPtr = _dispatch(methodPtr, argsPtr);
      if (resultPtr == nullptr) return null;
      try {
        final text = resultPtr.toDartString();
        final decoded = jsonDecode(text);
        return decoded is Map<String, dynamic> ? decoded : null;
      } finally {
        _free(resultPtr);
      }
    } catch (_) {
      return null;
    } finally {
      malloc.free(methodPtr);
      malloc.free(argsPtr);
    }
  }

  static void close() {
    if (available) _close();
  }
}
