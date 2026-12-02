import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/app_language.dart';
import 'auth_service.dart';

class LanguageService {
  static final LanguageService _instance = LanguageService._internal();
  factory LanguageService() => _instance;
  LanguageService._internal();

  static const String storageKey = 'nirbhay_app_language';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  String _currentLanguageCode = 'en';

  /// ValueNotifier to trigger instant reactive UI rebuilds across the whole app
  final ValueNotifier<Locale> localeNotifier = ValueNotifier<Locale>(
    const Locale('en', ''),
  );

  String get currentLanguageCode => _currentLanguageCode;
  Locale get currentLocale => Locale(_currentLanguageCode, '');
  AppLanguage get currentLanguage => AppLanguage.fromCode(_currentLanguageCode);

  /// Initialize language from persistent local storage
  Future<void> init() async {
    try {
      final savedCode = await _storage.read(key: storageKey);
      if (savedCode != null && savedCode.isNotEmpty) {
        final code = savedCode.toLowerCase().trim();
        if (['en', 'hi', 'gu'].contains(code)) {
          _currentLanguageCode = code;
          localeNotifier.value = Locale(code, '');
          debugPrint('[LanguageService] Loaded persisted language: $code');
          try {
            const MethodChannel(
              'com.ishaa21.nirbhay/shake_sos',
            ).invokeMethod('setLanguage', {'languageCode': code});
          } catch (_) {}
          return;
        }
      }
    } catch (e) {
      debugPrint('[LanguageService] Error loading language from storage: $e');
    }
    _currentLanguageCode = 'en';
    localeNotifier.value = const Locale('en', '');
  }

  /// Change active language instantly without app restart
  Future<void> setLanguage(String languageCode) async {
    final code = languageCode.toLowerCase().trim();
    if (!['en', 'hi', 'gu'].contains(code)) return;

    _currentLanguageCode = code;
    localeNotifier.value = Locale(code, '');

    // Persist locally for offline availability
    try {
      await _storage.write(key: storageKey, value: code);
    } catch (e) {
      debugPrint('[LanguageService] Failed to persist language locally: $e');
    }

    // Sync to Android native layer for notifications & background services
    try {
      const MethodChannel(
        'com.ishaa21.nirbhay/shake_sos',
      ).invokeMethod('setLanguage', {'languageCode': code});
    } catch (_) {}

    // Sync to backend if authenticated
    try {
      final token = await AuthService().getToken();
      if (token != null && token.isNotEmpty) {
        AuthService().updateProfile(preferredLanguage: code).ignore();
      }
    } catch (_) {}
  }

  // --- Localized Emergency SMS Templates ---

  String _formatDateTimeForSms(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final day = local.day.toString().padLeft(2, '0');
    final mon = months[local.month - 1];
    final year = local.year;
    final hour24 = local.hour;
    final hour12 = (hour24 % 12 == 0 ? 12 : hour24 % 12).toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    final sec = local.second.toString().padLeft(2, '0');
    final ampm = hour24 >= 12 ? 'PM' : 'AM';
    return '$day $mon $year, $hour12:$min:$sec $ampm';
  }

  /// Build localized SOS SMS Alert message
  String buildLocalizedSosAlertMessage({
    required DateTime activatedAt,
    double? latitude,
    double? longitude,
    bool isLastKnown = false,
    DateTime? locationTimestamp,
    String? trackingUrl,
    String? address,
    String? targetLanguageCode,
  }) {
    final timeStr = _formatDateTimeForSms(activatedAt);
    final hasCoords = latitude != null && longitude != null;
    final currentLocation = hasCoords
        ? 'https://maps.google.com/?q=$latitude,$longitude'
        : 'Location unavailable';
    final liveTracking = (trackingUrl != null && trackingUrl.trim().isNotEmpty)
        ? trackingUrl.trim()
        : 'Live tracking unavailable';

    return '''🚨 EMERGENCY SOS – I NEED HELP!

I have activated an SOS alert through NIRBHAY. I'm in an emergency situation and may need immediate assistance.

🕒 Time: $timeStr

📍 My Current Location:
$currentLocation

🛰️ Live Location Tracking:
$liveTracking

Please check my location and contact me as soon as possible. If I cannot respond, please arrange help immediately.''';
  }

