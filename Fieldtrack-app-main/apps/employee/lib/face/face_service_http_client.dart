import 'package:http/http.dart' as http;

import 'face_service_http_client_stub.dart'
    if (dart.library.io) 'face_service_http_client_io.dart' as platform;

http.Client createFaceServiceHttpClient() =>
    platform.createFaceServiceHttpClient();
