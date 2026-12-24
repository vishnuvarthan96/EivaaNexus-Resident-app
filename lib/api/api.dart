import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

/// A refusal or fault, in the plain words the server gives. [fields] names the field a refusal is about.
class ApiError implements Exception {
  ApiError(this.message, {this.status = 0, this.code, this.fields = const {}});
  final String message;
  final int status;
  final String? code;
  final Map<String, String> fields;

  bool get signedOut => status == 401;

  /// The phone could not reach the server at all (no network, or the server did not answer in time).
  bool get noConnection => status == 0;
  @override
  String toString() => message;
}

/// Keeps the renewal token of the sign-in between starts of the app.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String? token);
}

class SecureTokenStore implements TokenStore {
  static const _key = 'eivaa.resident.refresh';
  final _storage = const FlutterSecureStorage();
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String? token) => token == null ? _storage.delete(key: _key) : _storage.write(key: _key, value: token);
}

class MemoryTokenStore implements TokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? token) async => value = token;
}

/// A photo to send: its name and bytes (taken from the camera or the gallery).
class PhotoFile {
  PhotoFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

/// Talks to the residents' functions of EivaaNexus. The short sign-in is renewed by itself when it runs out.
class Api {
  Api({http.Client? client, TokenStore? store, String? base})
      : _client = client ?? http.Client(),
        _store = store ?? SecureTokenStore(),
        _base = (base ?? eivaaUrl).replaceAll(RegExp(r'/+$'), '');

  final http.Client _client;
  final TokenStore _store;
  final String _base;
  String? _access;
  String? _refresh;
  Future<bool>? _renewing;

  /// Called when the server ends the sign-in (signed out elsewhere, number no longer recorded for a home), with the server's words.
  ValueChanged<String?>? onSignedOut;

  static const _timeout = Duration(seconds: 25);

  String url(String path) => '$_base/api$path';
  Map<String, String> get authHeaders => {if (_access != null) 'Authorization': 'Bearer $_access'};
  bool get hasSession => _refresh != null;

  static String get platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) { TargetPlatform.android => 'android', TargetPlatform.iOS => 'ios', _ => 'other' };
  }

  /// Signs in again with the renewal token kept from the last time. False when the resident has to sign in.
  Future<bool> restore() async {
    _refresh = await _store.read();
    if (_refresh == null) return false;
    try {
      return await _renew();
    } on ApiError catch (e) {
      if (e.signedOut) return false;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> signIn(String phone, {String? company}) async {
    final r = await _decode(await _send('POST', '/m/resident/sign-in',
        body: {'phone': phone, if (company != null && company.isNotEmpty) 'company': company, 'platform': platform, 'app_version': appVersion},
        auth: false), quiet: true) as Map<String, dynamic>;
    _access = r['access_token'] as String?;
    _refresh = r['refresh_token'] as String?;
    await _store.write(_refresh);
    return r;
  }

  Future<void> signOut() async {
    final token = _refresh;
    _access = null;
    _refresh = null;
    await _store.write(null);
    if (token != null) {
      try {
        await _send('POST', '/m/resident/sign-out', body: {'refresh_token': token}, auth: false);
      } catch (_) {/* signing out works without a connection too */}
    }
  }

  Future<dynamic> get(String path) => _call('GET', path);

  /// The bytes of a file the resident may open, such as a photo of a request.
  Future<Uint8List> bytes(String path) async {
    var res = await _send('GET', path);
    if (res.statusCode == 401 && _refresh != null && await _renewOnce()) res = await _send('GET', path);
    if (res.statusCode != 200) await _decode(res);
    return res.bodyBytes;
  }
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _call('POST', path, body: body ?? const {});

  /// Sends photos as one form; the server keeps them with the request.
  Future<dynamic> upload(String path, List<PhotoFile> photos) async {
    Future<http.Response> send() async {
      final req = http.MultipartRequest('POST', Uri.parse(url(path)))..headers.addAll(authHeaders);
      for (final p in photos) {
        req.files.add(http.MultipartFile.fromBytes('file', p.bytes, filename: p.name));
      }
      return http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 90)));
    }

    var res = await _guard(send);
    if (res.statusCode == 401 && _refresh != null && await _renewOnce()) res = await _guard(send);
    return _decode(res);
  }

  Future<dynamic> _call(String method, String path, {Map<String, dynamic>? body}) async {
    var res = await _send(method, path, body: body);
    if (res.statusCode == 401 && _refresh != null && await _renewOnce()) res = await _send(method, path, body: body);
    return _decode(res);
  }

  /// Several calls may find the sign-in run out at once: they share one renewal.
  Future<bool> _renewOnce() {
    final running = _renewing ??= _renew().catchError((Object _) => false).whenComplete(() => _renewing = null);
    return running;
  }

  Future<bool> _renew() async {
    final token = _refresh;
    if (token == null) return false;
    final res = await _send('POST', '/m/resident/refresh', body: {'refresh_token': token}, auth: false);
    if (res.statusCode == 401) {
      _access = null;
      _refresh = null;
      await _store.write(null);
      final why = _message(res);
      onSignedOut?.call(why);
      throw ApiError(why ?? 'Please sign in again.', status: 401);
    }
    final r = await _decode(res) as Map<String, dynamic>;
    _access = r['access_token'] as String?;
    _refresh = r['refresh_token'] as String?;
    await _store.write(_refresh);
    return true;
  }

  Future<http.Response> _send(String method, String path, {Map<String, dynamic>? body, bool auth = true}) => _guard(() {
        final req = http.Request(method, Uri.parse(url(path)))
          ..headers['Content-Type'] = 'application/json'
          ..headers['X-Channel'] = 'mobile';
        if (auth) req.headers.addAll(authHeaders);
        if (body != null) req.body = jsonEncode(body);
        return _client.send(req).timeout(_timeout).then(http.Response.fromStream);
      });

  Future<http.Response> _guard(Future<http.Response> Function() run) async {
    try {
      return await run();
    } on TimeoutException {
      throw ApiError('The server is taking too long. Please try again.');
    } on http.ClientException {
      throw ApiError('No connection. Please check the internet and try again.');
    } catch (e) {
      if (e is ApiError) rethrow;
      throw ApiError('No connection. Please check the internet and try again.');
    }
  }

  static String? _message(http.Response res) {
    try {
      return ((jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>)['error'] as Map<String, dynamic>)['message'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _decode(http.Response res, {bool quiet = false}) async {
    dynamic data;
    try {
      data = res.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    final error = data is Map<String, dynamic> && data['error'] is Map<String, dynamic> ? data['error'] as Map<String, dynamic> : null;
    final fields = <String, String>{};
    if (error?['fields'] is Map) {
      (error!['fields'] as Map).forEach((k, v) => fields['$k'] = '$v');
    }
    if (res.statusCode == 401 && !quiet) {
      _access = null;
      _refresh = null;
      await _store.write(null);
      onSignedOut?.call(error?['message'] as String?);
    }
    throw ApiError(
      (error?['message'] as String?) ?? (res.statusCode == 404 ? 'This was not found.' : 'Something went wrong (${res.statusCode}). Please try again.'),
      status: res.statusCode,
      code: error?['code'] as String?,
      fields: fields,
    );
  }
}
