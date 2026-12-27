import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Haptic feedback that respects the player's "Vibrations" setting.
/// Same method names as [HapticFeedback] so engines read naturally.
abstract final class Haptics {
  static const _key = 'pref_haptics';
  static bool enabled = true;

  static Future<void> load() async {
    try {
      enabled = (await SharedPreferences.getInstance()).getBool(_key) ?? true;
    } catch (_) {
      enabled = true;
    }
  }

  static Future<void> setEnabled(bool value) async {
    enabled = value;
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, value);
    } catch (_) {
      // Preference storage unavailable (private browsing): keep the in-memory value.
    }
  }

  static Future<void> selectionClick() => enabled ? HapticFeedback.selectionClick() : Future.value();

  static Future<void> lightImpact() => enabled ? HapticFeedback.lightImpact() : Future.value();

  static Future<void> mediumImpact() => enabled ? HapticFeedback.mediumImpact() : Future.value();

  static Future<void> heavyImpact() => enabled ? HapticFeedback.heavyImpact() : Future.value();
}
