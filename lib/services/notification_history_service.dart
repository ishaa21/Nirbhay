import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/journey_model.dart';
import '../models/sos_model.dart';
import 'auth_service.dart';
import 'daily_safety_tips_service.dart';
import 'journey_service.dart';
import 'sos_service.dart';

class AppNotificationItem {
  final String id;
  final String title;
  final String body;
  final String category; // sos | route_alert | safety_tip | journey | timer
  final DateTime timestamp;
  final bool isRead;
  final Map<String, dynamic>? metadata;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.timestamp,
    this.isRead = false,
    this.metadata,
  });

  AppNotificationItem copyWith({
    String? title,
    String? body,
    String? category,
    DateTime? timestamp,
    bool? isRead,
    Map<String, dynamic>? metadata,
  }) {
    return AppNotificationItem(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category ?? this.category,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      metadata: metadata ?? this.metadata,
    );
  }

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      category: json['category']?.toString() ?? 'system',
      timestamp:
          DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
          DateTime.now(),
      isRead: json['isRead'] == true,
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'category': category,
    'timestamp': timestamp.toIso8601String(),
    'isRead': isRead,
    if (metadata != null) 'metadata': metadata,
  };
}

class NotificationHistoryService {
  static final NotificationHistoryService _instance =
      NotificationHistoryService._internal();
  factory NotificationHistoryService() => _instance;
  NotificationHistoryService._internal();

