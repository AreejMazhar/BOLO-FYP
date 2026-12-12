import 'package:dio/dio.dart';

import '../core/constants/env.dart';
import '../core/errors/app_exception.dart';
import '../models/progress_model.dart';
import '../models/session_model.dart';

class PracticeResult {
  PracticeResult({required this.duplicate, required this.starsAwarded, required this.totalStars, required this.adaptive, required this.newBadges});
  final bool duplicate;
  final int starsAwarded;
  final int totalStars;
  final List<AdaptiveState> adaptive;
  final List<String> newBadges;
}

/// FastAPI client. Every request carries the parent's Firebase ID token.
class ApiService {
  ApiService({required Future<String?> Function() tokenProvider, String? baseUrl, Dio? dio})
      : _baseUrl = baseUrl ?? Env.apiBaseUrl,
        _dio = dio ?? Dio() {
    _dio.options
      ..baseUrl = _baseUrl ?? ''
      ..connectTimeout = const Duration(seconds: 8)
      ..sendTimeout = const Duration(seconds: 30)
      ..receiveTimeout = const Duration(seconds: 60);
    _dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      final token = await tokenProvider();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    }));
  }

  final String? _baseUrl;
  final Dio _dio;

  bool get isConfigured => _baseUrl != null && _baseUrl.isNotEmpty;
  String get baseUrlLabel => _baseUrl ?? 'not configured';

  void _ensure() {
    if (!isConfigured) throw BackendUnavailable('No backend URL is configured for this build.');
  }

  Future<Map<String, dynamic>> health() async {
    _ensure();
    try {
      final r = await _dio.get<Map<String, dynamic>>('/health');
      return r.data!;
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<SpeechAnalysis> analyzeSpeech({
    required String filePath,
    required String targetId,
    required String childId,
    required bool retainAudio,
  }) async {
    _ensure();
    try {
      final form = FormData.fromMap({
        'audio': await MultipartFile.fromFile(filePath, filename: 'attempt.wav'),
        'target_id': targetId,
        'child_id': childId,
        'retain_audio': retainAudio.toString(),
      });
      final r = await _dio.post<Map<String, dynamic>>('/api/v1/speech/analyze', data: form);
      return SpeechAnalysis.fromJson(r.data!);
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<PracticeResult> submitAttempt(ActivitySession s) async {
    _ensure();
    try {
      final r = await _dio.post<Map<String, dynamic>>('/api/v1/practice/attempt', data: s.toApiJson());
      final d = r.data!;
      return PracticeResult(
        duplicate: d['duplicate'] as bool,
        starsAwarded: (d['stars_awarded'] as num).toInt(),
        totalStars: (d['total_stars'] as num).toInt(),
        adaptive: (d['adaptive'] as List).map((e) => AdaptiveState.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
        newBadges: List<String>.from((d['new_badges'] ?? const []) as List),
      );
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<List<AdaptiveState>> updateAdaptive(String childId, List<String> targetIds) async {
    _ensure();
    try {
      final r = await _dio.post<List<dynamic>>('/api/v1/adaptive/update', data: {'child_id': childId, 'target_ids': targetIds});
      return r.data!.map((e) => AdaptiveState.fromMap(Map<String, dynamic>.from(e as Map))).toList();
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  /// Deletes recordings the backend retained for this child (requires prior guardian consent).
  Future<int> deleteRetainedAudio(String childId) async {
    _ensure();
    try {
      final r = await _dio.delete<Map<String, dynamic>>('/api/v1/speech/retained/$childId');
      return (r.data!['deleted'] as num).toInt();
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  Future<Map<String, dynamic>> datasetSummary() async {
    _ensure();
    try {
      final r = await _dio.get<Map<String, dynamic>>('/api/v1/dataset/summary');
      return r.data!;
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  AppException _map(DioException e) {
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.response == null) {
      return BackendUnavailable();
    }
    final code = e.response?.statusCode ?? 0;
    final detail = e.response?.data is Map ? (e.response!.data as Map)['detail'] : null;
    if (code == 401) return AppException('Your session has expired. Please sign in again.', code: 'unauthorized');
    if (code == 404) return AppException('Not found${detail is String ? ': $detail' : ''}.', code: 'not_found');
    return AppException(detail is String ? detail : 'Server error ($code).', code: 'http_$code');
  }
}
