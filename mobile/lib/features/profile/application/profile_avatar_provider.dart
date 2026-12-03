import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/locale_provider.dart';
import '../../auth/application/auth_provider.dart';

/// Abstraction over `image_picker` so Web & Android photo selection works
/// seamlessly and widget tests can provide deterministic bytes.
abstract class AvatarImagePicker {
  Future<Uint8List?> pickImageBytes();
}

class _PlatformAvatarImagePicker implements AvatarImagePicker {
  _PlatformAvatarImagePicker() : _picker = ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pickImageBytes() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 320,
      maxHeight: 320,
      imageQuality: 75,
    );
    if (file == null) return null;
    return file.readAsBytes();
  }
}

final avatarImagePickerProvider = Provider<AvatarImagePicker>((ref) {
  return _PlatformAvatarImagePicker();
});

enum AvatarPickResult { success, cancelled, tooLarge, failed }

/// Cached profile avatar state backed by compressed base64 in `shared_preferences`.
class ProfileAvatarState {
  const ProfileAvatarState({
    this.base64Data,
    this.bytes,
    this.isUpdating = false,
  });

  final String? base64Data;
  final Uint8List? bytes;
  final bool isUpdating;

  bool get hasPhoto => bytes != null && bytes!.isNotEmpty;

  ProfileAvatarState copyWith({
    String? base64Data,
    Uint8List? bytes,
    bool clearPhoto = false,
    bool? isUpdating,
  }) {
    return ProfileAvatarState(
      base64Data: clearPhoto ? null : (base64Data ?? this.base64Data),
      bytes: clearPhoto ? null : (bytes ?? this.bytes),
      isUpdating: isUpdating ?? this.isUpdating,
    );
  }
}

final profileAvatarProvider =
    NotifierProvider<ProfileAvatarNotifier, ProfileAvatarState>(
      ProfileAvatarNotifier.new,
    );

class ProfileAvatarNotifier extends Notifier<ProfileAvatarState> {
  static const String avatarPrefsKey = 'iron_coach_avatar_b64';
  static const int maxAvatarBytes = 2 * 1024 * 1024; // 2 MB compressed ceiling.

  String? _loadedEmail;

  @override
  ProfileAvatarState build() {
    final email = ref.watch(authProvider.select((s) => s.user?.email));
    _loadedEmail = email;
    if (email == null) {
      return const ProfileAvatarState();
    }

    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs != null) {
      return _readFromPrefs(prefs, email);
    }

    Future<void>.microtask(() => _hydrate(email));
    return const ProfileAvatarState();
  }

  Future<SharedPreferences> _prefs() async {
    return ref.read(sharedPreferencesProvider) ??
        await SharedPreferences.getInstance();
  }

  ProfileAvatarState _readFromPrefs(SharedPreferences prefs, String email) {
    final perUser = prefs.getString(_emailKey(email))?.trim();
    final active = prefs.getString(avatarPrefsKey)?.trim();
    final raw = (perUser != null && perUser.isNotEmpty)
        ? perUser
        : (active != null && active.isNotEmpty ? active : null);
    if (raw == null) {
      return const ProfileAvatarState();
    }
    final decoded = _tryDecode(raw);
    if (decoded == null) {
      return const ProfileAvatarState();
    }
    return ProfileAvatarState(base64Data: raw, bytes: decoded);
  }

  Future<void> _hydrate(String email) async {
    final prefs = await _prefs();
    if (_loadedEmail != email) return;
    state = _readFromPrefs(prefs, email);
  }

  /// Picks raw image bytes from gallery (Web & Android compatible) without
  /// persisting yet, allowing interactive cropping before save.
  Future<Uint8List?> pickRawImageBytes() async {
    if (state.isUpdating) return null;
    try {
      final bytes = await ref.read(avatarImagePickerProvider).pickImageBytes();
      if (bytes == null || bytes.isEmpty) return null;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// Persists already-cropped avatar bytes as compressed base64 in
  /// `shared_preferences` and updates reactive state.
  Future<AvatarPickResult> saveAvatarBytes(Uint8List bytes) async {
    if (bytes.isEmpty) return AvatarPickResult.cancelled;
    if (bytes.lengthInBytes > maxAvatarBytes) {
      return AvatarPickResult.tooLarge;
    }
    final email = ref.read(authProvider).user?.email;
    state = state.copyWith(isUpdating: true);
    try {
      final encoded = base64Encode(bytes);
      final prefs = await _prefs();
      await prefs.setString(avatarPrefsKey, encoded);
      if (email != null && email.trim().isNotEmpty) {
        await prefs.setString(_emailKey(email), encoded);
      }
      state = ProfileAvatarState(
        base64Data: encoded,
        bytes: bytes,
        isUpdating: false,
      );
      return AvatarPickResult.success;
    } catch (_) {
      state = state.copyWith(isUpdating: false);
      return AvatarPickResult.failed;
    }
  }

  /// Picks an image from gallery (Web & Android compatible), persists it as
  /// compressed base64 in `shared_preferences`, and updates reactive state.
  Future<AvatarPickResult> pickAndSaveAvatar() async {
    if (state.isUpdating) return AvatarPickResult.cancelled;
    final email = ref.read(authProvider).user?.email;
    state = state.copyWith(isUpdating: true);

    try {
      final bytes = await ref.read(avatarImagePickerProvider).pickImageBytes();
      if (bytes == null || bytes.isEmpty) {
        state = state.copyWith(isUpdating: false);
        return AvatarPickResult.cancelled;
      }
      if (bytes.lengthInBytes > maxAvatarBytes) {
        state = state.copyWith(isUpdating: false);
        return AvatarPickResult.tooLarge;
      }

      final encoded = base64Encode(bytes);
      final prefs = await _prefs();
      await prefs.setString(avatarPrefsKey, encoded);
      if (email != null && email.trim().isNotEmpty) {
        await prefs.setString(_emailKey(email), encoded);
      }

      state = ProfileAvatarState(
        base64Data: encoded,
        bytes: bytes,
        isUpdating: false,
      );
      return AvatarPickResult.success;
    } catch (_) {
      state = state.copyWith(isUpdating: false);
      return AvatarPickResult.failed;
    }
  }

  /// Removes the persisted avatar for the active user.
  Future<void> removeAvatar() async {
    final email = ref.read(authProvider).user?.email;
    final prefs = await _prefs();
    await prefs.remove(avatarPrefsKey);
    if (email != null && email.trim().isNotEmpty) {
      await prefs.remove(_emailKey(email));
    }
    state = const ProfileAvatarState();
  }

  static Uint8List? _tryDecode(String raw) {
    try {
      final bytes = base64Decode(raw);
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  static String _emailKey(String email) =>
      '${avatarPrefsKey}_${email.trim().toLowerCase()}';
}
