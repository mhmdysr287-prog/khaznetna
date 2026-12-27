import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../core/theme.dart';

class Vault3DWidget extends StatefulWidget {
  final double balance;
  final double referenceMax;
  final int pulseTrigger;
  final bool isAdmin;

  const Vault3DWidget({
    super.key,
    required this.balance,
    this.referenceMax = 10000,
    this.pulseTrigger = 0,
    this.isAdmin = false,
  });

  @override
  State<Vault3DWidget> createState() => _Vault3DWidgetState();
}

class _Vault3DWidgetState extends State<Vault3DWidget>
    with TickerProviderStateMixin {
  double _rotX = 0;
  double _rotY = 0;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  late AnimationController _dialCtrl;
  late AnimationController _coinCtrl;

  @override
  void initState() {
    super.initState();
    _dialCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _coinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _gyroSub = gyroscopeEventStream().listen((event) {
      if (!mounted) return;
      setState(() {
        _rotY = (_rotY * 0.9 + (event.y * 0.04)).clamp(-0.22, 0.22);
        _rotX = (_rotX * 0.9 + (event.x * 0.03)).clamp(-0.18, 0.18);
      });
    }, onError: (_) {});
  }

  @override
  void didUpdateWidget(covariant Vault3DWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulseTrigger != oldWidget.pulseTrigger) {
      _dialCtrl.forward(from: 0);
      _coinCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _gyroSub?.cancel();
    _dialCtrl.dispose();
    _coinCtrl.dispose();
    super.dispose();
  }

  Color _accentForRatio(double ratio) {
    if (ratio >= 0.5) return AppTheme.primary;
    if (ratio >= 0.2) return AppTheme.gold;
    return AppTheme.danger;
  }

  @override
  Widget build(BuildContext context) {
    final ratio = (widget.referenceMax <= 0
            ? 0.0
            : (widget.balance / widget.referenceMax))
        .clamp(0.0, 1.0);
    final accent = _accentForRatio(ratio);
    final fmt = NumberFormat('#,##0.##', 'en_US');

    return GestureDetector(
      onPanUpdate: (d) {
        setState(() {
          _rotY = (_rotY + d.delta.dx * 0.005).clamp(-0.35, 0.35);
          _rotX = (_rotX - d.delta.dy * 0.005).clamp(-0.28, 0.28);
        });
      },
      onPanEnd: (_) {
        setState(() {
          _rotX = 0;
          _rotY = 0;
        });
      },
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 220),
        tween: Tween(begin: 0, end: 1),
        builder: (context, _, child) {
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0014)
              ..rotateX(_rotX)
              ..rotateY(_rotY),
            child: child,
          );
        },
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFF1E293B),
                    const Color(0xFF0F172A),
                    accent.withValues(alpha: 0.22),
                  ],
                ),
                border: Border.all(
                  color: accent.withValues(alpha: 0.55),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 28,
                    offset: const Offset(0, 14),
                  ),
                  const BoxShadow(
                    color: Colors.black54,
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.shield_rounded, color: accent, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'الخزنة المشتركة',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          widget.isAdmin ? 'Admin' : 'مشاهدة فقط',
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // 3D Rotating Vault Dial
                  AnimatedBuilder(
                    animation: _dialCtrl,
                    builder: (_, __) {
                      return Transform.rotate(
                        angle: _dialCtrl.value * math.pi * 2,
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFF334155),
                                const Color(0xFF0F172A),
                              ],
                            ),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.8),
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.35),
                                blurRadius: 20,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Icon(
                              Icons.lock_open_rounded,
                              color: AppTheme.gold,
                              size: 38,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${fmt.format(widget.balance)} ج.م',
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 8,
                      backgroundColor: Colors.white12,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'اسحب أو أمِل الموبايل لتدوير الخزنة ثلاثية الأبعاد',
                    style: TextStyle(
                      color: AppTheme.textMuted.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            // Flying Gold Coins Burst Animation
            AnimatedBuilder(
              animation: _coinCtrl,
              builder: (_, __) {
                if (_coinCtrl.value == 0 || _coinCtrl.value == 1) {
                  return const SizedBox.shrink();
                }
                final t = _coinCtrl.value;
                return IgnorePointer(
                  child: Stack(
                    alignment: Alignment.center,
                    children: List.generate(7, (i) {
                      final angle = (i * (math.pi * 2 / 7)) - math.pi / 2;
                      final dist = t * 115;
                      return Transform.translate(
                        offset: Offset(
                          math.cos(angle) * dist,
                          math.sin(angle) * dist - (t * 25),
                        ),
                        child: Opacity(
                          opacity: (1 - t).clamp(0.0, 1.0),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppTheme.gold,
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.gold,
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                'ج',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
