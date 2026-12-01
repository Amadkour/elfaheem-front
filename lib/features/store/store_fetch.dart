// lib/features/store/store_fetch.dart — a bought file fetched into memory only (D-1926), for the web's reader.
//
// The web keeps nothing (StoreVault is a stub there): the library asks for the short single-use link as everywhere,
// fetches it here (the browser follows the redirect to the signed file), checks the server's SHA-256 and hands the
// bytes to StoreReaderPage. When the reader closes, the bytes go with it.
library;

import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:http/http.dart' as http;

/// The bytes that arrived do not match the server's SHA-256 (`storeErrorText` knows the code).
class StoreFetchCorrupt implements Exception {
  const StoreFetchCorrupt();

  @override
  String toString() => 'store_file_corrupt';
}

/// GETs [url] into memory, reporting 0..1 through [onProgress] when the size is known.
Future<Uint8List> storeFetchBytes(Uri url, {String sha256 = '', void Function(double progress)? onProgress}) async {
  final client = http.Client();
  try {
    final res = await client.send(http.Request('GET', url));
    if (res.statusCode != 200) throw http.ClientException('HTTP ${res.statusCode}', url);
    final total = res.contentLength ?? 0;
    final out = BytesBuilder(copy: false);
    await for (final chunk in res.stream) {
      out.add(chunk);
      if (total > 0) onProgress?.call(out.length / total);
    }
    final bytes = out.takeBytes();
    if (sha256.isNotEmpty && hash.sha256.convert(bytes).toString() != sha256.toLowerCase()) {
      throw const StoreFetchCorrupt();
    }
    return bytes;
  } finally {
    client.close();
  }
}
