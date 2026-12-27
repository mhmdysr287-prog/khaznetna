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

  // دعاء البداية — بيشتغل مرة واحدة بس أول ما التطبيق يفتح
  static bool _duaPlayed = false;

  static Future<void> playDuaOpening() async {
    if (_duaPlayed) return;
    _duaPlayed = true;
    await _play('dua_opening.mp3');
  }

  // الأصوات الخمسة الجديدة (mp3) — بتشتغل بعد نجاح العملية فقط
  static Future<void> playEda3() async {
    HapticFeedback.heavyImpact();
    await _play('eda3.mp3');
  }

  static Future<void> playSalfa() async {
    HapticFeedback.mediumImpact();
    await _play('salfa.mp3');
  }

  static Future<void> playSahb() async {
    HapticFeedback.mediumImpact();
    await _play('sahb.mp3');
  }

  static Future<void> playBaqi() async {
    HapticFeedback.lightImpact();
    await _play('baqi.mp3');
  }

  static Future<void> playMasrafi() async {
    HapticFeedback.lightImpact();
    await _play('masrafi.mp3');
  }
}
