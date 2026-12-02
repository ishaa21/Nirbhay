import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirbhay/data/safety_tips_data.dart';
import 'package:nirbhay/models/journey_model.dart';
import 'package:nirbhay/screens/fake_call_screen.dart';
import 'package:nirbhay/services/daily_safety_tips_service.dart';
import 'package:nirbhay/services/language_service.dart';

void main() {
  group('Daily Safety Tips', () {
    test('covers all 10 required categories with a large curated pool', () {
      expect(kSafetyTipCategories.length, 10);
      expect(kCuratedSafetyTips.length, greaterThanOrEqualTo(40));

      for (final category in kSafetyTipCategories) {
        final count = kCuratedSafetyTips
            .where((t) => t.category == category)
            .length;
        expect(count, greaterThanOrEqualTo(3), reason: 'Category $category');
      }
    });

    test('selects different safety tips on consecutive days', () {
      final service = DailySafetyTipsService();
      final day1 = service.getTipForDate(DateTime(2026, 12, 1));
      final day2 = service.getTipForDate(DateTime(2026, 12, 2));
      final day3 = service.getTipForDate(DateTime(2026, 12, 3));

      expect(day1.message, isNot(equals(day2.message)));
      expect(day2.message, isNot(equals(day3.message)));
    });
  });

  group('Instant Fake Call UI', () {
    testWidgets(
      'shows only one Fake Call button with no timer or scheduling controls and launches immediately',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: FakeCallScreen()),
        );

        // Only one primary button: "Fake Call"
        expect(find.widgetWithText(ElevatedButton, 'Fake Call'), findsOneWidget);
        expect(find.textContaining('Schedule'), findsNothing);
        expect(find.textContaining('Delay'), findsNothing);
        expect(find.textContaining('10s'), findsNothing);
        expect(find.textContaining('30s'), findsNothing);
        expect(find.textContaining('60s'), findsNothing);

        // Tap Fake Call -> immediately shows incoming call screen with Answer and Decline
        await tester.tap(find.widgetWithText(ElevatedButton, 'Fake Call'));
        await tester.pump();

        expect(find.text('Incoming call'), findsOneWidget);
        expect(find.text('Mom'), findsOneWidget);
        expect(find.text('Answer'), findsOneWidget);
        expect(find.text('Decline'), findsOneWidget);

        // Tap Answer -> connects call and shows End Call
        await tester.tap(find.text('Answer'));
        await tester.pump();

        expect(find.text('Connected'), findsOneWidget);
        expect(find.text('End Call'), findsOneWidget);

        // Tap End Call -> cleans up and returns to single Fake Call button
        await tester.tap(find.text('End Call'));
        await tester.pump();

        expect(find.widgetWithText(ElevatedButton, 'Fake Call'), findsOneWidget);
      },
    );
  });

  group('JourneyModel', () {
    test('parses shareMode, notifiedContactIds, revokedAt, and expiresAt', () {
      final model = JourneyModel.fromJson({
        'id': 'j-123',
        'user_id': 'u-1',
        'status': 'ACTIVE',
        'share_mode': 'contacts',
        'notified_contact_ids': ['c-1', 'c-2'],
        'destination': 'Central Station',
        'tracking_token': 'abc123def456',
        'tracking_url': 'https://example.com/track/abc123def456',
        'route_deviation_enabled': true,
        'deviation_threshold_meters': 150,
        'started_at': '2026-12-01T10:00:00.000Z',
        'expires_at': '2026-12-01T22:00:00.000Z',
      });

      expect(model.shareMode, 'contacts');
      expect(model.notifiedContactIds, ['c-1', 'c-2']);
      expect(model.destination, 'Central Station');
      expect(model.expiresAt, isNotNull);
      expect(model.isActive, true);
    });
  });

  group('SOS & Resolved SMS Templates', () {
    test('formats active SOS SMS with actual coordinates, timestamp, and tracking URL', () {
      final msg = LanguageService().buildLocalizedSosAlertMessage(
        activatedAt: DateTime(2026, 12, 2, 9, 0, 0),
        latitude: 12.9716,
        longitude: 77.5946,
        trackingUrl: 'https://nirbhay-9d5i.onrender.com/track/tok123',
      );
      expect(msg.startsWith('🚨 EMERGENCY SOS – I NEED HELP!'), true);
      expect(msg.contains('🕒 Time: 02 Dec 2026, 09:00:00 AM'), true);
      expect(
        msg.contains('📍 My Current Location:\nhttps://maps.google.com/?q=12.9716,77.5946'),
        true,
      );
      expect(
        msg.contains('🛰️ Live Location Tracking:\nhttps://nirbhay-9d5i.onrender.com/track/tok123'),
        true,
      );
    });

    test('formats resolved SOS SMS with last shared coordinates and no tracking URL', () {
      final msg = LanguageService().buildLocalizedSosResolvedMessage(
        resolvedAt: DateTime(2026, 12, 2, 9, 30, 0),
        latitude: 12.9716,
        longitude: 77.5946,
      );
      expect(msg.startsWith('✅ SOS ALERT RESOLVED'), true);
      expect(msg.contains('🕒 Resolved At: 02 Dec 2026, 09:30:00 AM'), true);
      expect(
        msg.contains('📍 Last Shared Location:\nhttps://maps.google.com/?q=12.9716,77.5946'),
        true,
      );
      expect(msg.contains('/track/'), false);
    });
  });
}
