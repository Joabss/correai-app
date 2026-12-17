import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'session_store.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl, SessionStore? sessionStore})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? apiBaseUrl,
      _sessionStore = sessionStore ?? const SecureSessionStore();

  static const _legacyTokenKey = 'access_token';
  final http.Client _client;
  final String _baseUrl;
  final SessionStore _sessionStore;
  String? _token;
  String? _refreshToken;
  Future<void>? _refreshing;
  bool _loggingOut = false;
  int _sessionVersion = 0;

  bool get hasSession => _token != null;

  Future<void> init() async {
    final stored = await _sessionStore.read();
    final prefs = await SharedPreferences.getInstance();
    if (stored != null) {
      final session = jsonDecode(stored) as Map<String, dynamic>;
      _token = session['accessToken'] as String;
      _refreshToken = session['refreshToken'] as String?;
      if (prefs.containsKey(_legacyTokenKey) &&
          !await prefs.remove(_legacyTokenKey)) {
        throw ApiException('Não foi possível concluir a migração da sessão.');
      }
      return;
    }
    final legacy = prefs.getString(_legacyTokenKey);
    if (legacy != null) {
      await _saveSession(legacy, null);
      if (!await prefs.remove(_legacyTokenKey)) {
        throw ApiException('Não foi possível migrar a sessão anterior.');
      }
    }
  }

  Future<void> login(String email, String password) async {
    if (kReleaseMode && Uri.parse(_baseUrl).scheme != 'https') {
      throw ApiException('O login exige uma conexão HTTPS em produção.');
    }
    final response = await _jsonRequest(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
      auth: false,
    );
    await _saveTokenResponse(response);
  }

  Future<void> loginAnonymous() async {
    final response = await _jsonRequest('POST', '/auth/anonymous', auth: false);
    await _saveTokenResponse(response);
  }

  Future<void> register(String name, String email, String password) async {
    final dynamic response;
    try {
      response = await _jsonRequest(
        'POST',
        '/users',
        body: {'name': name, 'email': email, 'password': password},
        auth: false,
      );
    } on ApiException catch (error) {
      if (error.statusCode != null) rethrow;
      throw ApiException(
        '${error.message} Se o cadastro já tiver sido criado, tente entrar.',
      );
    } on FormatException {
      throw ApiException(
        'Resposta de cadastro inválida. Se a conta já tiver sido criada, '
        'tente entrar.',
      );
    }
    try {
      await _saveTokenResponse(response);
    } on Exception {
      throw ApiException(
        'Cadastro realizado, mas não foi possível iniciar a sessão. '
        'Volte e entre com seu e-mail e senha.',
      );
    }
  }

  Future<void> logout() async {
    if (_loggingOut) return;
    _loggingOut = true;
    try {
      final refreshing = _refreshing;
      if (refreshing != null) await refreshing;
      await _sessionStore.delete();
      _token = null;
      _refreshToken = null;
      _sessionVersion++;
    } finally {
      _loggingOut = false;
    }
  }

  Future<void> _saveTokenResponse(dynamic response) async {
    if (response is! Map<String, dynamic> ||
        response['accessToken'] is! String ||
        (response['accessToken'] as String).isEmpty ||
        response['refreshToken'] is! String ||
        (response['refreshToken'] as String).isEmpty) {
      throw ApiException('Resposta de autenticação inválida.');
    }
    await _saveSession(
      response['accessToken'] as String,
      response['refreshToken'] as String,
    );
  }

  Future<void> _saveSession(String token, String? refreshToken) async {
    await _sessionStore.write(
      jsonEncode({'accessToken': token, 'refreshToken': refreshToken}),
    );
    _token = token;
    _refreshToken = refreshToken;
  }

  Future<void> _refresh() {
    if (_loggingOut) {
      throw ApiException('Saída da sessão em andamento.', statusCode: 401);
    }
    final active = _refreshing;
    if (active != null) return active;
    final refreshToken = _refreshToken;
    if (refreshToken == null) {
      throw ApiException('Sessão inválida ou expirada.', statusCode: 401);
    }
    final future = _refreshSession(refreshToken);
    _refreshing = future;
    return future.whenComplete(() => _refreshing = null);
  }

  Future<void> _refreshSession(String refreshToken) async {
    final result = await _jsonRequest(
      'POST',
      '/auth/refresh',
      body: {'refreshToken': refreshToken},
      auth: false,
    );
    await _saveTokenResponse(result);
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _jsonRequest('GET', path, query: query);

  /// [timeout] overrides the default response timeout for slow endpoints.
  Future<dynamic> post(String path, Object body, {Duration? timeout}) =>
      _jsonRequest('POST', path, body: body, timeout: timeout);

  Future<dynamic> put(String path, Object body) =>
      _jsonRequest('PUT', path, body: body);

  Future<void> delete(String path) async {
    await _jsonRequest('DELETE', path);
  }

  Future<Uint8List?> getBytes(String path) async {
    final response = await _request(() => http.Request('GET', _uri(path)));
    if (response.statusCode == 404) return null;
    _checkResponse(response);
    return response.bodyBytes;
  }

  Future<void> putFile(
    String path,
    Uint8List bytes, {
    required String filename,
    required String contentType,
  }) async {
    final response = await _request(() {
      final request = http.MultipartRequest('PUT', _uri(path));
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: MediaType.parse(contentType),
        ),
      );
      return request;
    });
    _checkResponse(response);
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: query);
    if (kReleaseMode && uri.scheme != 'https') {
      throw ApiException('A conexão com a API exige HTTPS em produção.');
    }
    return uri;
  }

  Future<dynamic> _jsonRequest(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool auth = true,
    Duration? timeout,
  }) async {
    final response = await _request(
      () {
        final request = http.Request(method, _uri(path, query));
        request.headers['Accept'] = 'application/json';
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        return request;
      },
      auth: auth,
      timeout: timeout,
    );
    _checkResponse(response);
    if (response.bodyBytes.isEmpty) return null;
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  Future<http.Response> _request(
    http.BaseRequest Function() build, {
    bool auth = true,
    Duration? timeout,
  }) async {
    final usedToken = _token;
    final sessionVersion = _sessionVersion;
    var response = await _sendRequest(build, auth ? usedToken : null, timeout);
    if (auth &&
        response.statusCode == 401 &&
        _refreshToken != null &&
        !_loggingOut &&
        _sessionVersion == sessionVersion) {
      if (_token == usedToken) await _refresh();
      if (!_loggingOut && _sessionVersion == sessionVersion) {
        response = await _sendRequest(build, _token, timeout);
      }
    }
    return response;
  }

  Future<http.Response> _sendRequest(
    http.BaseRequest Function() build,
    String? token, [
    Duration? timeout,
  ]) async {
    final request = build();
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    try {
      return await http.Response.fromStream(
        await _client
            .send(request)
            .timeout(timeout ?? const Duration(seconds: 15)),
      ).timeout(timeout ?? const Duration(seconds: 30));
    } on TimeoutException {
      throw ApiException('Tempo de conexão com o servidor esgotado.');
    } on http.ClientException {
      throw ApiException('Não foi possível conectar ao servidor.');
    }
  }

  void _checkResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw ApiException(
      _errorMessage(response),
      statusCode: response.statusCode,
    );
  }

  String _errorMessage(http.Response response) {
    if (response.statusCode == 401) return 'Sessão inválida ou expirada.';
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      final detail = json is Map ? json['detail'] : null;
      if (detail is String && detail.isNotEmpty) return detail;
    } on FormatException {
      // Some server errors do not include a JSON body.
    }
    return 'Erro ${response.statusCode} ao falar com o servidor.';
  }
}
