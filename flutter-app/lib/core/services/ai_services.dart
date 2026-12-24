import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../network/api_client.dart';
import '../state/app_state.dart' show pawmiApiProvider;

/// AI 能力服务抽象层（照片 / 语音 / 订阅支付）。
///
/// 设计约定（与后端 internal/imaging、internal/voice、internal/billing 一一对应）：
/// - 每个能力一个 Provider 接口，后端按环境变量切换 Mock / OpenAI-compatible 实现；
/// - 前端同样分 Http 实现（调后端）与 Mock 实现（离线演示），Http 失败自动回退 Mock/海报；
/// - 正式接入真实 AI 时只需在后端配置 Key 并把对应 Provider 换成正式实现，前端不用改动。

// ---------------------------------------------------------------------------
// 宠物照片（AI 生图）
// ---------------------------------------------------------------------------

/// 一张宠物照片：url 为 AI 生成的远程图，asset 为本地海报兜底。
class PetPhoto {
  final String? url;
  final String? asset;
  const PetPhoto({this.url, this.asset});
  bool get isRemote => url != null && url!.isNotEmpty;
}

abstract class PhotoService {
  Future<PetPhoto> generate({
    required String speciesCode,
    required String personaCode,
    required String scene,
  });
}

/// Mock：直接返回物种海报（离线 / 后端未配置生图 Key 时）。
class MockPhotoService implements PhotoService {
  const MockPhotoService();

  @override
  Future<PetPhoto> generate({
    required String speciesCode,
    required String personaCode,
    required String scene,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    return PetPhoto(asset: speciesByCode(speciesCode).asset);
  }
}

/// HTTP：调后端 POST /photos/generate（imaging.Provider）；
/// available=false 或请求失败时回退海报图，保证聊天里一定有图。
class HttpPhotoService implements PhotoService {
  HttpPhotoService(this._api);
  final PawmiApi _api;

  @override
  Future<PetPhoto> generate({
    required String speciesCode,
    required String personaCode,
    required String scene,
  }) async {
    try {
      final res = await _api.generatePhoto(
        species: speciesCode,
        personaCode: personaCode,
        scene: scene,
      );
      final url = res['url'] as String?;
      if (res['available'] == true && url != null && url.isNotEmpty) {
        return PetPhoto(url: url);
      }
    } catch (_) {
      // 后端不可达 → 落到海报兜底
    }
    return PetPhoto(asset: speciesByCode(speciesCode).asset);
  }
}

// ---------------------------------------------------------------------------
// 语音引擎（真人语音通话）
// ---------------------------------------------------------------------------

/// 通话语音引擎接口。
///
/// 正式接入时的实现要点（接口保持不变，只换实现）：
/// - [listenOnce]：用录音插件（如 record）采集一句话音频 →
///   POST /voice/transcribe（后端 voice.Provider 调 Whisper 等 STT）→ 返回文字；
/// - [speak]：POST /voice/tts（后端 voice.Provider 调 TTS）拿到音频后用播放器播出；
///   无音频时 UI 以字幕气泡 + 声波动画呈现「它在说话」。
abstract class VoiceEngine {
  /// 听一句话并返回识别文字（识别失败/无声音返回空串）。
  Future<String> listenOnce();

  /// 朗读一句话（播完返回，供 UI 同步字幕状态）。
  Future<void> speak(String text);

  void dispose();
}

/// Mock 引擎：轮流给出示例用户话术，播报按字数估时（离线演示通话全流程）。
class MockVoiceEngine implements VoiceEngine {
  int _i = 0;

  static const _samples = [
    '今天好累，想被安慰一下',
    '讲讲你今天的开心事吧',
    '我最近睡不好，陪我聊聊',
    '你觉得我今天过得怎么样？',
  ];

  @override
  Future<String> listenOnce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    final s = _samples[_i % _samples.length];
    _i++;
    return s;
  }

  @override
  Future<void> speak(String text) async {
    await Future<void>.delayed(Duration(milliseconds: 600 + text.length * 60));
  }

  @override
  void dispose() {}
}

// ---------------------------------------------------------------------------
// 订阅支付
// ---------------------------------------------------------------------------

class PayResult {
  final bool success;
  final String message;
  const PayResult(this.success, this.message);
}

/// 收银台接口：正式接入微信支付/支付宝/Stripe 时走后端 billing.PaymentProvider
/// 的 CreateOrder 与回调验签，前端只需轮询订单状态。
abstract class PaymentService {
  Future<PayResult> checkout(PlanTier plan, String method);
}

/// Mock 收银台：延迟 1.1s 后成功（演示流程，不产生真实扣款）。
class MockPaymentService implements PaymentService {
  const MockPaymentService();

  @override
  Future<PayResult> checkout(PlanTier plan, String method) async {
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    return PayResult(true, 'mock://checkout/${plan.code}');
  }
}

// ---------------------------------------------------------------------------
// Providers（DI 入口：切换正式实现时改这里）
// ---------------------------------------------------------------------------

final photoServiceProvider = Provider<PhotoService>(
  (ref) => HttpPhotoService(ref.watch(pawmiApiProvider)),
);

final voiceEngineProvider = Provider<VoiceEngine>((ref) {
  final engine = MockVoiceEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

final paymentServiceProvider = Provider<PaymentService>(
  (ref) => const MockPaymentService(),
);
