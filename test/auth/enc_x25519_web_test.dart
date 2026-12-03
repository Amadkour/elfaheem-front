// The browser's X25519 (enc_x25519_web.dart) must give the very secret the `cryptography` package gives, or every
// encrypted body after the handshake fails to decrypt. Runs in a browser only:
//   flutter test --platform chrome test/auth/enc_x25519_web_test.dart
@TestOn('browser')
library;

import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_education_app/core/enc_x25519_web.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WebCrypto X25519 agrees with the Dart X25519', () async {
    final native = await nativeX25519();
    expect(native, isNotNull, reason: 'this Chrome has no X25519 in WebCrypto');
    final dart = X25519();
    final other = await dart.newKeyPair();
    final otherPublic = await other.extractPublicKey();

    final fromBrowser = await native!.derive(Uint8List.fromList(otherPublic.bytes));
    final fromDart = await (await dart.sharedSecretKey(
      keyPair: other,
      remotePublicKey: SimplePublicKey(native.publicKey, type: KeyPairType.x25519),
    )).extractBytes();

    expect(fromBrowser, fromDart);
  });
}
