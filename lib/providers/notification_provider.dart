import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/utils/database_errors.dart';
import 'package:workshop2/models/app_notification.dart';
import 'package:workshop2/repositories/notification_repository.dart';

/// Liste des notifications, compteur de non lues et mise à jour en direct.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider(this._repository);

  final NotificationRepository _repository;
  RealtimeChannel? _channel;
  String? _userId;

  bool loading = false;
  String? error;
  List<AppNotification> items = [];

  int get unreadCount => items.where((item) => item.unread).length;

  List<AppNotification> latest([int count = 3]) => items.take(count).toList();

  /// Démarre l'écoute pour l'utilisateur connecté.
  Future<void> start(String userId) async {
    if (_userId == userId) return;
    await stop();
    _userId = userId;
    try {
      _channel = _repository.subscribe(userId, () => load(silent: true));
    } catch (caught) {
      debugPrint('Realtime indisponible : $caught');
    }
    await load();
  }

  Future<void> stop() async {
    final channel = _channel;
    _channel = null;
    _userId = null;
    items = [];
    if (channel != null) {
      try {
        await _repository.unsubscribe(channel);
      } catch (caught) {
        debugPrint('Fermeture Realtime : $caught');
      }
    }
    notifyListeners();
  }

  Future<void> load({bool silent = false}) async {
    if (_userId == null) return;
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      items = (await _repository.fetch()).data;
      error = null;
    } catch (caught) {
      if (!silent) error = mapDatabaseError(caught);
      debugPrint('Notifications : $caught');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> markRead(AppNotification notification) async {
    if (!notification.unread) return;
    items = [
      for (final item in items)
        item.id == notification.id ? item.markedRead() : item,
    ];
    notifyListeners();
    try {
      await _repository.markRead(notification.id);
    } catch (caught) {
      debugPrint('Lecture notification : $caught');
    }
  }

  Future<void> markAllRead() async {
    items = [for (final item in items) item.unread ? item.markedRead() : item];
    notifyListeners();
    try {
      await _repository.markAllRead();
    } catch (caught) {
      error = mapDatabaseError(caught);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) _repository.unsubscribe(channel);
    super.dispose();
  }
}
