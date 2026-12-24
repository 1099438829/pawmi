import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Go 后端 API 客户端（契约见 backend-go / docs/03）。
///
/// 基地址通过 --dart-define 注入：
///   Android 模拟器（默认）: --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1
///   iOS 模拟器 / 真机局域网: --dart-define=API_BASE_URL=http://127.0.0.1:8080/api/v1
///                          或 http://<局域网IP>:8080/api/v1
class PawmiApi {
  PawmiApi({String? baseUrl, this.timeout = const Duration(seconds: 20)})
    : baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://10.0.2.2:8080/api/v1',
          );

  final String baseUrl;
  final Duration timeout;
  String? token;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> _req(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final uri = Uri.parse('$baseUrl$path');
    final req = method == 'POST'
        ? http.Request('POST', uri)
        : method == 'PATCH'
        ? http.Request('PATCH', uri)
        : method == 'PUT'
        ? http.Request('PUT', uri)
        : http.Request('GET', uri);
    req.headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    final streamed = await req.send().timeout(timeout);
    final text = await streamed.stream.bytesToString();
    if (streamed.statusCode >= 200 &&
        streamed.statusCode < 300 &&
        text.isNotEmpty) {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
    }
    throw ApiException(streamed.statusCode, text);
  }

  Future<Map<String, dynamic>> login(String phone) async {
    final res = await _req('POST', '/auth/login', {
      'phone': phone,
      'timezone': DateTime.now().timeZoneName.isEmpty
          ? 'Asia/Shanghai'
          : 'Asia/Shanghai',
      'region': 'CN',
    });
    token = res['token'] as String?;
    return res;
  }

  Future<Map<String, dynamic>> adopt({
    required String species,
    required String personaCode,
    required String petName,
    required String ownerNickname,
    String birthday = '',
    List<Map<String, dynamic>> anniversaries = const [],
  }) async {
    return _req('POST', '/pets/adopt', {
      'species': species,
      'persona_code': personaCode,
      'pet_name': petName,
      'owner_nickname': ownerNickname,
      'birthday': birthday,
      'timezone': 'Asia/Shanghai',
      'region': 'CN',
      'anniversaries': anniversaries,
    });
  }

  /// SSE 聊天：逐帧回调 delta 文本，完成时回调 pointsEarned。
  /// 实现要点：http.StreamedResponse 按行拆，data: 前缀后是 JSON（{"delta":...} / {"done":true,...}）。
  Future<void> chatStream(
    String content,
    void Function(String delta) onDelta,
    void Function(int pointsEarned) onDone,
  ) async {
    final uri = Uri.parse('$baseUrl/chat/messages');
    final req = http.Request('POST', uri)
      ..headers.addAll(_headers)
      ..body = jsonEncode({'content': content});
    final streamed = await req.send().timeout(const Duration(seconds: 90));
    if (streamed.statusCode != 200) {
      throw ApiException(streamed.statusCode, 'chat failed');
    }
    var buffer = '';
    await for (final chunk in streamed.stream.transform(utf8.decoder)) {
      buffer += chunk;
      while (buffer.contains('\n\n')) {
        final idx = buffer.indexOf('\n\n');
        final frame = buffer.substring(0, idx).trim();
        buffer = buffer.substring(idx + 2);
        if (!frame.startsWith('data:')) continue;
        final payload = frame.substring(5).trim();
        if (payload.isEmpty) continue;
        final json = jsonDecode(payload) as Map<String, dynamic>;
        if (json['delta'] != null) onDelta(json['delta'] as String);
        if (json['done'] == true)
          onDone((json['points_earned'] as num?)?.toInt() ?? 0);
      }
    }
  }

  Future<Map<String, dynamic>> interact() =>
      _req('POST', '/pets/me/interact', {});

  Future<Map<String, dynamic>> buyItem(int itemId) =>
      _req('POST', '/shop/buy', {'item_id': itemId});

  Future<Map<String, dynamic>> patchOutfit(String slot, int itemId) =>
      _req('PATCH', '/pets/me/outfit', {'slot': slot, 'item_id': itemId});

  Future<Map<String, dynamic>> patchBackground(String background) =>
      _req('PUT', '/pets/me/background', {'background': background});

  Future<Map<String, dynamic>> saveSubscription(Map<String, dynamic> body) =>
      _req('PUT', '/festival/subscription', body);

  Future<Map<String, dynamic>> todayGifts() => _req('GET', '/gifts/today');

  /// 非流式聊天（通话界面用）：返回 {content, points_earned, ...}
  Future<Map<String, dynamic>> chatOnce(String content) =>
      _req('POST', '/chat/messages?stream=false', {'content': content});

  /// AI 生成宠物照片（后端 available=false 时客户端回退海报图）
  Future<Map<String, dynamic>> generatePhoto({
    required String species,
    required String personaCode,
    required String scene,
  }) => _req('POST', '/photos/generate', {
    'species': species,
    'persona_code': personaCode,
    'scene': scene,
  });

  Future<Map<String, dynamic>> membershipPlans() =>
      _req('GET', '/membership/plans');

  Future<Map<String, dynamic>> createMembershipOrder(String planCode) =>
      _req('POST', '/membership/orders', {'plan_code': planCode});
}

class ApiException implements Exception {
  final int status;
  final String body;
  ApiException(this.status, this.body);
  @override
  String toString() => 'ApiException($status): $body';
}
