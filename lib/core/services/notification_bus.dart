import 'dart:async';

class NotificationBus {
  NotificationBus._();
  static final instance = NotificationBus._();

  final _controller = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get stream => _controller.stream;

  void add(Map<String, dynamic> data) {
    _controller.add(data);
  }
}
