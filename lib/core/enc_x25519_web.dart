// The web side of [nativeX25519]: the X25519 key exchange of the encrypted session done by the browser's own
// WebCrypto (Chrome 133+, Firefox 130+, Safari 17+) instead of the `cryptography` package's pure-Dart code, which
// costs a few hundred milliseconds of main-thread time on the first request after start-up. A browser without
// X25519 in WebCrypto answers null and the caller keeps the Dart path. Same curve, same bytes, so the server sees
// no difference. Everything is read through js_interop_unsafe so it does not depend on package:web's bindings.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

/// One client key pair: [publicKey] is the raw 32 bytes sent in the handshake, [derive] turns the server's raw
/// public key into the 32-byte shared secret.
typedef NativeX25519 = ({Uint8List publicKey, Future<Uint8List> Function(Uint8List serverPublic) derive});

JSObject? _subtle() {
  final crypto = globalContext['crypto'];
  if (crypto == null || !crypto.isA<JSObject>()) return null;
  final subtle = (crypto as JSObject)['subtle'];
  if (subtle == null || !subtle.isA<JSObject>()) return null;
  return subtle as JSObject;
}

Future<JSAny?> _call(JSObject subtle, String method, List<JSAny?> args) =>
    (subtle.callMethodVarArgs<JSPromise<JSAny?>>(method.toJS, args)).toDart;

JSObject _algo() => JSObject()..['name'] = 'X25519'.toJS;

Future<NativeX25519?> nativeX25519() async {
  final subtle = _subtle();
  if (subtle == null) return null;
  try {
    final pair = await _call(subtle, 'generateKey', [_algo(), false.toJS, ['deriveBits'.toJS].toJS]) as JSObject;
    final raw = await _call(subtle, 'exportKey', ['raw'.toJS, pair['publicKey']]) as JSArrayBuffer;
    final publicKey = raw.toDart.asUint8List();
    if (publicKey.length != 32) return null;
    Future<Uint8List> derive(Uint8List serverPublic) async {
      final server = await _call(subtle, 'importKey', ['raw'.toJS, serverPublic.toJS, _algo(), true.toJS, <JSString>[].toJS]);
      final params = _algo()..['public'] = server;
      final bits = await _call(subtle, 'deriveBits', [params, pair['privateKey'], 256.toJS]) as JSArrayBuffer;
      return bits.toDart.asUint8List();
    }
    return (publicKey: publicKey, derive: derive);
  } catch (_) {
    return null; // no X25519 in this browser's WebCrypto
  }
}
