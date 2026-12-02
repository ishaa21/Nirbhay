import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/profile_avatar_service.dart';

class ProfileAvatarDisplay extends StatelessWidget {
  final ProfileAvatarData avatar;
  final String initials;
  final double size;

  const ProfileAvatarDisplay({
    super.key,
    required this.avatar,
    required this.initials,
    this.size = 96,
  });

  @override
  Widget build(BuildContext context) {
    if (avatar.type == ProfileAvatarType.file &&
        avatar.filePath != null &&
        avatar.filePath!.isNotEmpty &&
        !kIsWeb) {
      final file = File(avatar.filePath!);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildInitialsFallback(),
        );
      }
    }

    if (avatar.type == ProfileAvatarType.preset) {
      final preset = ProfileAvatarService.findPreset(avatar.presetId);
      if (preset != null) {
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: preset.colors,
            ),
          ),
          child: Icon(
            preset.icon,
            color: Colors.white,
            size: size * 0.44,
          ),
        );
      }
    }

    return _buildInitialsFallback();
  }

  Widget _buildInitialsFallback() {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF2D9E4), Color(0xFFE7C1D3)],
        ),
      ),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            fontSize: size * 0.3,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF301427),
          ),
        ),
      ),
    );
  }
}

class EditProfilePictureSheet extends StatefulWidget {
  final UserModel? user;
  final String initials;

  const EditProfilePictureSheet({
    super.key,
    required this.user,
    required this.initials,
  });

  static Future<void> show(
    BuildContext context, {
    required UserModel? user,
    required String initials,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          EditProfilePictureSheet(user: user, initials: initials),
    );
  }

  @override
  State<EditProfilePictureSheet> createState() =>
      _EditProfilePictureSheetState();
}

class _EditProfilePictureSheetState extends State<EditProfilePictureSheet> {
  static const Color _primary = Color(0xFF301427);
  bool _isBusy = false;
  String? _errorMsg;