  /// Build localized SOS Resolved SMS message
  String buildLocalizedSosResolvedMessage({
    DateTime? resolvedAt,
    double? latitude,
    double? longitude,
    String? targetLanguageCode,
  }) {
    final timeStr = _formatDateTimeForSms(resolvedAt ?? DateTime.now());
    final hasCoords = latitude != null && longitude != null;
    final lastLocation = hasCoords
        ? 'https://maps.google.com/?q=$latitude,$longitude'
        : 'Location unavailable';

    return '''✅ SOS ALERT RESOLVED

My emergency alert has been marked as resolved through NIRBHAY. I am safe now, and immediate assistance is no longer required.

🕒 Resolved At: $timeStr

📍 Last Shared Location:
$lastLocation

Thank you for checking on me and being there when I needed help. ❤️

No further emergency response is required for this alert.''';
  }

  /// Build localized Safety Timer Expired SMS message
  String buildLocalizedSafetyTimerExpiredMessage({
    double? latitude,
    double? longitude,
    String? targetLanguageCode,
  }) {
    final lang = (targetLanguageCode ?? _currentLanguageCode).toLowerCase();
    String locPart = '';
    if (latitude != null && longitude != null) {
      locPart = ' https://maps.google.com/?q=$latitude,$longitude';
    }

    switch (lang) {
      case 'hi':
        return 'सुरक्षा अलर्ट: Nirbhay सेफ्टी टाइमर समाप्त हो गया है और उपयोगकर्ता ने पुष्टि नहीं की है।$locPart कृपया तुरंत उनकी सुरक्षा की पुष्टि करें।';
      case 'gu':
        return 'સુરક્ષા ચેતવણી: Nirbhay સેફ્ટી ટાઈમર સમાપ્ત થઈ ગયું છે અને વપરાશકર્તાએ પુષ્ટિ કરી નથી.$locPart કૃપા કરીને તરત જ તેમની સુરક્ષા ચકાસો.';
      case 'en':
      default:
        return 'SAFETY ALERT: Nirbhay Safety Timer expired without user check-in.$locPart Please verify their safety immediately.';
    }
  }

  /// Build localized Journey Started SMS message
  String buildLocalizedJourneyStartedMessage({
    required String destination,
    String? trackingUrl,
    String? targetLanguageCode,
  }) {
    final lang = (targetLanguageCode ?? _currentLanguageCode).toLowerCase();
    final trackStr = (trackingUrl != null && trackingUrl.isNotEmpty)
        ? ' $trackingUrl'
        : '';

    switch (lang) {
      case 'hi':
        return 'सुरक्षित यात्रा: $destination के लिए यात्रा शुरू हुई। लाइव ट्रैक करें:$trackStr';
      case 'gu':
        return 'સુરક્ષિત મુસાફરી: $destination તરફ મુસાફરી શરૂ થઈ. લાઇવ ટ્રેક કરો:$trackStr';
      case 'en':
      default:
        return 'SAFE JOURNEY: Journey started to $destination. Track live:$trackStr';
    }
  }

  /// Build localized Journey Ended SMS message
  String buildLocalizedJourneyEndedMessage({String? targetLanguageCode}) {
    final lang = (targetLanguageCode ?? _currentLanguageCode).toLowerCase();
    switch (lang) {
      case 'hi':
        return 'सुरक्षित यात्रा: उपयोगकर्ता सुरक्षित रूप से अपने गंतव्य पर पहुँच गया है।';
      case 'gu':
        return 'સુરક્ષિત મુસાફરી: વપરાશકર્તા સુરક્ષિત રીતે ગંતવ્ય પર પહોંચી ગયો છે.';
      case 'en':
      default:
        return 'SAFE JOURNEY: User has arrived safely at destination.';
    }
  }
}
