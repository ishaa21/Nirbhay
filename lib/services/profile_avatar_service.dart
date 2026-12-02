import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum ProfileAvatarType { initials, file, preset }

class ProfileAvatarPreset {
  final String id;
  final String label;
  final List<Color> colors;
  final IconData icon;

  const ProfileAvatarPreset({
    required this.id,
    required this.label,
    required this.colors,
    required this.icon,
  });
}

class ProfileAvatarData {
  final ProfileAvatarType type;
  final String? filePath;
  final String? presetId;

  const ProfileAvatarData({
    this.type = ProfileAvatarType.initials,
    this.filePath,
    this.presetId,
  });

  factory ProfileAvatarData.fromJson(Map<String, dynamic> json) {
    final rawType = json['type']?.toString() ?? 'initials';
    final type = ProfileAvatarType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => ProfileAvatarType.initials,
    );
    return ProfileAvatarData(
      type: type,
      filePath: json['filePath']?.toString(),
      presetId: json['presetId']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'type': type.name,
    if (filePath != null) 'filePath': filePath,
    if (presetId != null) 'presetId': presetId,
  };
}

class ProfileAvatarService {
  static final ProfileAvatarService _instance =
      ProfileAvatarService._internal();
  factory ProfileAvatarService() => _instance;
  ProfileAvatarService._internal();

  static const MethodChannel _channel = MethodChannel(
    'com.ishaa21.nirbhay/profile_photo',
  );
  static const String _storagePrefix = 'nirbhay_profile_avatar_v1_';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final ValueNotifier<ProfileAvatarData> avatarNotifier =
      ValueNotifier<ProfileAvatarData>(const ProfileAvatarData());

  static const List<ProfileAvatarPreset> presets = [
    ProfileAvatarPreset(
      id: 'burgundy_shield',
      label: 'Burgundy',
      colors: [Color(0xFF301427), Color(0xFF6B2D52)],
      icon: Icons.shield_rounded,
    ),
    ProfileAvatarPreset(
      id: 'rose_bloom',
      label: 'Rose',
      colors: [Color(0xFF9D174D), Color(0xFFEC4899)],
      icon: Icons.favorite_rounded,
    ),
    ProfileAvatarPreset(
      id: 'ocean_calm',
      label: 'Ocean',
      colors: [Color(0xFF0F766E), Color(0xFF06B6D4)],
      icon: Icons.water_drop_rounded,
    ),
    ProfileAvatarPreset(
      id: 'royal_indigo',
      label: 'Indigo',
      colors: [Color(0xFF3730A3), Color(0xFF8B5CF6)],
      icon: Icons.auto_awesome_rounded,
    ),
    ProfileAvatarPreset(
      id: 'emerald_safe',
      label: 'Emerald',
      colors: [Color(0xFF166534), Color(0xFF22C55E)],
      icon: Icons.verified_user_rounded,
    ),
    ProfileAvatarPreset(
      id: 'amber_sun',
      label: 'Sunrise',
      colors: [Color(0xFFB45309), Color(0xFFF59E0B)],
      icon: Icons.wb_sunny_rounded,
    ),
  ];

  static ProfileAvatarPreset? findPreset(String? id) {
    if (id == null) return null;
    for (final preset in presets) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  bool get supportsDevicePhotoPicker => !kIsWeb && Platform.isAndroid;

  String _storageKey(String? userId) {
    final suffix = (userId != null && userId.isNotEmpty) ? userId : 'default';
    return '$_storagePrefix$suffix';
  }

  Future<ProfileAvatarData> loadForUser(String? userId) async {
    try {
      final raw = await _storage.read(key: _storageKey(userId));
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final data = ProfileAvatarData.fromJson(
            Map<String, dynamic>.from(decoded),
          );
          if (data.type == ProfileAvatarType.file &&
              (data.filePath == null ||
                  kIsWeb ||
                  !File(data.filePath!).existsSync())) {
            const fallback = ProfileAvatarData();
            avatarNotifier.value = fallback;
            return fallback;
          }
          avatarNotifier.value = data;
          return data;
        }
      }
    } catch (e) {
      debugPrint('[ProfileAvatarService] load error: $e');
    }
    const empty = ProfileAvatarData();
    avatarNotifier.value = empty;
    return empty;
  }

  Future<String?> pickFromGallery(String? userId) async {
    if (!supportsDevicePhotoPicker) return null;
    try {
      final path = await _channel.invokeMethod<String>('pickFromGallery', {
        'userId': userId ?? 'default',
      });
      if (path != null && path.isNotEmpty) {
        await _saveAvatar(
          userId,
          ProfileAvatarData(type: ProfileAvatarType.file, filePath: path),
        );
        return path;
      }
    } catch (e) {
      debugPrint('[ProfileAvatarService] pickFromGallery error: $e');
      rethrow;
    }
    return null;
  }

  Future<String?> takePhoto(String? userId) async {
    if (!supportsDevicePhotoPicker) return null;
    try {
      final path = await _channel.invokeMethod<String>('takePhoto', {
        'userId': userId ?? 'default',
      });
      if (path != null && path.isNotEmpty) {
        await _saveAvatar(
          userId,
          ProfileAvatarData(type: ProfileAvatarType.file, filePath: path),
        );
        return path;
      }
    } catch (e) {
      debugPrint('[ProfileAvatarService] takePhoto error: $e');
      rethrow;
    }
    return null;
  }

  Future<void> setPreset(String? userId, String presetId) async {
    await _deleteLocalFileIfAny();
    await _saveAvatar(
      userId,
      ProfileAvatarData(type: ProfileAvatarType.preset, presetId: presetId),
    );
  }

  Future<void> clearAvatar(String? userId) async {
    await _deleteLocalFileIfAny();
    const empty = ProfileAvatarData();
    avatarNotifier.value = empty;
    try {
      await _storage.delete(key: _storageKey(userId));
    } catch (e) {
      debugPrint('[ProfileAvatarService] clear error: $e');
    }
  }

  Future<void> _saveAvatar(String? userId, ProfileAvatarData data) async {
    avatarNotifier.value = data;
    try {
      await _storage.write(
        key: _storageKey(userId),
        value: jsonEncode(data.toJson()),
      );
    } catch (e) {
      debugPrint('[ProfileAvatarService] save error: $e');
    }
  }

  Future<void> _deleteLocalFileIfAny() async {
    if (kIsWeb) return;
    final currentPath = avatarNotifier.value.filePath;
    if (currentPath == null || currentPath.isEmpty) return;
    try {
      final f = File(currentPath);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }
}
