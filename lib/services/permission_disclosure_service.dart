import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../models/emergency_contact_model.dart';
import 'device_sms_service.dart';

/// Provides clear, staged user disclosures before requesting sensitive runtime
/// permissions (foreground location, background location, SEND_SMS, notifications).
class PermissionDisclosureService {
  static final PermissionDisclosureService _instance =
      PermissionDisclosureService._internal();
  factory PermissionDisclosureService() => _instance;
  PermissionDisclosureService._internal();

  /// Stage 1: Request foreground location with clear explanation if not granted.
  /// Stage 2: If [requireBackgroundForSession] is true and only foreground ("while in use")
  /// is granted, show a prominent disclosure explaining why background location is
  /// needed for screen-locked/minimized tracking and offer to open App Settings.
  Future<LocationPermission> ensureLocationWithDisclosure(
    BuildContext context, {
    bool requireBackgroundForSession = false,
  }) async {
    var perm = await Geolocator.checkPermission();

    if (perm == LocationPermission.denied) {
      if (!context.mounted) return perm;
      final proceed = await _showDisclosureDialog(
        context,
        title: 'Location Permission Needed',
        message:
            'Nirbhay uses your precise location to show your position on the map, find nearby safe places, and share your live coordinates during SOS or Share Journey sessions.',
        confirmLabel: 'Continue',
      );
      if (!proceed) return perm;
      perm = await Geolocator.requestPermission();
    }

    if (perm == LocationPermission.deniedForever) {
      if (!context.mounted) return perm;
      final openSettings = await _showDisclosureDialog(
        context,
        title: 'Location Permission Disabled',
        message:
            'Location permission is permanently denied. Please enable Location in App Settings to use live tracking or SOS location.',
        confirmLabel: 'Open Settings',
      );
      if (openSettings) {
        await Geolocator.openAppSettings();
      }
      return perm;
    }

    if (requireBackgroundForSession && perm == LocationPermission.whileInUse) {
      if (!context.mounted) return perm;
      final openSettings = await _showDisclosureDialog(
        context,
        title: 'Allow Background Location?',
        message:
            'To keep Live Journey Sharing and SOS tracking active when you minimize the app or lock your screen, select "Allow all the time" for Location in App Settings. You can still continue with foreground-only tracking.',
        confirmLabel: 'Open Settings',
        cancelLabel: 'Foreground Only',
      );
      if (openSettings) {
        await Geolocator.openAppSettings();
        perm = await Geolocator.checkPermission();
      }
    }

    return perm;
  }

  /// Explicit SEND_SMS pre-request disclosure showing recipients and message purpose.
  Future<bool> ensureSendSmsWithDisclosure(
    BuildContext context, {
    required List<EmergencyContactModel> recipients,
    required String actionDescription,
  }) async {
    final smsService = DeviceSmsService();
    if (!smsService.isAndroid) return false;

    final caps = await smsService.checkCapabilities();
    if (caps['hasSendSmsPermission'] == true) {
      return true;
    }

    if (!context.mounted) return false;
    final recipientSummary = recipients
        .map((c) => '• ${c.name} (${c.phone})')
        .join('\n');

    final proceed = await _showDisclosureDialog(
      context,
      title: 'SMS Permission Required',
      message:
          'Nirbhay needs permission to send an SMS from your SIM for:\n$actionDescription\n\nRecipients:\n$recipientSummary\n\nNirbhay never reads your inbox or incoming SMS messages.',
      confirmLabel: 'Allow SMS',
    );
    if (!proceed) return false;

    return await smsService.requestSendPermission();
  }

  Future<bool> _showDisclosureDialog(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = 'Not Now',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: const TextStyle(
            color: Color(0xFF301427),
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(cancelLabel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF301427),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result == true;
  }
}
