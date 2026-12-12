import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

const _rootCaAsset = 'assets/certs/fieldtrack-root-ca.pem';

http.Client createFaceServiceHttpClient() => _TrustedFaceServiceClient();

class _TrustedFaceServiceClient extends http.BaseClient {
  late final Future<http.Client> _clientFuture = _createClient().then((client) {
    if (_closed) {
      client.close();
    } else {
      _client = client;
    }
    return client;
  });
  http.Client? _client;
  bool _closed = false;

  Future<http.Client> _createClient() async {
    final certificate = await rootBundle.load(_rootCaAsset);
    final context = SecurityContext(withTrustedRoots: true)
      ..setTrustedCertificatesBytes(
        certificate.buffer.asUint8List(
          certificate.offsetInBytes,
          certificate.lengthInBytes,
        ),
      );
    return IOClient(HttpClient(context: context));
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final client = await _clientFuture;
    if (_closed) throw StateError('Face service HTTP client is closed.');
    return client.send(request);
  }

  @override
  void close() {
    _closed = true;
    _client?.close();
  }
}
