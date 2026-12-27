import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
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
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.danger),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final diff = _diff;
    final statusColor = diff == 0
        ? AppTheme.primary
        : (diff > 0 ? AppTheme.danger : AppTheme.gold);

    return Scaffold(
      appBar: AppBar(title: const Text('تصفية وجرد الجيب')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'الرصيد المسجل المفروض يكون معاك',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.expectedPocket.toStringAsFixed(2)} ج.م',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.indigo,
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
                prefixIcon: Icon(Icons.payments_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'ملاحظة الجرد',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: statusColor.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      diff == 0
                          ? 'مظبوط بالملي!'
                          : (diff > 0 ? 'عجز / مصروف منسي' : 'زيادة في الجيب'),
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${diff.abs().toStringAsFixed(2)} ج.م',
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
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
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                ),
                child: _saving
                    ? const CircularProgressIndicator(color: Colors.black)
                    : const Text(
                        'حفظ الجرد وإرسال التقرير للأدمن',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