  static const String _storagePrefix = 'nirbhay_notifications_v1_';
  static const int _maxStoredItems = 60;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  final ValueNotifier<List<AppNotificationItem>> notificationsNotifier =
      ValueNotifier<List<AppNotificationItem>>([]);
  final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);

  String? _loadedScopeKey;
  bool _isRefreshing = false;

  Future<String> _currentStorageKey() async {
    try {
      final user = await AuthService().getCurrentUser();
      final suffix = (user != null && user.id.isNotEmpty) ? user.id : 'guest';
      return '$_storagePrefix$suffix';
    } catch (_) {
      return '${_storagePrefix}guest';
    }
  }

  Future<void> init({bool forceReload = false}) async {
    final key = await _currentStorageKey();
    if (!forceReload && _loadedScopeKey == key) return;
    _loadedScopeKey = key;

    try {
      final raw = await _storage.read(key: key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final items = decoded
              .whereType<Map>()
              .map(
                (e) =>
                    AppNotificationItem.fromJson(Map<String, dynamic>.from(e)),
              )
              .where((item) => item.id.isNotEmpty)
              .toList();
          _commitList(items, persist: false);
          return;
        }
      }
    } catch (e) {
      debugPrint('[NotificationHistory] init read error: $e');
    }

    _commitList([], persist: false);
  }

  Future<void> addNotification({
    required String id,
    required String title,
    required String body,
    required String category,
    DateTime? timestamp,
    bool isRead = false,
    Map<String, dynamic>? metadata,
  }) async {
    await init();
    final current = List<AppNotificationItem>.from(notificationsNotifier.value);
    final idx = current.indexWhere((item) => item.id == id);
    final entry = AppNotificationItem(
      id: id,
      title: title,
      body: body,
      category: category,
      timestamp: timestamp ?? DateTime.now(),
      isRead: isRead,
      metadata: metadata,
    );

    if (idx >= 0) {
      current[idx] = entry.copyWith(isRead: current[idx].isRead && isRead);
    } else {
      current.add(entry);
    }
    _commitList(current);
  }

  Future<void> markAsRead(String id) async {
    await init();
    final current = notificationsNotifier.value
        .map((item) => item.id == id ? item.copyWith(isRead: true) : item)
        .toList();
    _commitList(current);
  }

  Future<void> markAllAsRead() async {
    await init();
    final current = notificationsNotifier.value
        .map((item) => item.isRead ? item : item.copyWith(isRead: true))
        .toList();
    _commitList(current);
  }

  Future<void> clearAll() async {
    await init();
    _commitList([]);
  }

  /// Syncs previous SOS alerts, journey updates, and daily tips into history.
  Future<void> refreshFromBackend() async {
    await init();
    if (_isRefreshing) return;
    _isRefreshing = true;

    try {
      final token = await AuthService().getToken();
      final current = List<AppNotificationItem>.from(
        notificationsNotifier.value,
      );
      final existingById = {for (final item in current) item.id: item};

      void mergeItem(AppNotificationItem item) {
        final existing = existingById[item.id];
        if (existing != null) {
          // Preserve read state if user already read it; refresh title/body if status changed
          existingById[item.id] = item.copyWith(
            isRead: existing.isRead || item.isRead,
          );
        } else {
          existingById[item.id] = item;
        }
      }

      if (token != null && token.isNotEmpty) {
        final results = await Future.wait([
          SosService().getSosHistory(),
          JourneyService().getJourneyHistory(),
        ]);

        final sosRes = results[0];
        if (sosRes['success'] == true &&
            sosRes['incidents'] is List<SosIncidentModel>) {
          final incidents = sosRes['incidents'] as List<SosIncidentModel>;
          for (final incident in incidents) {
            final status = incident.status.toUpperCase();
            final String title;
            final String body;
            final DateTime when;

            if (status == 'ACTIVE') {
              title = 'SOS Alert Active';
              body =
                  'Emergency alert is active (${incident.notificationStatus}). Guardians have been notified.';
              when = incident.activatedAt;
            } else if (status == 'RESOLVED') {
              title = 'SOS Alert Resolved';
              body =
                  'Marked safe and emergency alert closed (${incident.notificationStatus}).';
              when = incident.resolvedAt ?? incident.activatedAt;
            } else {
              title = 'SOS Alert Cancelled';
              body = 'Emergency alert was cancelled.';
              when = incident.cancelledAt ?? incident.activatedAt;
            }

            mergeItem(
              AppNotificationItem(
                id: 'sos_history_${incident.id}',
                title: title,
                body: body,
                category: 'sos',
                timestamp: when,
                isRead: !incident.isActive,
                metadata: {'incidentId': incident.id, 'status': status},
              ),
            );
          }
        }

        final journeyRes = results[1];
        if (journeyRes['success'] == true &&
            journeyRes['journeys'] is List<JourneyModel>) {
          final journeys = journeyRes['journeys'] as List<JourneyModel>;
          for (final journey in journeys) {
            final dest = journey.destination?.trim();
            final destLabel = (dest != null && dest.isNotEmpty)
                ? 'Destination: $dest'
                : 'Live location sharing';
            final String title;
            final String body;
            final DateTime when;

            if (journey.isActive) {
              title = 'Live Journey Active';
              body = '$destLabel • Sharing live route updates.';
              when = journey.startedAt;
            } else if (journey.status == 'REVOKED') {
              title = 'Journey Link Revoked';
              body = '$destLabel • Tracking link was revoked.';
              when = journey.revokedAt ?? journey.endedAt ?? journey.startedAt;
            } else if (journey.status == 'CANCELLED') {
              title = 'Live Journey Cancelled';
              body = '$destLabel • Journey sharing was cancelled.';
              when = journey.endedAt ?? journey.startedAt;
            } else {
              title = 'Live Journey Completed';
              body = '$destLabel • Arrived safely and ended sharing.';
              when = journey.endedAt ?? journey.startedAt;
            }

            mergeItem(
              AppNotificationItem(
                id: 'journey_history_${journey.id}',
                title: title,
                body: body,
                category: 'journey',
                timestamp: when,
                isRead: !journey.isActive,
                metadata: {'journeyId': journey.id, 'status': journey.status},
              ),
            );
          }
        }
      }

      // Include today's daily safety tip if enabled and scheduled time has passed
      final tipsService = DailySafetyTipsService();
      if (tipsService.isEnabled) {
        final now = DateTime.now();
        final scheduledToday = DateTime(
          now.year,
          now.month,
          now.day,
          tipsService.hour,
          tipsService.minute,
        );
        if (!now.isBefore(scheduledToday)) {
          final tip = tipsService.getTipForDate(now);
          final dateKey =
              '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
          mergeItem(
            AppNotificationItem(
              id: 'daily_tip_$dateKey',
              title: 'Daily Safety Tip • ${tip.category}',
              body: tip.message,
              category: 'safety_tip',
              timestamp: scheduledToday,
              isRead: true,
            ),
          );
        }
      }

      _commitList(existingById.values.toList());
    } catch (e) {
      debugPrint('[NotificationHistory] refreshFromBackend error: $e');
    } finally {
      _isRefreshing = false;
    }
  }

  void _commitList(List<AppNotificationItem> items, {bool persist = true}) {
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final trimmed = items.length > _maxStoredItems
        ? items.sublist(0, _maxStoredItems)
        : items;

    notificationsNotifier.value = List.unmodifiable(trimmed);
    unreadCountNotifier.value = trimmed.where((item) => !item.isRead).length;

    if (persist) {
      _persistList(trimmed);
    }
  }

  Future<void> _persistList(List<AppNotificationItem> items) async {
    try {
      final key = _loadedScopeKey ?? await _currentStorageKey();
      final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
      await _storage.write(key: key, value: encoded);
    } catch (e) {
      debugPrint('[NotificationHistory] persist error: $e');
    }
  }
}
