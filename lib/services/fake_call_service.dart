import 'package:flutter/material.dart';
import '../screens/fake_call_screen.dart';

class FakeCallService {
  static final FakeCallService _instance = FakeCallService._internal();
  factory FakeCallService() => _instance;

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  void Function(String callerName, String callerSubtitle, bool isAccepted)?
      onCallTriggered;
  void Function()? onCallCancelled;

  FakeCallService._internal();

  /// Directs global navigation to the in-app FakeCallScreen.
  void navigateToCallScreen({
    required String callerName,
    required String callerSubtitle,
    required bool autoAccept,
  }) {
    final nav = navigatorKey.currentState;
    if (nav != null) {
      nav.push(
        MaterialPageRoute(
          builder: (_) => FakeCallScreen(
            initialCallerName: callerName,
            initialCallerSubtitle: callerSubtitle,
            autoAccept: autoAccept,
            isFromTrigger: true,
          ),
        ),
      );
    }
  }
}