  Future<void> _handleGalleryPick() async {
    setState(() {
      _isBusy = true;
      _errorMsg = null;
    });
    try {
      final path = await ProfileAvatarService().pickFromGallery(widget.user?.id);
      if (!mounted) return;
      setState(() => _isBusy = false);
      if (path != null) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMsg = 'Could not select image from gallery.';
      });
    }
  }

  Future<void> _handleCameraCapture() async {
    setState(() {
      _isBusy = true;
      _errorMsg = null;
    });
    try {
      final path = await ProfileAvatarService().takePhoto(widget.user?.id);
      if (!mounted) return;
      setState(() => _isBusy = false);
      if (path != null) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMsg = 'Could not capture photo from camera.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF221320) : Colors.white;
    final tileBg = isDark ? const Color(0xFF2E1A2B) : const Color(0xFFFCF8F9);
    final textPrimary = isDark
        ? const Color(0xFFF5EBF2)
        : const Color(0xFF1B1B1C);
    final textSecondary = isDark
        ? const Color(0xFFB0A2AA)
        : const Color(0xFF4E4449);
    final borderCol = isDark
        ? const Color(0x33FFFFFF)
        : const Color(0x1A301427);
    final accentColor = isDark ? const Color(0xFFFFD8ED) : _primary;

    final supportsPicker = ProfileAvatarService().supportsDevicePhotoPicker;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewPadding.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: ValueListenableBuilder<ProfileAvatarData>(
          valueListenable: ProfileAvatarService().avatarNotifier,
          builder: (context, currentAvatar, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: textSecondary.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Edit Profile Picture',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _isBusy ? null : () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFF2D9E4),
                        width: 3,
                      ),
                    ),
                    child: ClipOval(
                      child: ProfileAvatarDisplay(
                        avatar: currentAvatar,
                        initials: widget.initials,
                        size: 88,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_errorMsg != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFDAD6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _errorMsg!,
                      style: const TextStyle(
                        color: Color(0xFF93000A),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_isBusy)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: CircularProgressIndicator(color: _primary),
                    ),
                  ),
                if (supportsPicker) ...[
                  _ActionTile(
                    icon: Icons.photo_library_outlined,
                    title: 'Choose from Gallery',
                    tileBg: tileBg,
                    borderCol: borderCol,
                    iconColor: accentColor,
                    textColor: textPrimary,
                    onTap: _isBusy ? null : _handleGalleryPick,
                  ),
                  const SizedBox(height: 10),
                  _ActionTile(
                    icon: Icons.camera_alt_outlined,
                    title: 'Take Photo',
                    tileBg: tileBg,
                    borderCol: borderCol,
                    iconColor: accentColor,
                    textColor: textPrimary,
                    onTap: _isBusy ? null : _handleCameraCapture,
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Choose Avatar Theme',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: ProfileAvatarService.presets.map((preset) {
                    final isSelected =
                        currentAvatar.type == ProfileAvatarType.preset &&
                        currentAvatar.presetId == preset.id;
                    return GestureDetector(
                      onTap: _isBusy
                          ? null
                          : () async {
                              await ProfileAvatarService().setPreset(
                                widget.user?.id,
                                preset.id,
                              );
                            },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: preset.colors,
                              ),
                              border: isSelected
                                  ? Border.all(color: accentColor, width: 3)
                                  : null,
                            ),
                            child: Icon(
                              isSelected ? Icons.check_rounded : preset.icon,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            preset.label,
                            style: TextStyle(
                              fontSize: 11,
                              color: isSelected ? accentColor : textSecondary,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                if (currentAvatar.type != ProfileAvatarType.initials) ...[
                  const SizedBox(height: 16),
                  _ActionTile(
                    icon: Icons.delete_outline_rounded,
                    title: 'Use Initials (${widget.initials})',
                    tileBg: tileBg,
                    borderCol: borderCol,
                    iconColor: const Color(0xFFBA1A1A),
                    textColor: const Color(0xFFBA1A1A),
                    onTap: _isBusy
                        ? null
                        : () async {
                            await ProfileAvatarService().clearAvatar(
                              widget.user?.id,
                            );
                            if (context.mounted) Navigator.of(context).pop();
                          },
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color tileBg;
  final Color borderCol;
  final Color iconColor;
  final Color textColor;
  final VoidCallback? onTap;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.tileBg,
    required this.borderCol,
    required this.iconColor,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tileBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: textColor.withOpacity(0.5),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EditPersonalInfoSheet extends StatefulWidget {
  final UserModel? user;

  const EditPersonalInfoSheet({super.key, required this.user});

  static Future<UserModel?> show(
    BuildContext context, {
    required UserModel? user,
  }) {
    return showModalBottomSheet<UserModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditPersonalInfoSheet(user: user),
    );
  }

  @override
  State<EditPersonalInfoSheet> createState() => _EditPersonalInfoSheetState();
}

class _EditPersonalInfoSheetState extends State<EditPersonalInfoSheet> {
  static const Color _primary = Color(0xFF301427);
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user?.fullName ?? '');
    _emailController = TextEditingController(text: widget.user?.email ?? '');
    _phoneController = TextEditingController(text: widget.user?.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final fullName = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();

    final result = await AuthService().updateProfile(
      fullName: fullName,
      email: email,
      phone: phone,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (result['success'] == true && result['user'] is UserModel) {
      Navigator.of(context).pop(result['user'] as UserModel);
    } else {
      setState(() {
        _errorMessage =
            result['message']?.toString() ?? 'Failed to update profile.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF221320) : Colors.white;
    final fieldFill = isDark
        ? const Color(0xFF2E1A2B)
        : const Color(0xFFF6F3F4);
    final textPrimary = isDark
        ? const Color(0xFFF5EBF2)
        : const Color(0xFF1B1B1C);
    final textSecondary = isDark
        ? const Color(0xFFB0A2AA)
        : const Color(0xFF4E4449);
    final accentColor = isDark ? const Color(0xFFFFD8ED) : _primary;

    InputDecoration fieldDecoration({
      required String label,
      required IconData icon,
      String? hint,
    }) {
      return InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: textSecondary, fontSize: 13.5),
        prefixIcon: Icon(icon, color: textSecondary, size: 20),
        filled: true,
        fillColor: fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accentColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFBA1A1A), width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFBA1A1A), width: 1.5),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom:
            MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).viewPadding.bottom +
            20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: textSecondary.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.person_outline_rounded,
                    color: accentColor,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.personalInfo,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n.personalInfoDesc,
                style: TextStyle(fontSize: 12.5, color: textSecondary),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                style: TextStyle(color: textPrimary, fontSize: 15),
                decoration: fieldDecoration(
                  label: l10n.fullName,
                  icon: Icons.badge_outlined,
                  hint: 'Enter your full name',
                ),
                validator: (val) {
                  final trimmed = val?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return l10n.fullNameRequiredValidation;
                  }
                  if (trimmed.length < 2) {
                    return 'Full name must be at least 2 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                style: TextStyle(color: textPrimary, fontSize: 15),
                decoration: fieldDecoration(
                  label: l10n.emailAddress,
                  icon: Icons.email_outlined,
                  hint: 'name@example.com',
                ),
                validator: (val) {
                  final trimmed = val?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return l10n.emailRequiredValidation;
                  }
                  final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
                  if (!emailRegex.hasMatch(trimmed)) {
                    return l10n.invalidEmail;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                style: TextStyle(color: textPrimary, fontSize: 15),
                decoration: fieldDecoration(
                  label: l10n.phoneNumber,
                  icon: Icons.phone_outlined,
                  hint: l10n.phoneNumberHint,
                ),
                validator: (val) {
                  final trimmed = val?.trim() ?? '';
                  if (trimmed.isEmpty) return null;
                  final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');
                  if (digitsOnly.length < 7 || digitsOnly.length > 15) {
                    return l10n.pleaseEnterValidPhoneNumber;
                  }
                  return null;
                },
                onFieldSubmitted: (_) {
                  if (!_isSaving) _handleSave();
                },
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFDAD6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Color(0xFFBA1A1A),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: Color(0xFF93000A),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isSaving ? null : _handleSave,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          l10n.saveChangesBtn,
                          style: const TextStyle(
                            fontSize: 15,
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
  }
}
