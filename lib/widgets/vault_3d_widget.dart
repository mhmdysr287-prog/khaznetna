import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../core/theme.dart';

/// كارت الخزنة الدافي ثلاثي الأبعاد: يميل مع حركة اليد + عملات ذهبية هادية + مؤشر المتاح بعد الالتزامات
class Vault3DWidget extends StatefulWidget {
  final double balance;
  final double reservedAmount;
  final double referenceMax;
  final int pulseTrigger;
  final bool isAdmin;

  const Vault3DWidget({
    super.key,
    required this.balance,
    this.reservedAmount = 0,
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
  late AnimationController _coinCtrl;

  @override
  void initState() {
    super.initState();
    _coinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _gyroSub = gyroscopeEventStream().listen((event) {
      if (!mounted) return;
      setState(() {
        _rotY = (_rotY * 0.9 + (event.y * 0.035)).clamp(-0.18, 0.18);
        _rotX = (_rotX * 0.9 + (event.x * 0.025)).clamp(-0.14, 0.14);
      });
    }, onError: (_) {});
  }

  @override
  void didUpdateWidget(covariant Vault3DWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulseTrigger != oldWidget.pulseTrigger) {
      _coinCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _gyroSub?.cancel();
    _coinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ratio = (widget.referenceMax <= 0
            ? 0.0
            : (widget.balance / widget.referenceMax))
        .clamp(0.0, 1.0);
    final accent = ratio >= 0.45
        ? AppTheme.primary
        : (ratio >= 0.2 ? AppTheme.honey : AppTheme.coral);
    final freeCash = (widget.balance - widget.reservedAmount).clamp(0, double.infinity);
    final fmt = NumberFormat('#,##0.##', 'en_US');

    return GestureDetector(
      onPanUpdate: (d) {
        setState(() {
          _rotY = (_rotY + d.delta.dx * 0.004).clamp(-0.28, 0.28);
          _rotX = (_rotX - d.delta.dy * 0.004).clamp(-0.22, 0.22);
        });
      },
      onPanEnd: (_) => setState(() {
        _rotX = 0;
        _rotY = 0;
      }),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateX(_rotX)
          ..rotateY(_rotY),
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
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Colors.white,
                    ratio >= 0.45
                        ? const Color(0xFFE9F5EC)
                        : (ratio >= 0.2
                            ? const Color(0xFFFFF6E3)
                            : const Color(0xFFFDECE9)),
                  ],
                ),
                border: Border.all(
                  color: accent.withValues(alpha: 0.35),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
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
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/icon/app_icon.png',
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'خزنة البيت',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textMain,
                                ),
                              ),
                              Text(
                                widget.isAdmin ? 'صلاحية الإدارة الكاملة' : 'رصيد مشترك',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          ratio >= 0.45
                              ? 'مطمئن'
                              : (ratio >= 0.2 ? 'متوسط' : 'منخفض'),
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '${fmt.format(widget.balance)} ج.م',
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textMain,
                    ),
                  ),
                  if (widget.reservedAmount > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      'المتاح الحر بعد الفواتير والحصالات: ${fmt.format(freeCash)} ج.م',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 10,
                      backgroundColor: Colors.black.withValues(alpha: 0.06),
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'حرّك الموبايل أو اسحب الكارت لتفاعل لطيف مع الخزنة',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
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
                    children: List.generate(6, (i) {
                      final angle = (i * (math.pi * 2 / 6)) - math.pi / 2;
                      final dist = t * 105;
                      return Transform.translate(
                        offset: Offset(
                          math.cos(angle) * dist,
                          math.sin(angle) * dist - (t * 24),
                        ),
                        child: Opacity(
                          opacity: (1 - t).clamp(0.0, 1.0),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppTheme.honey,
                            ),
                            child: const Center(
                              child: Text(
                                'ج',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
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
