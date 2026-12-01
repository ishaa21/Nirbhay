import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/fake_call_audio_service.dart';
import '../services/fake_call_service.dart';

class CallerAvatarPreset {
  final String label;
  final String defaultName;
  final IconData icon;
  final Color bgColor;
  final Color iconColor;
  final String subtitle;

  const CallerAvatarPreset({
    required this.label,
    required this.defaultName,
    required this.icon,
    required this.bgColor,
    required this.iconColor,
    required this.subtitle,
  });
}

const List<CallerAvatarPreset> kCallerPresets = [
  CallerAvatarPreset(
    label: 'Mom',
    defaultName: 'Mom',
    icon: Icons.person_rounded,
    bgColor: Color(0xFFFCE4EC),
    iconColor: Color(0xFFC2185B),
    subtitle: 'Mobile',
  ),
];

class FakeCallScreen extends StatefulWidget {
  final String? initialCallerName;
  final String? initialCallerSubtitle;
  final bool autoAccept;
  final bool isFromTrigger;

  const FakeCallScreen({
    super.key,
    this.initialCallerName,
    this.initialCallerSubtitle,
    this.autoAccept = false,
    this.isFromTrigger = false,
  });

  @override
  State<FakeCallScreen> createState() => FakeCallScreenState();
}

class FakeCallScreenState extends State<FakeCallScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const Color _primary = Color(0xFF301427);
  static const Color _surface = Color(0xFFFCF8F9);
  static const Color _onSurface = Color(0xFF1B1B1C);
  static const Color _onSurfaceVariant = Color(0xFF4E4449);
  static const Color _error = Color(0xFFBA1A1A);
  static const Color _success = Color(0xFF2E7D32);

  late String _callerName;
  late String _callerSubtitle;

  bool showIncomingOverlay = false;
  bool isCallConnected = false;
  int callDurationSeconds = 0;
  Timer? callDurationTimer;
  Timer? hapticRingerTimer;
  bool _fullScreenFallbackNotice = false;

  late AnimationController pulseController;
  late Animation<double> pulseAnim;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _callerName =
        (widget.initialCallerName != null &&
            widget.initialCallerName!.trim().isNotEmpty)
        ? widget.initialCallerName!.trim()
        : 'Mom';
    _callerSubtitle =
        (widget.initialCallerSubtitle != null &&
            widget.initialCallerSubtitle!.trim().isNotEmpty)
        ? widget.initialCallerSubtitle!.trim()
        : 'Mobile';

    pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    pulseAnim = Tween<double>(begin: 0.94, end: 1.08).animate(
      CurvedAnimation(parent: pulseController, curve: Curves.easeInOut),
    );

    FakeCallService().onCallTriggered = (name, subtitle, isAccepted) {
      if (!mounted) return;
      setState(() {
        _callerName = name;
        _callerSubtitle = subtitle;
        showIncomingOverlay = true;
      });
      if (isAccepted) {
        _answerCall();
      } else {
        _startRingingEffects();
      }
    };

    FakeCallService().onCallCancelled = () {
      if (!mounted) return;
      _endOrDeclineCall();
    };

    if (widget.isFromTrigger) {
      showIncomingOverlay = true;
      if (widget.autoAccept) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _answerCall();
        });
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _startRingingEffects();
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopAllAudioAndTimers();
    pulseController.dispose();
    if (FakeCallService().onCallTriggered != null) {
      FakeCallService().onCallTriggered = null;
    }
    if (FakeCallService().onCallCancelled != null) {
      FakeCallService().onCallCancelled = null;
    }
    super.dispose();
  }

  Future<void> _triggerInstantFakeCall() async {
    setState(() {
      showIncomingOverlay = true;
      isCallConnected = false;
      callDurationSeconds = 0;
      _fullScreenFallbackNotice = false;
    });

    _startRingingEffects();

    final nativeRes = await FakeCallService().triggerInstantFakeCall(
      callerName: _callerName,
      callerSubtitle: _callerSubtitle,
      avatarIndex: 0,
    );
    if (!mounted) return;

    if (nativeRes['fullScreenIntentAllowed'] == false) {
      setState(() => _fullScreenFallbackNotice = true);
    }
  }

  void _startRingingEffects() {
    FakeCallAudioService().startRingtone(volume: 0.85);
    hapticRingerTimer?.cancel();
    HapticFeedback.heavyImpact();
    hapticRingerTimer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
      if (mounted && showIncomingOverlay && !isCallConnected) {
        HapticFeedback.heavyImpact();
      }
    });
  }

  void _answerCall() {
    _stopRingingOnly();
    setState(() {
      isCallConnected = true;
      callDurationSeconds = 0;
    });
    callDurationTimer?.cancel();
    callDurationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => callDurationSeconds++);
      }
    });
  }

  Future<void> _endOrDeclineCall() async {
    _stopAllAudioAndTimers();
    await FakeCallService().stopRingtone();
    await FakeCallService().cancelScheduledFakeCall();
    if (!mounted) return;
    setState(() {
      showIncomingOverlay = false;
      isCallConnected = false;
      callDurationSeconds = 0;
    });
  }

  void _stopRingingOnly() {
    hapticRingerTimer?.cancel();
    hapticRingerTimer = null;
    FakeCallAudioService().stopRingtone();
    FakeCallService().stopRingtone();
  }

  void _stopAllAudioAndTimers() {
    callDurationTimer?.cancel();
    callDurationTimer = null;
    hapticRingerTimer?.cancel();
    hapticRingerTimer = null;
    FakeCallAudioService().stopRingtone();
  }

  String _formatDuration(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    if (showIncomingOverlay) {
      return _buildIncomingCallScreen();
    }
    return _buildInstantLaunchScreen();
  }

  Widget _buildInstantLaunchScreen() {
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Fake Call',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: _primary,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFD8ED),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.call_rounded,
                    size: 46,
                    color: _primary,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Instant Fake Call',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: _primary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tap below to immediately receive a simulated incoming call.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: _onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 2,
                    ),
                    onPressed: _triggerInstantFakeCall,
                    icon: const Icon(Icons.phone_in_talk_rounded, size: 22),
                    label: const Text(
                      'Fake Call',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIncomingCallScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFF140B12),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            children: [
              if (_fullScreenFallbackNotice)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade400),
                  ),
                  child: const Text(
                    'Full-screen lock-screen permission is disabled; a fallback notification is shown when the screen is locked.',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                isCallConnected ? 'Connected' : 'Incoming call',
                style: TextStyle(
                  fontSize: 15,
                  color: isCallConnected
                      ? Colors.greenAccent.shade200
                      : Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 28),
              ScaleTransition(
                scale: isCallConnected
                    ? const AlwaysStoppedAnimation(1.0)
                    : pulseAnim,
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCE4EC),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withOpacity(0.35),
                      width: 3,
                    ),
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    size: 56,
                    color: Color(0xFFC2185B),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                _callerName,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isCallConnected
                    ? _formatDuration(callDurationSeconds)
                    : _callerSubtitle,
                style: TextStyle(
                  fontSize: 16,
                  color: isCallConnected
                      ? Colors.greenAccent.shade200
                      : Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              if (!isCallConnected)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildCallActionButton(
                      icon: Icons.call_end_rounded,
                      label: 'Decline',
                      color: _error,
                      onTap: _endOrDeclineCall,
                    ),
                    _buildCallActionButton(
                      icon: Icons.call_rounded,
                      label: 'Answer',
                      color: _success,
                      onTap: _answerCall,
                    ),
                  ],
                )
              else
                Center(
                  child: _buildCallActionButton(
                    icon: Icons.call_end_rounded,
                    label: 'End Call',
                    color: _error,
                    onTap: _endOrDeclineCall,
                  ),
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCallActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white, size: 32),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
