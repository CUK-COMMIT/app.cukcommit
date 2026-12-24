Future<T?> safeApi<T>(Future<T> Function() call) async {
  try {
    return await call();
  } catch (e) {
    final s = e.toString();
    if (s.contains('SocketException') ||
        s.contains('Failed host lookup') ||
        s.contains('Connection closed') ||
        s.contains('Network')) {
      return null;
    }
    rethrow;
  }
}

Future<T?> safeRequest<T>(Future<T> Function() request) async {
  try {
    return await request();
  } catch (e) {
    if (e.toString().contains('SocketException') ||
        e.toString().contains('Failed host lookup') ||
        e.toString().contains('Network')) {
      return null;
    }
    rethrow;
  }
}
