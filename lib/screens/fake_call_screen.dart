import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/app_localizations.dart';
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
  CallerAvatarPreset(
    label: 'Dad',
    defaultName: 'Dad',
    icon: Icons.person_outline_rounded,
    bgColor: Color(0xFFE8EAF6),
    iconColor: Color(0xFF303F9F),
    subtitle: 'Home',
  ),
  CallerAvatarPreset(
    label: 'Boss',
    defaultName: 'Office / Boss',
    icon: Icons.work_outline_rounded,
    bgColor: Color(0xFFECEFF1),
    iconColor: Color(0xFF37474F),
    subtitle: 'Work',
  ),
  CallerAvatarPreset(
    label: 'Police',
    defaultName: 'Police Department',
    icon: Icons.local_police_outlined,
    bgColor: Color(0xFFE3F2FD),
    iconColor: Color(0xFF1565C0),
    subtitle: 'Emergency Service',
  ),
  CallerAvatarPreset(
    label: 'Doctor',
    defaultName: 'Dr. Sharma',
    icon: Icons.medical_services_outlined,
    bgColor: Color(0xFFE0F2F1),
    iconColor: Color(0xFF00796B),
    subtitle: 'Hospital',
  ),
  CallerAvatarPreset(
    label: 'Friend',
    defaultName: 'Priya (Friend)',
    icon: Icons.favorite_outline_rounded,
    bgColor: Color(0xFFEDE7F6),
    iconColor: Color(0xFF673AB7),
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
  static const Color _primaryContainer = Color(0xFF47253C);
  static const Color _primaryFixed = Color(0xFFFFD8ED);
  static const Color _surface = Color(0xFFFCF8F9);
  static const Color _cardBg = Colors.white;
  static const Color _onSurface = Color(0xFF1B1B1C);
  static const Color _onSurfaceVariant = Color(0xFF4E4449);
  static const Color _outlineVariant = Color(0xFFD1C3CA);
  static const Color _error = Color(0xFFBA1A1A);
  static const Color _success = Color(0xFF2E7D32);

  CallerAvatarPreset selectedPreset = kCallerPresets.first;
  late TextEditingController callerNameController;
  double ringtoneVolume = 1.0;
  bool isPreviewPlaying = false;

  late String _callerName;
  late String _callerSubtitle;

  bool showIncomingOverlay = false;
  bool isCallConnected = false;
  int callDurationSeconds = 0;
  Timer? callDurationTimer;
  Timer? hapticRingerTimer;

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
        : selectedPreset.defaultName;
    _callerSubtitle =
        (widget.initialCallerSubtitle != null &&
            widget.initialCallerSubtitle!.trim().isNotEmpty)
        ? widget.initialCallerSubtitle!.trim()
        : selectedPreset.subtitle;
    callerNameController = TextEditingController(text: _callerName);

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
    callerNameController.dispose();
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
    final enteredName = callerNameController.text.trim();
    if (isPreviewPlaying) {
      await FakeCallAudioService().stopRingtone();
    }
    if (!mounted) return;
    setState(() {
      isPreviewPlaying = false;
      _callerName = enteredName.isNotEmpty
          ? enteredName
          : selectedPreset.defaultName;
      _callerSubtitle = selectedPreset.subtitle;
      showIncomingOverlay = true;
      isCallConnected = false;
      callDurationSeconds = 0;
    });

    _startRingingEffects();
  }

  void _startRingingEffects() {
    FakeCallAudioService().startRingtone(volume: ringtoneVolume);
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

  String _getPresetLabel(CallerAvatarPreset preset, AppLocalizations l10n) {
    switch (preset.label) {
      case 'Mom':
        return l10n.callerMom;
      case 'Dad':
        return l10n.callerDad;
      case 'Boss':
        return l10n.callerBoss;
      case 'Police':
        return l10n.callerPolice;
      case 'Doctor':
        return l10n.callerDoctor;
      case 'Friend':
        return l10n.callerFriendPreset;
      default:
        return preset.label;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (showIncomingOverlay) {
      return _buildIncomingCallScreen();
    }
    return _buildSetupScreen();
  }

  Widget _buildSetupScreen() {
    return Scaffold(
      backgroundColor: _surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              _buildCallerCustomizationCard(),
              const SizedBox(height: 16),
              _buildDelaySelector(),
              const SizedBox(height: 16),
              _buildRingtoneSettingsCard(),
              const SizedBox(height: 24),
              _buildTriggerButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: _primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _primaryFixed,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                '04',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _primaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.phone_callback_rounded, color: _primary, size: 20),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          l10n.translate('fakeCallHeading'),
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: _primary,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.translate('fakeCallSubtitle'),
          style: const TextStyle(
            fontSize: 14,
            color: _onSurfaceVariant,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildCallerCustomizationCard() {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _outlineVariant.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.callerPresets,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: _primary,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: kCallerPresets.map((preset) {
                final isSelected = selectedPreset.label == preset.label;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        selectedPreset = preset;
                        callerNameController.text = preset.defaultName;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? _primaryFixed : _surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? _primary : _outlineVariant,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: preset.bgColor,
                            child: Icon(
                              preset.icon,
                              color: preset.iconColor,
                              size: 14,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _getPresetLabel(preset, l10n),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected ? _primary : _onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: callerNameController,
            decoration: InputDecoration(
              labelText: l10n.callerNameLabel,
              hintText: l10n.callerNameInputHint,
              prefixIcon: Icon(
                selectedPreset.icon,
                color: selectedPreset.iconColor,
              ),
              filled: true,
              fillColor: _surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _primary, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDelaySelector() {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _outlineVariant.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.triggerDelay,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: _primary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: _primaryFixed,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _primary, width: 2),
            ),
            child: Column(
              children: [
                const Icon(Icons.bolt_rounded, size: 20, color: _primary),
                const SizedBox(height: 4),
                Text(
                  l10n.delayNow,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: _primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRingtoneSettingsCard() {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _outlineVariant.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  l10n.ringtoneAndAudio,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: _primary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () async {
                  if (isPreviewPlaying) {
                    await FakeCallAudioService().stopRingtone();
                    if (mounted) setState(() => isPreviewPlaying = false);
                  } else {
                    if (mounted) setState(() => isPreviewPlaying = true);
                    await FakeCallAudioService().startRingtone(
                      volume: ringtoneVolume,
                    );
                  }
                },
                icon: Icon(
                  isPreviewPlaying
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded,
                  size: 18,
                  color: _primary,
                ),
                label: Text(
                  isPreviewPlaying
                      ? l10n.stopRingtonePreview
                      : l10n.previewRingtoneLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: _primaryFixed.withOpacity(0.5),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.ringtoneChannelExplanation,
            style: const TextStyle(
              fontSize: 12,
              color: _onSurfaceVariant,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                ringtoneVolume == 0
                    ? Icons.volume_off_rounded
                    : ringtoneVolume < 0.5
                    ? Icons.volume_down_rounded
                    : Icons.volume_up_rounded,
                color: _primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: _primary,
                    inactiveTrackColor: _outlineVariant,
                    thumbColor: _primary,
                    trackHeight: 4,
                  ),
                  child: Slider(
                    value: ringtoneVolume,
                    min: 0.0,
                    max: 1.0,
                    divisions: 10,
                    label: '${(ringtoneVolume * 100).round()}%',
                    onChanged: (val) {
                      setState(() => ringtoneVolume = val);
                      FakeCallAudioService().setVolume(val);
                    },
                  ),
                ),
              ),
              Text(
                '${(ringtoneVolume * 100).round()}%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: _primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTriggerButton() {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _triggerInstantFakeCall,
        icon: const Icon(
          Icons.ring_volume_rounded,
          color: Colors.white,
          size: 22,
        ),
        label: Text(
          l10n.ringPhoneImmediately,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _primary,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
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
                    color: selectedPreset.bgColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withOpacity(0.35),
                      width: 3,
                    ),
                  ),
                  child: Icon(
                    selectedPreset.icon,
                    size: 56,
                    color: selectedPreset.iconColor,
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
