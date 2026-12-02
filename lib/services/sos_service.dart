import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../models/sos_model.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'contact_service.dart';
import 'location_update_service.dart';
import 'sos_sms_dispatcher.dart';
import 'language_service.dart';
import 'nearby_service.dart';
import 'notification_history_service.dart';

/// Encapsulates the location fix for an emergency SOS.
class SosLocationResult {
  final double? latitude;
  final double? longitude;
  final bool isLastKnown;
  final DateTime? timestamp;

  const SosLocationResult({
    this.latitude,
    this.longitude,
    this.isLastKnown = false,
    this.timestamp,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  String? get formattedTimestamp {
    if (timestamp == null) return null;
    return timestamp!.toLocal().toString().split('.')[0];
  }
}

class SosService {
  static final SosService _instance = SosService._internal();
  factory SosService() => _instance;
  SosService._internal();

  static const String _lastLocationKey = 'nirbhay_last_gps_fix';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  SosIncidentModel? _activeOfflineIncident;

  /// Returns current active offline incident if present
  SosIncidentModel? get activeOfflineIncident => _activeOfflineIncident;

  /// Clear active offline incident
  void clearActiveOfflineIncident() {
    _activeOfflineIncident = null;
  }

  /// Store any location fix persistently so it's available as fallback
  static Future<void> cacheLocationFix(
    double latitude,
    double longitude,
    DateTime timestamp,
  ) async {
    try {
      const storage = FlutterSecureStorage();
      final data = jsonEncode({
        'latitude': latitude,
        'longitude': longitude,
        'timestamp': timestamp.toIso8601String(),
      });
      await storage.write(key: _lastLocationKey, value: data);
    } catch (e) {
      debugPrint('[SOS Location] Failed to persist last location: $e');
    }
  }

  Future<SosLocationResult> _getPersistedFallbackLocation() async {
    try {
      final raw = await _storage.read(key: _lastLocationKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final lat = double.tryParse(map['latitude'].toString());
        final lng = double.tryParse(map['longitude'].toString());
        final tsStr = map['timestamp']?.toString();
        final ts = tsStr != null ? DateTime.tryParse(tsStr) : null;
        if (lat != null && lng != null) {
          return SosLocationResult(
            latitude: lat,
            longitude: lng,
            isLastKnown: true,
            timestamp: ts,
          );
        }
      }
    } catch (_) {}
    return const SosLocationResult(
      latitude: null,
      longitude: null,
      isLastKnown: false,
      timestamp: null,
    );
  }

  /// Acquire freshest GPS coordinates within bounded timeout (default 4s),
  /// falling back to last-known coordinates with timestamp, or null without blocking alert.
  Future<SosLocationResult> getSosLocation({
    Duration freshTimeout = const Duration(seconds: 4),
  }) async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint(
          '[SOS Location] GPS service disabled. Using stored fallback.',
        );
        return await _getPersistedFallbackLocation();
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        debugPrint(
          '[SOS Location] Location permission denied. Using stored fallback.',
        );
        return await _getPersistedFallbackLocation();
      }

      // Read last-known position immediately as instant candidate
      Position? cachedPosition;
      try {
        cachedPosition = await Geolocator.getLastKnownPosition();
      } catch (_) {}

      // Attempt fresh high-accuracy GPS fix with bounded timeout
      try {
        final fresh = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: freshTimeout,
          ),
        );
        final ts = fresh.timestamp;
        cacheLocationFix(fresh.latitude, fresh.longitude, ts);
        return SosLocationResult(
          latitude: fresh.latitude,
          longitude: fresh.longitude,
          isLastKnown: false,
          timestamp: ts,
        );
      } catch (e) {
        debugPrint(
          '[SOS Location] Fresh GPS timed out ($e). Falling back to last known location.',
        );
      }

      if (cachedPosition != null) {
        final ts = cachedPosition.timestamp;
        cacheLocationFix(cachedPosition.latitude, cachedPosition.longitude, ts);
        return SosLocationResult(
          latitude: cachedPosition.latitude,
          longitude: cachedPosition.longitude,
          isLastKnown: true,
          timestamp: ts,
        );
      }

      return await _getPersistedFallbackLocation();
    } catch (e) {
      debugPrint('[SOS Location] Error in getSosLocation: $e');
      return await _getPersistedFallbackLocation();
    }
  }

  /// Build standard SOS alert SMS body.
  /// Includes readable address if available, or coordinates link, and live tracking URL.
  static String buildAlertMessage({
    required DateTime activatedAt,
    SosLocationResult? location,
    String? trackingUrl,
    String? address,
    String? langCode,
  }) {
    return LanguageService().buildLocalizedSosAlertMessage(
      activatedAt: activatedAt,
      latitude: location?.latitude,
      longitude: location?.longitude,
      isLastKnown: location?.isLastKnown ?? false,
      locationTimestamp: location?.timestamp,
      trackingUrl: trackingUrl,
      address: address,
      targetLanguageCode: langCode,
    );
  }

  /// Create / Activate an SOS incident.
  /// Dispatches direct Android SIM SMS without internet dependency,
  /// and runs backend incident registration independently.
  Future<Map<String, dynamic>> createSos() async {
    try {
      // 1. Deduplication: check if an active incident already exists locally
      if (_activeOfflineIncident != null && _activeOfflineIncident!.isActive) {
        return {
          'success': false,
          'alreadyActive': true,
          'incident': _activeOfflineIncident,
          'message': 'An active SOS incident is already in progress.',
        };
      }

      final now = DateTime.now();
      final localIncidentId = 'offline_sos_${now.millisecondsSinceEpoch}';

      // 2. Acquire freshest GPS coordinates with bounded 4s timeout
      final locationResult = await getSosLocation();

      // 3. Fetch emergency contacts (falls back to local cache if offline)
      final contacts = await EmergencyContactService().getLocalContacts();
      final alertContacts = contacts.where((c) => c.autoAlert).toList();
      final targetContacts = alertContacts.isNotEmpty
          ? alertContacts
          : contacts;

      // 4. Try quick reverse geocoding if coordinates are available
      String? resolvedAddress;
      if (locationResult.latitude != null && locationResult.longitude != null) {
        try {
          final geo = await NearbyService()
              .reverseGeocode(
                lat: locationResult.latitude!,
                lng: locationResult.longitude!,
              )
              .timeout(const Duration(milliseconds: 1500));
          if (geo['success'] == true && geo['formattedLocation'] != null) {
            resolvedAddress = geo['formattedLocation'].toString();
          }
        } catch (_) {}
      }

      // 5. Try registering with backend first so the SOS SMS includes the live
      //    https://nirbhay-9d5i.onrender.com/track/<token> link.
      //    If offline or backend fails, fall back immediately to direct SIM SMS.
      final token = await AuthService().getToken();
      if (token != null && token.isNotEmpty) {
        try {
          final url = Uri.parse('${ApiConfig.baseUrl}/sos');
          final Map<String, dynamic> requestBody = {};
          if (locationResult.latitude != null &&
              locationResult.longitude != null) {
            requestBody['latitude'] = locationResult.latitude;
            requestBody['longitude'] = locationResult.longitude;
          }
          if (resolvedAddress != null && resolvedAddress.isNotEmpty) {
            requestBody['address'] = resolvedAddress;
          }

          final response = await http
              .post(
                url,
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $token',
                },
                body: jsonEncode(requestBody),
              )
              .timeout(const Duration(seconds: 10));

          final data = jsonDecode(response.body);

          if (response.statusCode == 201) {
            final serverIncident = SosIncidentModel.fromJson(data['incident']);
            _activeOfflineIncident = serverIncident;

            // Start continuous GPS tracking for the server incident ID
            LocationUpdateService().start(sosId: serverIncident.id);
            NotificationHistoryService().addNotification(
              id: 'sos_history_${serverIncident.id}',
              title: 'SOS Alert Active',
              body:
                  'Emergency SOS triggered. Alerting your emergency contacts.',
              category: 'sos',
              timestamp: serverIncident.activatedAt,
              metadata: {'incidentId': serverIncident.id, 'status': 'ACTIVE'},
            );
            LocationUpdateService().start(sosId: serverIncident.id);

            final deviceSms = data['deviceSms'] as Map<String, dynamic>?;
            final deviceRecipients = (deviceSms?['recipients'] as List?) ?? [];
            bool smsDispatched = false;

            if (deviceSms != null && deviceRecipients.isNotEmpty) {
              await SosSmsDispatcher().dispatchDeviceSmsPayload(
                sosId: serverIncident.id,
                deviceSms: deviceSms,
              );
              smsDispatched = true;
            } else if (targetContacts.isNotEmpty) {
              final messageWithLink = buildAlertMessage(
                activatedAt: now,
                location: locationResult,
                trackingUrl: serverIncident.trackingUrl,
                address: resolvedAddress,
              );
              final directRes = await SosSmsDispatcher().dispatchDirectSms(
                sosId: serverIncident.id,
                contacts: targetContacts,
                messageBody: messageWithLink,
              );
              smsDispatched = directRes['success'] == true;
            }

            return {
              'success': true,
              'incident': serverIncident,
              'message': data['message'] ?? 'SOS incident activated.',
              'notifications': data['notifications'],
              'deviceSms': deviceSms,
              'smsDispatched': smsDispatched,
            };
          } else if (response.statusCode == 409) {
            final serverIncident = data['incident'] != null
                ? SosIncidentModel.fromJson(data['incident'])
                : null;
            if (serverIncident != null) {
              _activeOfflineIncident = serverIncident;
              LocationUpdateService().start(sosId: serverIncident.id);
            }
            return {
              'success': false,
              'alreadyActive': true,
              'incident': serverIncident,
              'message':
                  data['message'] ??
                  'An active SOS incident is already in progress.',
            };
          }
        } on SocketException catch (_) {
          debugPrint(
            '[SOS Service] Backend offline. Falling back to direct offline SMS.',
          );
        } on TimeoutException catch (_) {
          debugPrint(
            '[SOS Service] Backend timed out. Falling back to direct offline SMS.',
          );
        } catch (netErr) {
          debugPrint(
            '[SOS Service] Backend registration error ($netErr). Falling back to direct offline SMS.',
          );
        }
      }

      // 6. Offline / fallback path: dispatch direct Android SIM SMS immediately
      final messageBody = buildAlertMessage(
        activatedAt: now,
        location: locationResult,
        address: resolvedAddress,
      );

      Map<String, dynamic>? smsDispatchResult;
      if (targetContacts.isNotEmpty) {
        try {
          smsDispatchResult = await SosSmsDispatcher().dispatchDirectSms(
            sosId: localIncidentId,
            contacts: targetContacts,
            messageBody: messageBody,
          );
        } catch (smsErr) {
          debugPrint('[SOS Service] Direct SIM SMS dispatch error: $smsErr');
        }
      }

      final localIncident = SosIncidentModel(
        id: localIncidentId,
        userId: '',
        status: 'ACTIVE',
        latitude: locationResult.latitude,
        longitude: locationResult.longitude,
        activatedAt: now,
        notificationStatus: (smsDispatchResult?['success'] == true)
            ? 'SENT'
            : 'PENDING',
      );
      _activeOfflineIncident = localIncident;

      // Start continuous GPS tracking automatically
      LocationUpdateService().start(sosId: localIncident.id);
      NotificationHistoryService().addNotification(
        id: 'sos_history_${localIncident.id}',
        title: 'SOS Alert Triggered (Offline SMS)',
        body: smsDispatchResult?['success'] == true
            ? 'Emergency SMS dispatched to your contacts.'
            : 'Offline SOS activated.',
        category: 'sos',
        timestamp: now,
        metadata: {'incidentId': localIncident.id, 'status': 'ACTIVE'},
      );
      LocationUpdateService().start(sosId: localIncident.id);

      return {
        'success': true,
        'incident': localIncident,
        'offline': true,
        'smsDispatched': smsDispatchResult?['success'] == true,
        'message':
            'SOS alert activated offline. Emergency SMS sent to contacts.',
      };
    } catch (e) {
      debugPrint('[SOS Service] Exception in createSos: $e');
      final errorStr = e.toString().toLowerCase();
      final userFriendlyMsg =
          (e is TimeoutException ||
              errorStr.contains('timeout') ||
              errorStr.contains('timed out'))
          ? 'Network request timed out. Direct emergency SMS was initiated.'
          : 'Failed to trigger SOS alert. Please check connection and try again.';
      return {'success': false, 'message': userFriendlyMsg};
    }
  }

  /// Synchronize pending offline SOS incident with backend when connectivity is restored
  Future<void> syncPendingOfflineSos() async {
    if (_activeOfflineIncident == null ||
        !_activeOfflineIncident!.id.startsWith('offline_')) {
      return;
    }

    try {
      final token = await AuthService().getToken();
      if (token == null || token.isEmpty) return;

      final incident = _activeOfflineIncident!;
      final url = Uri.parse('${ApiConfig.baseUrl}/sos');
      final Map<String, dynamic> requestBody = {};
      if (incident.latitude != null && incident.longitude != null) {
        requestBody['latitude'] = incident.latitude;
        requestBody['longitude'] = incident.longitude;
      }

      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(requestBody),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 409) {
        final serverData = data['incident'];
        if (serverData != null) {
          final serverIncident = SosIncidentModel.fromJson(serverData);
          SosSmsDispatcher().linkIncidents(incident.id, serverIncident.id);
          _activeOfflineIncident = serverIncident;
          LocationUpdateService().start(sosId: serverIncident.id);

          final deviceSms = data['deviceSms'] as Map<String, dynamic>?;
          if (deviceSms != null) {
            SosSmsDispatcher().dispatchDeviceSmsPayload(
              sosId: serverIncident.id,
              deviceSms: deviceSms,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[SOS Service] syncPendingOfflineSos error: $e');
    }
  }

  /// Fetch user's active SOS incident if one exists
  Future<Map<String, dynamic>> getActiveSos() async {
    if (_activeOfflineIncident != null && _activeOfflineIncident!.isActive) {
      return {
        'success': true,
        'active': true,
        'incident': _activeOfflineIncident,
        'notifications': <SosNotificationModel>[],
        'offline': true,
      };
    }

    try {
      final token = await AuthService().getToken();
      if (token == null || token.isEmpty) {
        return {
          'success': false,
          'message': 'Not authenticated. Please log in.',
        };
      }

      final url = Uri.parse('${ApiConfig.baseUrl}/sos/active');
      final response = await http
          .get(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final bool active = data['active'] ?? false;
        final incident = data['incident'] != null
            ? SosIncidentModel.fromJson(data['incident'])
            : null;
        final List rawLogs = data['notifications'] ?? [];
        final notifications = rawLogs
            .map((e) => SosNotificationModel.fromJson(e))
            .toList();

        final deviceSms = data['deviceSms'] as Map<String, dynamic>?;
        if (active && incident != null && deviceSms != null) {
          SosSmsDispatcher().dispatchDeviceSmsPayload(
            sosId: incident.id,
            deviceSms: deviceSms,
          );
        }

        if (incident != null && active) {
          _activeOfflineIncident = incident;
        }

        return {
          'success': true,
          'active': active,
          'incident': incident,
          'notifications': notifications,
          'deviceSms': deviceSms,
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to fetch active SOS status.',
        };
      }
    } on TimeoutException {
      return {'success': false, 'message': 'Request timed out.'};
    } catch (e) {
      return {'success': false, 'message': 'Connection error.'};
    }
  }

  /// Fetch user's SOS incident history
  Future<Map<String, dynamic>> getSosHistory() async {
    try {
      final token = await AuthService().getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Not authenticated.'};
      }

      final url = Uri.parse('${ApiConfig.baseUrl}/sos/history');
      final response = await http
          .get(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 12));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final List rawList = data['incidents'] ?? [];
        final incidents = rawList
            .map((e) => SosIncidentModel.fromJson(e))
            .toList();
        return {'success': true, 'incidents': incidents};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to fetch history.',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error.'};
    }
  }

  /// Resolve an active SOS incident
  Future<Map<String, dynamic>> resolveSos(String incidentId) async {
    final lastLat =
        LocationUpdateService().lastPosition?.latitude ??
        _activeOfflineIncident?.latitude;
    final lastLng =
        LocationUpdateService().lastPosition?.longitude ??
        _activeOfflineIncident?.longitude;
    final resolvedAt = DateTime.now();

    _activeOfflineIncident = null;
    LocationUpdateService().stop();

    final isOfflineIncident = incidentId.startsWith('offline_');
    final resolveMsg = LanguageService().buildLocalizedSosResolvedMessage(
      resolvedAt: resolvedAt,
      latitude: lastLat,
      longitude: lastLng,
    );

    if (isOfflineIncident) {
      final contacts = await EmergencyContactService().getLocalContacts();
      final alertContacts = contacts.where((c) => c.autoAlert).toList();
      final targetContacts = alertContacts.isNotEmpty
          ? alertContacts
          : contacts;

      if (targetContacts.isNotEmpty) {
        try {
          await SosSmsDispatcher().dispatchDirectSms(
            sosId: '${incidentId}_resolved',
            contacts: targetContacts,
            messageBody: resolveMsg,
          );
        } catch (_) {}
      }

      return {
        'success': true,
        'message':
            'SOS resolved. "User is safe" SMS sent to emergency contacts.',
      };
    }

    try {
      final token = await AuthService().getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Not authenticated.'};
      }

      final url = Uri.parse('${ApiConfig.baseUrl}/sos/$incidentId/resolve');
      final response = await http
          .patch(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final incident = SosIncidentModel.fromJson(data['incident']);
        NotificationHistoryService().addNotification(
          id: 'sos_history_${incident.id}',
          title: incident.status == 'CANCELLED'
              ? 'SOS Alert Cancelled'
              : 'SOS Alert Resolved',
          body: incident.status == 'CANCELLED'
              ? 'Emergency alert was cancelled.'
              : 'Marked safe and notified emergency contacts.',
          category: 'sos',
          timestamp:
              incident.resolvedAt ?? incident.cancelledAt ?? DateTime.now(),
          isRead: true,
          metadata: {'incidentId': incident.id, 'status': incident.status},
        );
        final deviceSms = data['deviceSms'] as Map<String, dynamic>?;
        LocationUpdateService().stop();
        SosSmsDispatcher().dispatchDeviceSmsPayload(
          sosId: incident.id,
          deviceSms: deviceSms,
        );
        return {
          'success': true,
          'incident': incident,
          'message': data['message'] ?? 'SOS incident resolved.',
          'deviceSms': deviceSms,
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to resolve SOS incident.',
        };
      }
    } catch (e) {
      // If network fails while resolving online incident, dispatch "User is safe" SMS directly
      final contacts = await EmergencyContactService().getLocalContacts();
      final alertContacts = contacts.where((c) => c.autoAlert).toList();
      final targetContacts = alertContacts.isNotEmpty
          ? alertContacts
          : contacts;

      if (targetContacts.isNotEmpty) {
        try {
          await SosSmsDispatcher().dispatchDirectSms(
            sosId: '${incidentId}_resolved',
            contacts: targetContacts,
            messageBody: resolveMsg,
          );
        } catch (_) {}
      }

      return {
        'success': true,
        'message':
            'SOS resolved offline. "User is safe" SMS sent to emergency contacts.',
      };
    }
  }

  /// Cancel an active SOS incident
  Future<Map<String, dynamic>> cancelSos(String incidentId) async {
    _activeOfflineIncident = null;
    LocationUpdateService().stop();

    if (incidentId.startsWith('offline_')) {
      return {'success': true, 'message': 'SOS incident cancelled.'};
    }

    try {
      final token = await AuthService().getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Not authenticated.'};
      }

      final url = Uri.parse('${ApiConfig.baseUrl}/sos/$incidentId/cancel');
      final response = await http
          .patch(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final incident = SosIncidentModel.fromJson(data['incident']);
        NotificationHistoryService().addNotification(
          id: 'sos_history_${incident.id}',
          title: incident.status == 'CANCELLED'
              ? 'SOS Alert Cancelled'
              : 'SOS Alert Resolved',
          body: incident.status == 'CANCELLED'
              ? 'Emergency alert was cancelled.'
              : 'Marked safe and notified emergency contacts.',
          category: 'sos',
          timestamp:
              incident.resolvedAt ?? incident.cancelledAt ?? DateTime.now(),
          isRead: true,
          metadata: {'incidentId': incident.id, 'status': incident.status},
        );
        return {
          'success': true,
          'incident': incident,
          'message': data['message'] ?? 'SOS incident cancelled.',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to cancel SOS incident.',
        };
      }
    } catch (e) {
      return {'success': true, 'message': 'SOS incident cancelled locally.'};
    }
  }
}
