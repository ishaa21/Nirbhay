import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/shake_sos_service.dart';
import '../services/proactive_route_alert_service.dart';
import 'signin_screen.dart';
import '../services/language_service.dart';
import '../services/theme_service.dart';
import '../l10n/app_localizations.dart';
import 'language_selection_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  // ── Color tokens matching design spec ─────────────────────────────
  static const Color _primary = Color(0xFF301427);
  static const Color _surface = Color(0xFFFCF8F9);
  static const Color _cardBg = Color(0xFFFFFFFF);
  static const Color _secondaryContainer = Color(0xFFF2D9E4);
  static const Color _onSecondaryContainer = Color(0xFF705D67);
  static const Color _onSurface = Color(0xFF1B1B1C);
  static const Color _onSurfaceVariant = Color(0xFF4E4449);
  static const Color _outline = Color(0xFF807479);
  static const Color _outlineVariant = Color(0xFFD1C3C9);
  static const Color _cardBorder = Color(0x1A301427); // 10% Old Burgundy

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bgDynamic => _isDark ? const Color(0xFF130912) : _surface;
  Color get _cardBgDynamic => _isDark ? const Color(0xFF221320) : _cardBg;
  Color get _cardBorderDynamic =>
      _isDark ? const Color(0x33FFFFFF) : _cardBorder;
  Color get _textPrimaryDynamic =>
      _isDark ? const Color(0xFFF5EBF2) : _onSurface;
  Color get _textSecondaryDynamic =>
      _isDark ? const Color(0xFFB0A2AA) : _onSurfaceVariant;
  Color get _headerTitleDynamic => _isDark ? const Color(0xFFFFD8ED) : _primary;

  late AnimationController _badgeAnimController;
  late Animation<double> _badgeScaleAnim;

  UserModel? _userProfile;

  @override
  void initState() {
    super.initState();
    _badgeAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _badgeScaleAnim = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _badgeAnimController, curve: Curves.elasticOut),
    );
    _badgeAnimController.forward();

    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user =
        await AuthService().getCurrentUser() ??
        await AuthService().getProfile();
    if (mounted) {
      setState(() {
        _userProfile = user;
      });
    }
  }

  @override
  void dispose() {
    _badgeAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _bgDynamic,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 672), // max-w-2xl
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Profile Header Card ─────────────────────────────
                _buildProfileHeaderCard(),
                const SizedBox(height: 24),

                // ── Menu Sections ───────────────────────────────────
                _buildAccountAndSecuritySection(),
                const SizedBox(height: 16),
                _buildPreferencesSection(),
                const SizedBox(height: 32),

                // ── Logout Button & Version Info ────────────────────
                _buildLogoutSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getInitials() {
    final name = _userProfile?.fullName.trim();
    if (name == null || name.isEmpty) return 'NB';
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  // ─────────────────────────────────────────────────────────────────
  //  Profile Header Card
  // ─────────────────────────────────────────────────────────────────
  Widget _buildProfileHeaderCard() {
    const avatarUrl =
        'https://lh3.googleusercontent.com/aida-public/AB6AXuC1gTtHcDK78C3-ZZgaE7SN70-WJ1jkIXBzT4jT5Wlpl7EhAPzzTvin9YBJdc9cfk0sQxTaNPcuPMq5fFogJG-WeZbDk-WIq9xhoBOWgju5RUikE1_Ho4RyqtMv6rQI2A58Z0UXytrlcWt3y0cxTHOsCWVa_OFfbeuiXSAmkarlwGIzOkB1qDELJK_aJJniSSZl4pYxsKS8hW4iySp6DxE72Wq-qMBzg-XrzGQKybXousMRhYRQGHIyfrYeBKDFrwoqpKoPK05ULtpA';

    return Container(
      decoration: BoxDecoration(
        color: _cardBgDynamic,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorderDynamic),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          // Avatar with badge
          Stack(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _secondaryContainer, width: 4),
                ),
                child: ClipOval(
                  child: Image.network(
                    avatarUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: _secondaryContainer,
                        child: Center(
                          child: Text(
                            _getInitials(),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: _primary,
                            ),
                          ),
                        ),
                      );
                    },
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: _secondaryContainer,
                        child: const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _primary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              // Verified badge bottom-right
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // User Name
          Text(
            _userProfile?.fullName ?? 'Ananya Sharma',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: _textPrimaryDynamic,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 4),

          // Email / Member Info
          Text(
            _userProfile?.email ?? 'ananya.sharma@example.com',
            style: TextStyle(fontSize: 14, color: _textSecondaryDynamic),
          ),
          const SizedBox(height: 16),

          // Safety Score Badge
          ScaleTransition(
            scale: _badgeScaleAnim,
            child: GestureDetector(
              onTap: () {
                _badgeAnimController.forward(from: 0.0);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(AppLocalizations.of(context).safetyScoreDesc),
                    backgroundColor: _primary,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _secondaryContainer,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shield_rounded, color: _primary, size: 20),
                    const SizedBox(width: 8),
                    RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _onSecondaryContainer,
                          fontFamily: 'Plus Jakarta Sans',
                        ),
                        children: [
                          TextSpan(text: 'Safety Score: '),
                          TextSpan(
                            text: '98/100',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Account & Security Section
  // ─────────────────────────────────────────────────────────────────
  Widget _buildAccountAndSecuritySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(
            AppLocalizations.of(context).accountAndSecurity,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _headerTitleDynamic,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: _cardBgDynamic,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorderDynamic),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              children: [
                _buildMenuItemTile(
                  icon: Icons.person_outline_rounded,
                  title: AppLocalizations.of(context).personalInfo,
                  onTap: () => _showMenuBottomSheet(
                    AppLocalizations.of(context).personalInfo,
                    AppLocalizations.of(context).personalInfoDesc,
                  ),
                  showDivider: true,
                ),
                _buildMenuItemTile(
                  icon: Icons.gpp_maybe_outlined,
                  title: AppLocalizations.of(context).safetySettings,
                  onTap: () => _showSafetySettingsBottomSheet(),
                  showDivider: true,
                ),
                _buildMenuItemTile(
                  icon: Icons.notifications_active_outlined,
                  title: AppLocalizations.of(context).notifications,
                  onTap: () => _showMenuBottomSheet(
                    AppLocalizations.of(context).notifications,
                    AppLocalizations.of(context).notificationsDesc,
                  ),
                  showDivider: false,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Preferences Section
  // ─────────────────────────────────────────────────────────────────
  Widget _buildPreferencesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(
            AppLocalizations.of(context).preferences.toUpperCase(),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _headerTitleDynamic,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: _cardBgDynamic,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorderDynamic),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              children: [
                _buildMenuItemTile(
                  icon: Icons.language_rounded,
                  title:
                      '${AppLocalizations.of(context).language} / भाषा / ભાષા',
                  trailingText: LanguageService().currentLanguage.nativeName,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const LanguageSelectionScreen(),
                      ),
                    );
                  },
                  showDivider: true,
                ),
                _buildMenuItemTile(
                  icon: Icons.palette_outlined,
                  title: AppLocalizations.of(context).appTheme,
                  trailingText: ThemeService().isDarkMode
                      ? AppLocalizations.of(context).darkMode
                      : AppLocalizations.of(context).lightMode,
                  onTap: () async {
                    await ThemeService().toggleTheme();
                    if (mounted) {
                      setState(() {});
                      final isNowDark = ThemeService().isDarkMode;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            AppLocalizations.of(context).themeSwitchedMode(
                              isNowDark
                                  ? AppLocalizations.of(context).darkMode
                                  : AppLocalizations.of(context).lightMode,
                            ),
                          ),
                          duration: const Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  showDivider: true,
                ),
                _buildMenuItemTile(
                  icon: Icons.help_center_outlined,
                  title: AppLocalizations.of(context).helpAndSupport,
                  onTap: () => _showMenuBottomSheet(
                    AppLocalizations.of(context).helpAndSupport,
                    AppLocalizations.of(context).helpAndSupportSubtitle,
                  ),
                  showDivider: false,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Menu Item Tile Helper
  // ─────────────────────────────────────────────────────────────────
  Widget _buildMenuItemTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    String? trailingText,
    required bool showDivider,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: _secondaryContainer.withOpacity(0.4),
        child: Container(
          decoration: showDivider
              ? const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0x1AD1C3C9), width: 1),
                  ),
                )
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              // Icon with circular container
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _secondaryContainer.withOpacity(0.5),
                ),
                child: Icon(icon, color: _primary, size: 22),
              ),
              const SizedBox(width: 16),

              // Title
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: _textPrimaryDynamic,
                  ),
                ),
              ),

              // Trailing text if present
              if (trailingText != null) ...[
                Text(
                  trailingText,
                  style: TextStyle(fontSize: 14, color: _textSecondaryDynamic),
                ),
                const SizedBox(width: 4),
              ],

              // Chevron Icon
              const Icon(
                Icons.chevron_right_rounded,
                color: _outline,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Logout Section
  // ─────────────────────────────────────────────────────────────────
  Widget _buildLogoutSection() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.privacy_tip_outlined, size: 18, color: _primary),
                  SizedBox(width: 8),
                  Text(
                    'Privacy & Data Controls',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: _primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Nirbhay stores your profile, emergency contacts, and active SOS/journey data securely. Historical GPS breadcrumbs are automatically purged after 30 days. Uninstalling removes local app data.',
                style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.35),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _confirmDeleteAccount,
                  icon: const Icon(Icons.delete_forever_outlined, size: 18, color: Color(0xFFBA1A1A)),
                  label: const Text(
                    'Delete Account & Data',
                    style: TextStyle(
                      color: Color(0xFFBA1A1A),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: () => _confirmLogout(),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              elevation: 4,
              shadowColor: _primary.withOpacity(0.3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.logout_rounded, size: 22),
                const SizedBox(width: 8),
                Text(
                  AppLocalizations.of(context).logout,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          AppLocalizations.of(context).nirbhayAppHeading,
          style: const TextStyle(
            fontSize: 11,
            color: _outline,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          AppLocalizations.of(context).versionText,
          style: const TextStyle(
            fontSize: 11,
            color: _outlineVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Actions & Modal Sheet Helpers
  // ─────────────────────────────────────────────────────────────────
  void _showSafetySettingsBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: Colors.white,
      builder: (context) {
        bool isShakeEnabled = false;
        String sensitivity = 'DEFAULT';
        bool isLoading = true;
        bool isRouteAlertsEnabled = ProactiveRouteAlertService().isEnabled;
        int routeAlertDistance =
            ProactiveRouteAlertService().warningDistanceMeters;
        bool routeAlertVibrate = ProactiveRouteAlertService().vibrate;
        bool routeAlertSound = ProactiveRouteAlertService().sound;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            if (isLoading) {
              ShakeSosService().isServiceEnabled().then((enabled) {
                if (ctx.mounted) {
                  setSheetState(() {
                    isShakeEnabled = enabled;
                    isLoading = false;
                  });
                }
              });
            }

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 24,
                    right: 24,
                    top: 24,
                    bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.gpp_maybe_outlined,
                                color: _primary,
                                size: 24,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppLocalizations.of(context).safetySettings,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: _primary,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.vibration,
                                  color: _primary,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppLocalizations.of(
                                          context,
                                        ).shakeSosDetectionTitle,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: _onSurface,
                                        ),
                                      ),
                                      Text(
                                        AppLocalizations.of(
                                          context,
                                        ).shakeBackgroundLock,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: _onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Switch(
                                        value: isShakeEnabled,
                                        activeColor: _primary,
                                        onChanged: (val) async {
                                          setSheetState(() => isLoading = true);
                                          if (val) {
                                            await ShakeSosService()
                                                .requestNotificationPermission();
                                          }
                                          final ok = val
                                              ? await ShakeSosService()
                                                    .startShakeService()
                                              : await ShakeSosService()
                                                    .stopShakeService();
                                          if (ctx.mounted) {
                                            setSheetState(() {
                                              isLoading = false;
                                              if (ok) isShakeEnabled = val;
                                            });
                                          }
                                        },
                                      ),
                              ],
                            ),
                            if (isShakeEnabled) ...[
                              const Divider(height: 24),
                              Text(
                                AppLocalizations.of(context).shakeSensitivity,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: _onSurface,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: ['LOW', 'DEFAULT', 'HIGH'].map((lvl) {
                                  final isSelected = sensitivity == lvl;
                                  final label = lvl == 'LOW'
                                      ? AppLocalizations.of(
                                          context,
                                        ).sensitivityLow
                                      : (lvl == 'HIGH'
                                            ? AppLocalizations.of(
                                                context,
                                              ).sensitivityHigh
                                            : AppLocalizations.of(
                                                context,
                                              ).sensitivityDefault);
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(
                                        label,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: isSelected
                                              ? Colors.white
                                              : _onSurfaceVariant,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      ),
                                      selected: isSelected,
                                      selectedColor: _primary,
                                      onSelected: (selected) {
                                        if (selected) {
                                          setSheetState(
                                            () => sensitivity = lvl,
                                          );
                                          ShakeSosService().setSensitivity(lvl);
                                        }
                                      },
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // ── Proactive Route Safety Alerts Card ─────────────────────
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.shield_outlined,
                                  color: _primary,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppLocalizations.of(
                                          context,
                                        ).enableRouteAlerts,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: _onSurface,
                                        ),
                                      ),
                                      Text(
                                        AppLocalizations.of(
                                          context,
                                        ).enableRouteAlertsDesc,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: _onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: isRouteAlertsEnabled,
                                  activeColor: _primary,
                                  onChanged: (val) async {
                                    await ProactiveRouteAlertService()
                                        .setEnabled(val);
                                    setSheetState(
                                      () => isRouteAlertsEnabled = val,
                                    );
                                  },
                                ),
                              ],
                            ),
                            if (isRouteAlertsEnabled) ...[
                              const Divider(height: 20),
                              Text(
                                AppLocalizations.of(
                                  context,
                                ).alertWarningDistance,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: _onSurface,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [300, 500, 800].map((dist) {
                                  final isSelected = routeAlertDistance == dist;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(
                                        '${dist}m',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: isSelected
                                              ? Colors.white
                                              : _onSurfaceVariant,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      ),
                                      selected: isSelected,
                                      selectedColor: _primary,
                                      onSelected: (selected) {
                                        if (selected) {
                                          setSheetState(
                                            () => routeAlertDistance = dist,
                                          );
                                          ProactiveRouteAlertService()
                                              .setWarningDistance(dist);
                                        }
                                      },
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  // Vibration Toggle
                                  Expanded(
                                    child: CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      visualDensity: VisualDensity.compact,
                                      title: Text(
                                        AppLocalizations.of(
                                          context,
                                        ).alertVibrate,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: _onSurface,
                                        ),
                                      ),
                                      value: routeAlertVibrate,
                                      activeColor: _primary,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      onChanged: (val) {
                                        final v = val ?? true;
                                        setSheetState(
                                          () => routeAlertVibrate = v,
                                        );
                                        ProactiveRouteAlertService().setVibrate(
                                          v,
                                        );
                                      },
                                    ),
                                  ),
                                  // Sound Toggle
                                  Expanded(
                                    child: CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      visualDensity: VisualDensity.compact,
                                      title: Text(
                                        AppLocalizations.of(context).alertSound,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: _onSurface,
                                        ),
                                      ),
                                      value: routeAlertSound,
                                      activeColor: _primary,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      onChanged: (val) {
                                        final s = val ?? true;
                                        setSheetState(
                                          () => routeAlertSound = s,
                                        );
                                        ProactiveRouteAlertService().setSound(
                                          s,
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            AppLocalizations.of(context).done,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showMenuBottomSheet(String title, String description) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: Colors.white,
      builder: (context) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: _primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 15,
                    color: _onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      AppLocalizations.of(context).gotItBtn,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDeleteAccount() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Account & Data?',
          style: TextStyle(
            color: Color(0xFFBA1A1A),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          'This will permanently delete your Nirbhay account, emergency contacts, journey history, and SOS records. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFBA1A1A),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final res = await AuthService().deleteAccount();
              if (!mounted) return;
              if (res['success'] == true) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const SignInScreen()),
                  (route) => false,
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res['message'] ?? 'Could not delete account.'),
                  ),
                );
              }
            },
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            AppLocalizations.of(context).logOutTitle,
            style: const TextStyle(
              color: _primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(AppLocalizations.of(context).confirmLogout),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppLocalizations.of(context).cancel,
                style: const TextStyle(color: _onSurfaceVariant),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () async {
                Navigator.pop(context);
                // Clear JWT token from secure storage
                await AuthService().logout();
                if (!context.mounted) return;
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const SignInScreen()),
                );
              },
              child: Text(
                AppLocalizations.of(context).logOutTitle,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }
}
