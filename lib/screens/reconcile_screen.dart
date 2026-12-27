import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/error_ar.dart';
import '../core/theme.dart';
import '../services/sound_service.dart';
import '../services/vault_service.dart';

class ReconcileScreen extends StatefulWidget {
  final double expectedPocket;
  const ReconcileScreen({super.key, required this.expectedPocket});

  @override
  State<ReconcileScreen> createState() => _ReconcileScreenState();
}

class _ReconcileScreenState extends State<ReconcileScreen> {
  final _actualCtrl = TextEditingController();
  final _noteCtrl = TextEditingController(text: 'جرد أسبوعي');
  bool _recordDiff = true;
  bool _saving = false;
  final List<String> _reasons = ['فكّة / باقي صغير', 'مواصلات سريعة', 'أكل / طلب منسي', 'خطأ عدّ'];

  double get _actual => double.tryParse(_actualCtrl.text.trim()) ?? 0;
  double get _diff => widget.expectedPocket - _actual;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await VaultService.performReconciliation(
        actualPocket: _actual,
        note: _noteCtrl.text.trim(),
        recordDiff: _recordDiff,
      );
      SoundService.playSuccess();
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(formatArabicError(e)), backgroundColor: AppTheme.coral),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final diff = _diff;
    final color = diff == 0
        ? AppTheme.primary
        : (diff > 0 ? AppTheme.coral : AppTheme.honey);
    final soft = diff == 0
        ? AppTheme.primarySoft
        : (diff > 0 ? AppTheme.coralSoft : AppTheme.honeySoft);

    return Scaffold(
      appBar: AppBar(title: const Text('جرد جيبي الشخصي')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(
          children: [
            Card(
              color: AppTheme.skySoft,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text('المفروض يكون معاك حسب التسجيل',
                        style: TextStyle(color: AppTheme.textMuted)),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.expectedPocket.toStringAsFixed(2)} ج.م',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.sky,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _actualCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'كام معاك فعلياً في جيبك دلوقتي؟',
                prefixIcon: Icon(Icons.payments_outlined),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _reasons
                  .map((r) => ActionChip(
                        label: Text(r, style: const TextStyle(fontSize: 12)),
                        onPressed: () => setState(() => _noteCtrl.text = r),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'سبب الفرق / ملاحظة الجرد',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: soft,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      diff == 0
                          ? 'مظبوط بالملي!'
                          : (diff > 0 ? 'عجز / منسي' : 'زيادة في الجيب'),
                      style: TextStyle(color: color, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${diff.abs().toStringAsFixed(2)} ج.م',
                      style: TextStyle(
                          color: color, fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
            SwitchListTile(
              value: _recordDiff,
              onChanged: (v) => setState(() => _recordDiff = v),
              title: const Text('تسوية الفرق تلقائياً كـ "منسي / غير مسجل"'),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                ),
                child: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('حفظ الجرد',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
