/// User-presentable error. [message] is safe to show to parents.
class AppException implements Exception {
  AppException(this.message, {this.code, this.cause});
  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() => 'AppException($code): $message';
}

class BackendUnavailable extends AppException {
  BackendUnavailable([String message = 'The Bolo server could not be reached.']) : super(message, code: 'backend_unavailable');
}
