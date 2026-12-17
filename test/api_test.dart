import 'dart:convert';
import 'dart:typed_data';

import 'package:digi_vincent/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('endpoint joins base and path', () {
    expect(endpoint('192.168.1.20:5000/', '/api/chat').toString(),
        'http://192.168.1.20:5000/api/chat');
    expect(endpoint('http://20.1.2.3:8000', '/get/resolution').toString(),
        'http://20.1.2.3:8000/get/resolution');
  });

  test('data url is decoded', () {
    final bytes = decodeDataUrl('data:image/png;base64,${base64Encode([1, 2, 3])}');
    expect(bytes, [1, 2, 3]);
  });

  test('chat sends the history and returns the reply', () async {
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect((body['messages'] as List).length, 1);
      return http.Response(jsonEncode({'reply': 'Bonjour!'}), 200);
    });
    final reply = await LocalBackend('http://x:5000', client: client)
        .chat([ChatMessage('user', 'hello')]);
    expect(reply, 'Bonjour!');
  });

  test('cloud resolution is parsed and errors are readable', () async {
    final ok = MockClient((request) async =>
        http.Response(jsonEncode({'width': 512, 'height': 256, 'format': 'PNG'}), 200));
    final r = await CloudBackend('http://vm:8000', client: ok).resolution(Uint8List(4));
    expect(r.toString(), '512 × 256 (PNG)');

    final bad = MockClient(
        (request) async => http.Response(jsonEncode({'error': 'The file is not a valid image'}), 400));
    expect(() => CloudBackend('http://vm:8000', client: bad).grayscale(Uint8List(4)),
        throwsA(isA<ApiException>()));
  });
}
