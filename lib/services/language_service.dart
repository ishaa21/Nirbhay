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
    final hasCoords = latitude != null && longitude != null;
    final mapsUrl = hasCoords
        ? 'https://maps.google.com/?q=$latitude,$longitude'
        : null;

    String currentLocation;
    if (address != null && address.trim().isNotEmpty) {
      currentLocation = address.trim();
    } else if (mapsUrl != null) {
      currentLocation = mapsUrl;
    } else {
      currentLocation = 'Location unavailable';
    }

    String liveLocation;
    if (trackingUrl != null && trackingUrl.trim().isNotEmpty) {
      liveLocation = trackingUrl.trim();
    } else if (mapsUrl != null) {
      liveLocation = mapsUrl;
    } else {
      liveLocation = 'Location unavailable';
    }

    return '''Hey, I need your help. I've triggered an SOS alert through NIRBHAY. I might be in an unsafe situation.

Please check on me as soon as you can.

📍 My current location: $currentLocation
🗺️ Track my live location: $liveLocation

Please don't ignore this message. I may need you. ❤️''';
  }

  /// Build localized SOS Resolved SMS message
  String buildLocalizedSosResolvedMessage({String? targetLanguageCode}) {
    return '''Hey! Just letting you know that I'm safe now. The SOS alert I sent earlier has been resolved.

Thank you for being there for me. I really appreciate you checking in. ❤️

Take care!''';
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
