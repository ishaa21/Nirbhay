import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../models/journey_model.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'device_sms_service.dart';
import 'notification_history_service.dart';

class JourneyService {
  static final JourneyService _instance = JourneyService._internal();
  factory JourneyService() => _instance;
  JourneyService._internal();

  static const MethodChannel _shareChannel = MethodChannel(
    'com.ishaa21.nirbhay/share',
  );

  // ── Helpers ────────────────────────────────────────────────────────────────

  Future<Map<String, String>> _authHeaders() async {
    final token = await AuthService().getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Uri _url(String path) => Uri.parse('${ApiConfig.baseUrl}/journey$path');

  Future<Position?> _tryGetLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) return null;
      }
      if (perm == LocationPermission.deniedForever) return null;

      // Try cached first
      Position? cached;
      try {
        cached = await Geolocator.getLastKnownPosition();
      } catch (_) {}

      // Fresh high-accuracy fix with 5s timeout
      try {
        return await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 5),
          ),
        );
      } catch (_) {
        return cached;
      }
    } catch (e) {
      debugPrint('[JourneyService] Location error: $e');
      return null;
    }
  }

  // ── API Methods ────────────────────────────────────────────────────────────

  /// Start a new live journey session.
  /// [shareMode] is 'manual' (native share sheet) or 'contacts' (SMS to selected contacts).
  Future<Map<String, dynamic>> startJourney({
    String? destination,
    String shareMode = 'manual',
    List<String>? selectedContactIds,
    bool routeDeviationEnabled = true,
    int deviationThresholdMeters = 150,
    bool forceNew = false,
  }) async {
    try {
      final headers = await _authHeaders();
      if (!headers.containsKey('Authorization')) {
        return {'success': false, 'message': 'Not authenticated.'};
      }

      final position = await _tryGetLocation();
      final body = <String, dynamic>{
        'shareMode': shareMode,
        'selectedContactIds': ?selectedContactIds,
        'routeDeviationEnabled': routeDeviationEnabled,
        'deviationThresholdMeters': deviationThresholdMeters,
        'forceNew': forceNew,
        if (destination != null && destination.trim().isNotEmpty)
          'destination': destination.trim(),
        if (position != null) 'latitude': position.latitude,
        if (position != null) 'longitude': position.longitude,
      };

      final response = await http
          .post(_url(''), headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 15));

      Map<String, dynamic> data = {};
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } catch (_) {
        return {
          'success': false,
          'message': response.statusCode >= 500
              ? 'Server is starting up. Please retry in a few moments.'
              : 'Server returned unexpected response (${response.statusCode}).',
        };
      }

      if (response.statusCode == 201) {
        return {
          'success': true,
          'journey': JourneyModel.fromJson(data['journey']),
          'trackingUrl': (() { final j = JourneyModel.fromJson(data['journey']); final d = j.destination?.trim(); NotificationHistoryService().addNotification(id: 'journey_history_${j.id}', title: 'Live Journey Started', body: (d != null && d.isNotEmpty) ? 'Destination: $d • Live location sharing active.' : 'Live location sharing active.', category: 'journey', timestamp: j.startedAt); return data['trackingUrl']; })(),
          'message': data['message'] ?? 'Journey started.',
          'notifications': data['notifications'],
        };
      } else if (response.statusCode == 409) {
        return {
          'success': false,
          'alreadyActive': true,
          'journeyId': data['journeyId'],
          'message': data['message'] ?? 'A journey is already active.',
        };
      } else {
        return {
          'success': false,
          'message':
              data['message'] ??
              'Failed to start journey (${response.statusCode}).',
        };
      }
    } on TimeoutException {
      return {'success': false, 'message': 'Request timed out.'};
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  /// Fetch the authenticated user's currently active journey.
  Future<Map<String, dynamic>> getActiveJourney() async {
    try {
      final headers = await _authHeaders();
      if (!headers.containsKey('Authorization')) {
        return {
          'success': false,
          'active': false,
          'message': 'Not authenticated.',
        };
      }

      final response = await http
          .get(_url('/active'), headers: headers)
          .timeout(const Duration(seconds: 10));

      Map<String, dynamic> data = {};
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } catch (_) {
        return {
          'success': false,
          'active': false,
          'message': 'Unexpected response format.',
        };
      }

      if (response.statusCode == 200) {
        final bool active = data['active'] as bool? ?? false;
        return {
          'success': true,
          'active': active,
          'journey': active && data['journey'] != null
              ? JourneyModel.fromJson(data['journey'] as Map<String, dynamic>)
              : null,
        };
      } else {
        return {
          'success': false,
          'active': false,
          'message': data['message'] ?? 'Failed to fetch journey.',
        };
      }
    } on TimeoutException {
      return {'success': false, 'active': false, 'message': 'Timed out.'};
    } catch (e) {
      return {
        'success': false,
        'active': false,
        'message': 'Connection error.',
      };
    }
  }

  /// Upload a GPS breadcrumb for an active journey.
  Future<Map<String, dynamic>> uploadLocation({
    required String journeyId,
    required double latitude,
    required double longitude,
    double? accuracy,
    double? speed,
    double? heading,
  }) async {
    try {
      final headers = await _authHeaders();
      if (!headers.containsKey('Authorization')) {
        return {'success': false, 'message': 'Not authenticated.'};
      }

      final body = <String, dynamic>{
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': ?accuracy,
        'speed': ?speed,
        'heading': ?heading,
      };

      final response = await http
          .post(
            _url('/$journeyId/location'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      return {
        'success': response.statusCode == 200,
        'deviationDetected': data['deviationDetected'] ?? false,
        'deviationDistance': data['deviationDistance'],
        'message': data['message'],
      };
    } catch (e) {
      debugPrint('[JourneyService] uploadLocation error: $e');
      return {'success': false, 'message': 'Failed to upload location.'};
    }
  }

  /// End (complete or cancel) a journey.
  Future<Map<String, dynamic>> endJourney({
    required String journeyId,
    String reason = 'COMPLETED', // or 'CANCELLED'
  }) async {
    try {
      final headers = await _authHeaders();
      if (!headers.containsKey('Authorization')) {
        return {'success': false, 'message': 'Not authenticated.'};
      }

      final response = await http
          .patch(
            _url('/$journeyId/end'),
            headers: headers,
            body: jsonEncode({'reason': reason}),
          )
          .timeout(const Duration(seconds: 15));

      Map<String, dynamic> data = {};
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } catch (_) {
        if (response.statusCode == 200) {
          return {'success': true, 'message': 'Journey ended.'};
        }
        return {
          'success': false,
          'message': 'Failed to end journey (${response.statusCode}).',
        };
      }

      if (response.statusCode == 200) {
        return {
          'success': true,
          'journey': data['journey'] != null
              ? JourneyModel.fromJson(data['journey'])
              : null,
          'notifications': data['notifications'],
          'message': data['message'] ?? 'Journey ended.',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to end journey.',
        };
      }
    } on TimeoutException {
      return {'success': false, 'message': 'Request timed out.'};
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  /// Toggle route deviation alarm.
  Future<Map<String, dynamic>> updateDeviationAlarm({
    required String journeyId,
    required bool enabled,
    int? thresholdMeters,
  }) async {
    try {
      final headers = await _authHeaders();
      final response = await http
          .patch(
            _url('/$journeyId/deviation-alarm'),
            headers: headers,
            body: jsonEncode({
              'enabled': enabled,
              'thresholdMeters': ?thresholdMeters,
            }),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {'success': response.statusCode == 200, ...data};
    } catch (e) {
      return {'success': false, 'message': 'Error: $e'};
    }
  }

  /// Get the journey history list.
  Future<Map<String, dynamic>> getJourneyHistory() async {
    try {
      final headers = await _authHeaders();
      final response = await http
          .get(_url('/history'), headers: headers)
          .timeout(const Duration(seconds: 12));

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200) {
        final List raw = data['journeys'] as List? ?? [];
        return {
          'success': true,
          'journeys': raw
              .map((e) => JourneyModel.fromJson(e as Map<String, dynamic>))
              .toList(),
        };
      }
      return {'success': false, 'message': data['message']};
    } catch (e) {
      return {'success': false, 'message': 'Error: $e'};
    }
  }

  /// Revoke public tracking link for a journey.
  Future<Map<String, dynamic>> revokeJourney({
    required String journeyId,
  }) async {
    try {
      final headers = await _authHeaders();
      if (!headers.containsKey('Authorization')) {
        return {'success': false, 'message': 'Not authenticated.'};
      }
      final response = await http
          .post(_url('/$journeyId/revoke'), headers: headers)
          .timeout(const Duration(seconds: 12));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return {
        'success': response.statusCode == 200 && data['success'] == true,
        'journey': data['journey'] != null
            ? JourneyModel.fromJson(data['journey'])
            : null,
        'message': data['message'] ?? 'Journey link revoked.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to revoke link: $e'};
    }
  }

  /// Opens the native Android share sheet (WhatsApp, SMS, Telegram, etc.).
  Future<bool> shareLinkNatively(String url, {String? destination}) async {
    final destText = (destination != null && destination.trim().isNotEmpty)
        ? ' to ${destination.trim()}'
        : '';
    final message =
        'Track my live journey$destText on Nirbhay: $url';
    try {
      final ok = await _shareChannel.invokeMethod<bool>('shareText', {
        'text': message,
        'subject': 'Nirbhay Live Journey Link',
      });
      return ok == true;
    } catch (e) {
      debugPrint('[JourneyService] shareLinkNatively error: $e');
      return false;
    }
  }

  /// Dispatches SMS to selected contacts when backend returns DEVICE_REQUIRED,
  /// or normalizes GATEWAY delivery results. Never silently reports success on failure.
  Future<List<Map<String, dynamic>>> dispatchContactSmsFromPayload(
    Map<String, dynamic>? notifications,
  ) async {
    if (notifications == null) return [];

    final dispatchMode = notifications['dispatchMode']?.toString();
    final rawRecipients = (notifications['recipients'] as List?) ?? [];

    if (dispatchMode != 'DEVICE') {
      return rawRecipients
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    }

    final deviceSms = notifications['deviceSms'] as Map<String, dynamic>?;
    if (deviceSms == null) {
      return rawRecipients
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    }

    final messageBody = deviceSms['messageBody']?.toString() ?? '';
    final deviceRecipients = (deviceSms['recipients'] as List?) ?? [];
    final resultsByContactId = <String, Map<String, dynamic>>{};

    for (final r in rawRecipients) {
      final map = Map<String, dynamic>.from(r as Map);
      final cid = map['contactId']?.toString() ?? '';
      resultsByContactId[cid] = map;
    }

    if (deviceRecipients.isEmpty) {
      return resultsByContactId.values.toList();
    }

    final deviceSmsService = DeviceSmsService();
    if (!deviceSmsService.isAndroid) {
      for (final r in deviceRecipients) {
        final map = Map<String, dynamic>.from(r as Map);
        final cid = map['contactId']?.toString() ?? '';
        resultsByContactId[cid] = {
          ...map,
          'status': 'FAILED',
          'errorMessage': 'Direct SMS is only supported on Android devices.',
        };
      }
      return resultsByContactId.values.toList();
    }

    final caps = await deviceSmsService.checkCapabilities();
    bool hasPerm = caps['hasSendSmsPermission'] == true;
    if (!hasPerm) {
      hasPerm = await deviceSmsService.requestSendPermission();
    }

    if (!hasPerm) {
      for (final r in deviceRecipients) {
        final map = Map<String, dynamic>.from(r as Map);
        final cid = map['contactId']?.toString() ?? '';
        resultsByContactId[cid] = {
          ...map,
          'status': 'FAILED',
          'errorMessage': 'SMS permission denied on device.',
        };
      }
      return resultsByContactId.values.toList();
    }

    final smsMessages = <DeviceSmsMessage>[];
    final reqIdToContactId = <String, String>{};
    for (final r in deviceRecipients) {
      final map = Map<String, dynamic>.from(r as Map);
      final cid = map['contactId']?.toString() ?? '';
      final reqId = map['notificationId']?.toString() ??
          'journey_${cid}_${DateTime.now().millisecondsSinceEpoch}';
      final phone = map['dispatchPhone']?.toString() ??
          map['contactPhone']?.toString() ??
          '';
      reqIdToContactId[reqId] = cid;
      smsMessages.add(
        DeviceSmsMessage(
          clientRequestId: reqId,
          phone: phone,
          body: messageBody,
        ),
      );
    }

    final sendResults = await deviceSmsService.sendMessages(smsMessages);
    final pendingIds = <String>{};
    for (final sr in sendResults) {
      final cid = reqIdToContactId[sr.clientRequestId] ?? '';
      final existing = resultsByContactId[cid] ?? {};
      if (sr.status == 'FAILED') {
        resultsByContactId[cid] = {
          ...existing,
          'status': 'FAILED',
          'errorMessage': sr.errorMessage ?? 'Failed to queue SMS on device.',
        };
      } else {
        pendingIds.add(sr.clientRequestId);
      }
    }

    if (pendingIds.isNotEmpty) {
      final outcomes = await deviceSmsService.waitForOutcomes(
        pendingIds,
        timeout: const Duration(seconds: 20),
      );
      for (final reqId in pendingIds) {
        final cid = reqIdToContactId[reqId] ?? '';
        final existing = resultsByContactId[cid] ?? {};
        final outcome = outcomes[reqId];
        final outcomeStatus = outcome?.deliveredStatus ?? outcome?.sentStatus;
        final outcomeError = outcome?.deliveredError ?? outcome?.sentError;
        if (outcome == null || outcomeStatus == null) {
          resultsByContactId[cid] = {
            ...existing,
            'status': 'FAILED',
            'errorMessage': 'SMS delivery confirmation timed out.',
          };
        } else if (outcomeStatus == 'SENT' || outcomeStatus == 'DELIVERED') {
          resultsByContactId[cid] = {
            ...existing,
            'status': 'SENT',
            'errorMessage': null,
          };
        } else {
          resultsByContactId[cid] = {
            ...existing,
            'status': 'FAILED',
            'errorMessage': outcomeError ?? 'SMS failed to send.',
          };
        }
      }
    }

    return resultsByContactId.values.toList();
  }
}
