import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مؤثرات صوتية عصرية ناعمة ومبهجة لتطبيق خزنتنا (مع زر كتم اختياري)
class SoundService {
  static final AudioPlayer _player = AudioPlayer();
  static bool enabled = true;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    enabled = prefs.getBool('sound_enabled') ?? true;
    await _player.setReleaseMode(ReleaseMode.stop);
  }

  static Future<bool> toggle() async {
    enabled = !enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sound_enabled', enabled);
    if (enabled) {
      await playTap();
    }
    return enabled;
  }

  static Future<void> _play(String fileName) async {
    if (!enabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/$fileName'), volume: 0.65);
    } catch (_) {}
  }

  static Future<void> playTap() async {
    HapticFeedback.selectionClick();
    await _play('tap.wav');
  }

  static Future<void> playWithdraw() async {
    HapticFeedback.mediumImpact();
    await _play('withdraw.wav');
  }

  static Future<void> playExpense() async {
    HapticFeedback.lightImpact();
    await _play('expense.wav');
  }

  static Future<void> playDeposit() async {
    HapticFeedback.heavyImpact();
    await _play('deposit.wav');
  }

  static Future<void> playSuccess() async {
    HapticFeedback.mediumImpact();
    await _play('success.wav');
  }
}
