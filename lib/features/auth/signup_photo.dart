// lib/features/auth/signup_photo.dart
//
// The optional photo of the sign-up (D-2231). The server takes an account picture only with a session
// (`POST /api/v1/auth/me/image`) and a student has none until the first login, so the cropped photo waits on the device
// and goes up right after the first successful sign-in of that account:
//
//   PendingSignupPhoto   save (scaled to 512 px, JPEG) · clear · flush (the sign-in calls it, never blocks)
//   SignupPhotoField     the register page's field: a rounded-square avatar, "choose a photo" and "skip for now"
//                        (plain values, pumped by the layout harness)
library;

import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PendingSignupPhoto {
  static const prefsKey = 'pending_signup_photo';
  static const ttl = Duration(days: 7);
  static const maxBytes = 300 * 1024;
  static const maxSide = 512;
  static const maxTries = 3;

  /// Test hooks.
  static Future<SharedPreferences> Function() prefs = SharedPreferences.getInstance;
  static DateTime Function() clock = DateTime.now;

  /// The photo scaled to [maxSide] and encoded as JPEG (quality 85); null when it cannot be read or stays above
  /// [maxBytes] (such a photo is dropped instead of stored).
  static Uint8List? prepare(Uint8List raw) {
    try {
      final decoded = img.decodeImage(raw);
      if (decoded == null) return null;
      final big = decoded.width > decoded.height ? decoded.width : decoded.height;
      final scaled = big > maxSide
          ? img.copyResize(decoded, width: decoded.width >= decoded.height ? maxSide : null, height: decoded.height > decoded.width ? maxSide : null)
          : decoded;
      final out = Uint8List.fromList(img.encodeJpg(scaled, quality: 85));
      return out.length > maxBytes ? null : out;
    } catch (_) {
      return null;
    }
  }

  /// Keeps [photo] for [identity] (the e-mail the account was made with); false when it was not stored.
  static Future<bool> save(String identity, Uint8List photo) async {
    final jpeg = prepare(photo);
    if (jpeg == null) return false;
    try {
      await (await prefs()).setString(
        prefsKey,
        jsonEncode({
          'identity': identity.trim().toLowerCase(),
          'b64': base64Encode(jpeg),
          'at': clock().toUtc().toIso8601String(),
          'tries': 0,
        }),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clear() async {
    try {
      await (await prefs()).remove(prefsKey);
    } catch (_) {}
  }

  /// Uploads the waiting photo when [gmail] is the account it belongs to. Never throws and never blocks the
  /// sign-in: a failure keeps the photo for the next sign-in, three failures drop it with a hint.
  static Future<bool> flush(ApiClient api, {required String? gmail}) async {
    try {
      final p = await prefs();
      final raw = p.getString(prefsKey);
      if (raw == null) return false;
      final m = jsonDecode(raw);
      final at = m is Map ? DateTime.tryParse('${m['at']}') : null;
      if (m is! Map || at == null || clock().toUtc().difference(at.toUtc()) > ttl) {
        await clear();
        return false;
      }
      if ('${m['identity']}' != (gmail ?? '').trim().toLowerCase()) return false;
      final bytes = base64Decode('${m['b64']}');
      try {
        await api.postForm('/api/v1/auth/me/image',
            fields: const {}, fileField: 'file', fileName: 'photo.jpg', fileBytes: bytes);
        await clear();
        return true;
      } catch (_) {
        final tries = ((m['tries'] as num?)?.toInt() ?? 0) + 1;
        if (tries >= maxTries) {
          await clear();
          showAppNotice(
              AppConfig.lang == 'ar'
                  ? 'تعذّر رفع صورتك، أضفها من المزيد ‹ تعديل الحساب.'
                  : 'Your photo could not be uploaded. Add it from More › Edit account.',
              error: true);
        } else {
          await p.setString(prefsKey, jsonEncode({...m, 'tries': tries}));
        }
        return false;
      }
    } catch (_) {
      return false;
    }
  }
}

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The register page's photo field. [initial] is the first letter of the typed name (shown while empty).
/// [onPick] opens the picker (the page owns it, so the layout harness never touches the plugin).
class SignupPhotoField extends StatelessWidget {
  const SignupPhotoField({super.key, required this.value, required this.initial, required this.onPick, required this.onClear});

  final Uint8List? value;
  final String initial;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final has = value != null;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.primaryTone.tint,
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: AppDashSize.avatar,
              height: AppDashSize.avatar,
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.cardBg,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: c.kit.primaryTone.ink.withValues(alpha: 0.25), width: AppBorder.hairline),
              ),
              child: has
                  ? Image.memory(value!, fit: BoxFit.cover, width: AppDashSize.avatar, height: AppDashSize.avatar, gaplessPlayback: true)
                  : (initial.isEmpty
                      ? Icon(Icons.add_a_photo_outlined, size: AppIconSize.lg, color: c.kit.primaryTone.ink)
                      : Text(initial, style: AppType.pageTitle(context).copyWith(color: c.kit.primaryTone.ink))),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_t('صورة حسابك (اختيارية)', 'Your photo (optional)'), style: AppType.tileTitle(context)),
                const SizedBox(height: AppSpace.xxs),
                Text(
                  has
                      ? _t('تُرفع بعد أول تسجيل دخول.', 'It is uploaded after your first sign-in.')
                      : _t('يمكنك إضافتها لاحقًا من حسابك.', 'You can add it later from your account.'),
                  style: AppType.meta(context),
                ),
                const SizedBox(height: AppSpace.xs),
                Wrap(
                  spacing: AppSpace.xs,
                  children: [
                    AppButton.secondary(
                      key: const ValueKey('signup.photo_pick'),
                      label: has ? _t('غيّر', 'Change') : _t('اختر صورة', 'Choose a photo'),
                      icon: Icons.photo_camera_outlined,
                      size: AppButtonSize.sm,
                      onPressed: onPick,
                    ),
                    if (has)
                      AppButton.ghost(
                        key: const ValueKey('signup.photo_clear'),
                        label: _t('احذف', 'Remove'),
                        size: AppButtonSize.sm,
                        onPressed: onClear,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Picks a photo from the gallery and crops it square; null when cancelled. The register page calls it.
Future<Uint8List?> pickSignupPhoto(BuildContext context) async {
  try {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 90);
    if (x == null || !context.mounted) return null;
    final bytes = await x.readAsBytes();
    if (!context.mounted) return null;
    return await showAppImageCropper(context, bytes, shape: CropShape.square, allowShapeChange: false, allowTransparent: false);
  } catch (_) {
    if (context.mounted) showAppNotice(_t('تعذّر فتح الصور', 'Could not open your photos'), error: true);
    return null;
  }
}

/// Fire and forget, for the sign-in.
void flushSignupPhoto(ApiClient api, String? gmail) => unawaited(PendingSignupPhoto.flush(api, gmail: gmail));
