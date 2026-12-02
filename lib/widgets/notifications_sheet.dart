import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/notification_history_service.dart';

class NotificationBellButton extends StatelessWidget {
  final Color iconColor;
  final double iconSize;
  final EdgeInsetsGeometry? padding;

  const NotificationBellButton({
    super.key,
    this.iconColor = const Color(0xFF1B1B1C),
    this.iconSize = 24,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: NotificationHistoryService().unreadCountNotifier,
      builder: (context, unreadCount, _) {
        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              tooltip: AppLocalizations.of(context).notifications,
              onPressed: () => NotificationsSheet.show(context),
              icon: Icon(
                Icons.notifications_outlined,
                size: iconSize,
                color: iconColor,
              ),
              padding: padding ?? EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            if (unreadCount > 0)
              Positioned(
                top: 2,
                right: 2,
                child: IgnorePointer(
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: const Color(0xFFBA1A1A),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class NotificationsSheet extends StatefulWidget {
  const NotificationsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NotificationsSheet(),
    );
  }

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  static const Color _primary = Color(0xFF301427);
  bool _isSyncing = true;

  @override
  void initState() {
    super.initState();
    _syncNotifications();
  }

  Future<void> _syncNotifications() async {
    try {
      await NotificationHistoryService().refreshFromBackend();
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  String _formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24 && local.day == now.day) {
      return '${diff.inHours}h ago';
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minuteStr = local.minute.toString().padLeft(2, '0');
    final amPm = local.hour >= 12 ? 'PM' : 'AM';
    return '${months[local.month - 1]} ${local.day}, $hour12:$minuteStr $amPm';
  }

  ({IconData icon, Color color, String label}) _styleForCategory(
    String category,
  ) {
    switch (category) {
      case 'sos':
        return (
          icon: Icons.warning_rounded,
          color: const Color(0xFFBA1A1A),
          label: 'SOS Alert',
        );
      case 'route_alert':
        return (
          icon: Icons.shield_outlined,
          color: const Color(0xFFD97706),
          label: 'Route Alert',
        );
      case 'safety_tip':
        return (
          icon: Icons.lightbulb_outline_rounded,
          color: const Color(0xFF7C3AED),
          label: 'Safety Tip',
        );
      case 'journey':
        return (
          icon: Icons.route_rounded,
          color: const Color(0xFF0284C7),
          label: 'Journey',
        );
      case 'timer':
        return (
          icon: Icons.timer_outlined,
          color: const Color(0xFF0D9488),
          label: 'Safety Timer',
        );
      default:
        return (
          icon: Icons.notifications_outlined,
          color: _primary,
          label: 'Notification',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E111C) : Colors.white;
    final cardBg = isDark ? const Color(0xFF2B1828) : const Color(0xFFFCF8F9);
    final unreadCardBg = isDark
        ? const Color(0xFF381E34)
        : const Color(0xFFF9EDF3);
    final textPrimary = isDark
        ? const Color(0xFFF5EBF2)
        : const Color(0xFF1B1B1C);
    final textSecondary = isDark
        ? const Color(0xFFB0A2AA)
        : const Color(0xFF4E4449);
    final borderCol = isDark
        ? const Color(0x33FFFFFF)
        : const Color(0x1A301427);
    final accentTitle = isDark ? const Color(0xFFFFD8ED) : _primary;

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: textSecondary.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      color: accentTitle,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).notifications,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: accentTitle,
                        ),
                      ),
                    ),
                    ValueListenableBuilder<List<AppNotificationItem>>(
                      valueListenable:
                          NotificationHistoryService().notificationsNotifier,
                      builder: (context, items, _) {
                        if (items.isEmpty) return const SizedBox.shrink();
                        final hasUnread = items.any((i) => !i.isRead);
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasUnread)
                              TextButton(
                                onPressed: () => NotificationHistoryService()
                                    .markAllAsRead(),
                                child: Text(
                                  'Mark read',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: accentTitle,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            TextButton(
                              onPressed: () =>
                                  NotificationHistoryService().clearAll(),
                              child: Text(
                                'Clear',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, color: textSecondary),
                    ),
                  ],
                ),
              ),
              if (_isSyncing)
                LinearProgressIndicator(
                  minHeight: 2,
                  color: accentTitle,
                  backgroundColor: borderCol,
                )
              else
                Divider(height: 1, color: borderCol),
              Expanded(
                child: ValueListenableBuilder<List<AppNotificationItem>>(
                  valueListenable:
                      NotificationHistoryService().notificationsNotifier,
                  builder: (context, items, _) {
                    if (items.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: accentTitle.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.notifications_none_rounded,
                                  size: 32,
                                  color: accentTitle,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No previous notifications',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'SOS alerts, route safety warnings, journey updates, and daily tips will appear here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final style = _styleForCategory(item.category);
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            if (!item.isRead) {
                              NotificationHistoryService().markAsRead(item.id);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: item.isRead ? cardBg : unreadCardBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: item.isRead
                                    ? borderCol
                                    : style.color.withOpacity(0.35),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: style.color.withOpacity(0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    style.icon,
                                    color: style.color,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: style.color.withOpacity(
                                                0.12,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              style.label,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: style.color,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            _formatTimestamp(item.timestamp),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: textSecondary,
                                            ),
                                          ),
                                          if (!item.isRead) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(
                                                color: style.color,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.title,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: item.isRead
                                              ? FontWeight.w600
                                              : FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        item.body,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: textSecondary,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
