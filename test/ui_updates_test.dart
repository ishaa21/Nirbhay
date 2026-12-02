import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nirbhay/l10n/app_localizations.dart';
import 'package:nirbhay/screens/dashboard_screen.dart';
import 'package:nirbhay/screens/profile_screen.dart';
import 'package:nirbhay/screens/signin_screen.dart';
import 'package:nirbhay/services/notification_history_service.dart';
import 'package:nirbhay/widgets/notifications_sheet.dart';

Widget _wrapWithLocalizations(Widget child) {
  return MaterialApp(
    locale: const Locale('en', ''),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    const secureStorageChannel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async {
          return null;
        });
  });
  testWidgets('SignInScreen renders proper "Don\'t" without backslashes', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_wrapWithLocalizations(const SignInScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining("Don't have an account?"), findsOneWidget);
    expect(find.textContaining(r"Don\'t"), findsNothing);
    expect(find.textContaining(r"Don\\\'t"), findsNothing);
  });

  testWidgets('DashboardScreen greeting has only one comma after greeting', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_wrapWithLocalizations(const DashboardScreen()));
    await tester.pump();

    expect(find.textContaining(',,'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data ?? '').contains('Good ') &&
            (w.data ?? '').contains(',') &&
            !(w.data ?? '').contains(',,'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'NotificationBellButton opens sheet showing previous notifications',
    (WidgetTester tester) async {
      await tester.runAsync(() async {
        await NotificationHistoryService().clearAll();
        await NotificationHistoryService().addNotification(
          id: 'test_notif_1',
          title: 'SOS Alert Resolved',
          body: 'Marked safe and notified emergency contacts.',
          category: 'sos',
        );
      });

      await tester.pumpWidget(
        _wrapWithLocalizations(
          const Scaffold(body: Center(child: NotificationBellButton())),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('SOS Alert Resolved'), findsOneWidget);
      expect(
        find.text('Marked safe and notified emergency contacts.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'ProfileScreen removes safety score and provides editable avatar & personal info',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        _wrapWithLocalizations(const Scaffold(body: ProfileScreen())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Safety score removed
      expect(find.textContaining('Safety Score'), findsNothing);
      expect(find.textContaining('98/100'), findsNothing);

      // Editable profile picture badge present and opens sheet
      expect(find.byIcon(Icons.camera_alt_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.camera_alt_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Edit Profile Picture'), findsOneWidget);
      expect(find.text('Choose Avatar Theme'), findsOneWidget);

      // Close photo sheet
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Personal Info opens editable form sheet
      await tester.tap(find.text('Personal Info'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Save Changes'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(3));
    },
  );
}
