// Phones and desktops keep the `cryptography` package's X25519 (it is native-fast there); see enc_x25519_web.dart.
import 'dart:typed_data';

typedef NativeX25519 = ({Uint8List publicKey, Future<Uint8List> Function(Uint8List serverPublic) derive});

Future<NativeX25519?> nativeX25519() async => null;
