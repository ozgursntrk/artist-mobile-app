// HTTP clients for the two backends.
//
//   Backend server 1 (laptop, same Wi-Fi):  POST /api/chat, POST /api/generate-image
//   Backend server 2 (cloud VM, Django):     POST /get/resolution, POST /convert/grayscale

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// "http://192.168.1.20:5000/" + "/api/chat" -> http://192.168.1.20:5000/api/chat
Uri endpoint(String base, String path) {
  var root = base.trim();
  if (!root.startsWith('http://') && !root.startsWith('https://')) root = 'http://$root';
  while (root.endsWith('/')) {
    root = root.substring(0, root.length - 1);
  }
  return Uri.parse('$root$path');
}

/// "data:image/png;base64,iVBOR..." -> PNG bytes
Uint8List decodeDataUrl(String dataUrl) {
  final comma = dataUrl.indexOf(',');
  return base64Decode(comma >= 0 ? dataUrl.substring(comma + 1) : dataUrl);
}

String _errorOf(http.Response response) {
  try {
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is Map && body['error'] != null) return body['error'].toString();
  } catch (_) {}
  return 'HTTP ${response.statusCode}';
}

class ChatMessage {
  ChatMessage(this.role, this.content);
  final String role; // "user" or "assistant"
  final String content;
  Map<String, String> toJson() => {'role': role, 'content': content};
}

class Resolution {
  Resolution({required this.width, required this.height, this.format = ''});
  factory Resolution.fromJson(Map<String, dynamic> json) => Resolution(
        width: (json['width'] as num).toInt(),
        height: (json['height'] as num).toInt(),
        format: (json['format'] ?? '').toString(),
      );
  final int width;
  final int height;
  final String format;
  @override
  String toString() => '$width × $height${format.isEmpty ? '' : ' ($format)'}';
}

/// Backend server 1: chatbot (SmolLM2) and painter (Stable Diffusion) on the laptop.
class LocalBackend {
  LocalBackend(this.base, {http.Client? client}) : _client = client ?? http.Client();
  final String base;
  final http.Client _client;

  Future<String> chat(List<ChatMessage> history) async {
    final response = await _client
        .post(endpoint(base, '/api/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'messages': history.map((m) => m.toJson()).toList()}))
        .timeout(const Duration(seconds: 90));
    if (response.statusCode != 200) throw ApiException(_errorOf(response));
    return (jsonDecode(utf8.decode(response.bodyBytes))['reply'] ?? '').toString();
  }

  Future<Uint8List> paint(String prompt) async {
    final response = await _client
        .post(endpoint(base, '/api/generate-image'),
            headers: {'Content-Type': 'application/json'}, body: jsonEncode({'prompt': prompt}))
        .timeout(const Duration(seconds: 120));
    if (response.statusCode != 200) throw ApiException(_errorOf(response));
    return decodeDataUrl(jsonDecode(utf8.decode(response.bodyBytes))['image'] as String);
  }
}

/// Backend server 2: the Django image service in the cloud.
class CloudBackend {
  CloudBackend(this.base, {http.Client? client}) : _client = client ?? http.Client();
  final String base;
  final http.Client _client;

  Future<http.Response> _upload(String path, Uint8List png) async {
    final request = http.MultipartRequest('POST', endpoint(base, path))
      ..files.add(http.MultipartFile.fromBytes('image', png, filename: 'painting.png'));
    final streamed = await _client.send(request).timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) throw ApiException(_errorOf(response));
    return response;
  }

  Future<Resolution> resolution(Uint8List png) async {
    final response = await _upload('/get/resolution', png);
    return Resolution.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  Future<Uint8List> grayscale(Uint8List png) async {
    final response = await _upload('/convert/grayscale', png);
    return response.bodyBytes;
  }
}
