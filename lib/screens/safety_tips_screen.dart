import 'package:flutter/material.dart';
import '../data/safety_tips_data.dart';
import '../l10n/app_localizations.dart';
import '../services/daily_safety_tips_service.dart';
import '../services/shake_sos_service.dart';

class SafetyTipsScreen extends StatefulWidget {
  const SafetyTipsScreen({super.key});

  @override
  State<SafetyTipsScreen> createState() => _SafetyTipsScreenState();
}

class _SafetyTipsScreenState extends State<SafetyTipsScreen> {
  static const Color _primary = Color(0xFF301427);
  static const Color _surface = Color(0xFFFCF8F9);
  static const Color _cardBg = Colors.white;
  static const Color _secondaryContainer = Color(0xFFF2D9E4);
  static const Color _onSurface = Color(0xFF1B1B1C);
  static const Color _onSurfaceVariant = Color(0xFF4E4449);

  final DailySafetyTipsService _tipsService = DailySafetyTipsService();
  late bool _notificationsEnabled;
  late TimeOfDay _notificationTime;

  @override
  void initState() {
    super.initState();
    _notificationsEnabled = _tipsService.isEnabled;
    _notificationTime = _tipsService.notificationTime;
    _tipsService.init().then((_) {
      if (mounted) {
        setState(() {
          _notificationsEnabled = _tipsService.isEnabled;
          _notificationTime = _tipsService.notificationTime;
        });
      }
    });
  }

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'Personal safety':
        return Icons.shield_outlined;
      case 'Travel safety':
        return Icons.local_taxi_outlined;
      case 'Public transport safety':
        return Icons.subway_outlined;
      case 'Digital and online safety':
        return Icons.phonelink_lock_outlined;
      case 'Emergency preparedness':
        return Icons.battery_charging_full_outlined;
      case 'Night-time safety':
        return Icons.nightlight_outlined;
      case 'Stranger awareness':
        return Icons.visibility_outlined;
      case 'Location-sharing safety':
        return Icons.share_location_outlined;
      case 'Self-protection awareness':
        return Icons.campaign_outlined;
      case 'Emergency contact preparedness':
        return Icons.contact_phone_outlined;
      default:
        return Icons.lightbulb_outline;
    }
  }

  Future<void> _pickNotificationTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _notificationTime,
    );
    if (picked == null || !mounted) return;
    setState(() => _notificationTime = picked);
    await _tipsService.setNotificationTime(picked.hour, picked.minute);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Daily safety tip scheduled for ${picked.format(context)}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nirbhay',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _primary,
              ),
            ),
            Text(
              l10n.safetyTips,
              style: TextStyle(
                fontSize: 12,
                color: _onSurfaceVariant,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _primary,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.lightbulb_outline,
                          color: Color(0xFFFFD8ED),
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.empowermentPrecautions,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.empowermentPrecautionsSub,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFFE7BAD3),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Daily Safety Tip Notification Settings Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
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
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: _secondaryContainer,
                          child: const Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                            color: _primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Daily Safety Notifications',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: _primary,
                            ),
                          ),
                        ),
                        Switch(
                          value: _notificationsEnabled,
                          activeColor: _primary,
                          onChanged: (val) async {
                            if (val) {
                              await ShakeSosService()
                                  .requestNotificationPermission();
                            }
                            if (!mounted) return;
                            setState(() => _notificationsEnabled = val);
                            await _tipsService.setEnabled(val);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Receive one short, practical safety tip offline every day.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: _onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: _notificationsEnabled ? _pickNotificationTime : null,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Notification Time',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _onSurface,
                              ),
                            ),
                            Text(
                              _notificationTime.format(context),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: _notificationsEnabled
                                    ? _primary
                                    : _onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _secondaryContainer.withOpacity(0.45),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Today's Tip • ${_tipsService.getTipForDate(DateTime.now()).category}",
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: _primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _tipsService.getTipForDate(DateTime.now()).message,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: _onSurface,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Categories
              Text(
                l10n.safetyTips,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _primary,
                ),
              ),
              const SizedBox(height: 12),

              for (final category in kSafetyTipCategories) ...[
                _buildTipCategory(
                  title: category,
                  icon: _iconForCategory(category),
                  tips: kCuratedSafetyTips
                      .where((t) => t.category == category)
                      .map((t) => t.message)
                      .toList(),
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTipCategory({
    required String title,
    required IconData icon,
    required List<String> tips,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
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
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: _secondaryContainer,
                child: Icon(icon, size: 18, color: _primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: _primary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            children: tips.map((tip) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 16,
                      color: _primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tip,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: _onSurface,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
