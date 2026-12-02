import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../data/safety_tips_data.dart';
import 'notification_history_service.dart';

class DailySafetyTipsService {
  static final DailySafetyTipsService _instance =
      DailySafetyTipsService._internal();
  factory DailySafetyTipsService() => _instance;
  DailySafetyTipsService._internal();

  static const MethodChannel _channel = MethodChannel(
    'com.ishaa21.nirbhay/daily_tips',
  );

  static const String _prefEnabledKey = 'nirbhay_daily_tips_enabled';
  static const String _prefHourKey = 'nirbhay_daily_tips_hour';
  static const String _prefMinuteKey = 'nirbhay_daily_tips_minute';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _enabled = true;
  int _hour = 9;
  int _minute = 0;

  bool get isEnabled => _enabled;
  int get hour => _hour;
  int get minute => _minute;
  TimeOfDay get notificationTime => TimeOfDay(hour: _hour, minute: _minute);

  bool get isAndroid => !kIsWeb && Platform.isAndroid;

  Future<void> init() async {
    try {
      final enabledRaw = await _storage.read(key: _prefEnabledKey);
      final hourRaw = await _storage.read(key: _prefHourKey);
      final minuteRaw = await _storage.read(key: _prefMinuteKey);

      if (enabledRaw != null) _enabled = enabledRaw == 'true';
      if (hourRaw != null) _hour = int.tryParse(hourRaw) ?? 9;
      if (minuteRaw != null) _minute = int.tryParse(minuteRaw) ?? 0;
    } catch (e) {
      debugPrint('[DailySafetyTipsService] Storage read error: $e');
    }

    if (isAndroid) {
      try {
        final prefs = await _channel.invokeMapMethod<String, dynamic>(
          'getPreferences',
        );
        if (prefs != null) {
          _enabled = prefs['enabled'] as bool? ?? _enabled;
          _hour = prefs['hour'] as int? ?? _hour;
          _minute = prefs['minute'] as int? ?? _minute;
        }
        await _channel.invokeMethod('syncTipsPool', {
          'tipsJson': jsonEncode(kCuratedSafetyTips.map((t) => t.toMap()).toList()),
        });
      } catch (e) {
        debugPrint('[DailySafetyTipsService] Android sync error: $e');
      }
    }
  }

  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    await _saveAndSync();
  }

  Future<void> setNotificationTime(int hour, int minute) async {
    _hour = hour.clamp(0, 23);
    _minute = minute.clamp(0, 59);
    await _saveAndSync();
  }

  Future<void> _saveAndSync() async {
    try {
      await _storage.write(key: _prefEnabledKey, value: _enabled.toString());
      await _storage.write(key: _prefHourKey, value: _hour.toString());
      await _storage.write(key: _prefMinuteKey, value: _minute.toString());
    } catch (e) {
      debugPrint('[DailySafetyTipsService] Storage write error: $e');
    }

    if (isAndroid) {
      try {
        await _channel.invokeMethod('configureDailyTips', {
          'enabled': _enabled,
          'hour': _hour,
          'minute': _minute,
          'tipsJson': jsonEncode(kCuratedSafetyTips.map((t) => t.toMap()).toList()),
        });
      } catch (e) {
        debugPrint('[DailySafetyTipsService] Android configure error: $e');
      }
    }
  }

  Future<bool> sendTestNotification() async {
    if (!isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('sendTestNotification');
      if (res == true) {
        final tip = getTipForDate(DateTime.now());
        await NotificationHistoryService().addNotification(
          id: 'daily_tip_test_${DateTime.now().millisecondsSinceEpoch}',
          title: 'Daily Safety Tip • ${tip.category}',
          body: tip.message,
          category: 'safety_tip',
        );
      }
      return res == true;
    } catch (e) {
      debugPrint('[DailySafetyTipsService] sendTestNotification error: $e');
      return false;
    }
  }

  /// Deterministic daily tip selection for UI preview (rotates across full pool).
  SafetyTipItem getTipForDate(DateTime date) {
    final dayOfYear = date.difference(DateTime(date.year, 1, 1)).inDays;
    final idx = dayOfYear % kCuratedSafetyTips.length;
    return kCuratedSafetyTips[idx];
  }
}
