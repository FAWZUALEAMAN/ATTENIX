import 'dart:convert';
import 'dart:io';

/// Zero-dependency HTTP client for the ATTENIX Flask REST API.
class AttenixApiClient {
  final String baseUrl;
  String? authToken;

  AttenixApiClient({this.baseUrl = 'https://attenix.onrender.com/api/v1'});

  Future<Map<String, dynamic>?> getJson(String path) async {
    return _request('GET', path, null);
  }

  Future<Map<String, dynamic>?> postJson(String path, Map<String, dynamic> body) async {
    return _request('POST', path, body);
  }

  Future<Map<String, dynamic>?> patchJson(String path, Map<String, dynamic> body) async {
    return _request('PATCH', path, body);
  }

  Future<Map<String, dynamic>?> deleteJson(String path) async {
    return _request('DELETE', path, null);
  }

  Future<Map<String, dynamic>?> _request(
    String method,
    String path,
    Map<String, dynamic>? body, {
    int attempt = 0,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final uri = Uri.parse('$baseUrl$path');
      final req = await client.openUrl(method, uri).timeout(const Duration(seconds: 30));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      if (authToken != null && authToken!.isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $authToken');
      }
      if (body != null) {
        req.write(jsonEncode(body));
      }
      final resp = await req.close().timeout(const Duration(seconds: 30));
      final text = await resp.transform(utf8.decoder).join();
      if ((resp.statusCode == 502 || resp.statusCode == 503 || resp.statusCode == 504) && attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        return await _request(method, path, body, attempt: 1);
      }
      if (text.isEmpty) return {'_statusCode': resp.statusCode};
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) {
          decoded['_statusCode'] = resp.statusCode;
          return decoded;
        }
        return {'_statusCode': resp.statusCode, 'data': decoded};
      } catch (_) {
        return {
          '_statusCode': resp.statusCode,
          'message': resp.statusCode >= 500
              ? 'Server is waking up (${resp.statusCode}). Please wait a moment and try again.'
              : 'Unexpected response (${resp.statusCode}).',
        };
      }
    } catch (_) {
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        return _request(method, path, body, attempt: 1);
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
