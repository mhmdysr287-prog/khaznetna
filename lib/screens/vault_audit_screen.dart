import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/error_ar.dart';
import '../core/theme.dart';
import '../services/pdf_report_service.dart';
import '../services/sound_service.dart';
import '../services/vault_service.dart';

/// شاشة جرد الخزنة الشامل لفترة محددة (من تاريخ إلى تاريخ) — للأدمن فقط
class VaultAuditScreen extends StatefulWidget {
  const VaultAuditScreen({super.key});

  @override
  State<VaultAuditScreen> createState() => _VaultAuditScreenState();
}

class _VaultAuditScreenState extends State<VaultAuditScreen> {
  DateTime _from = DateTime.now().subtract(const Duration(days: 30));
  DateTime _to = DateTime.now();
  bool _loading = true;
  bool _exportingPdf = false;
  Map<String, dynamic>? _audit;
  List<Map<String, dynamic>> _txs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        VaultService.getVaultAudit(_from, _to),
        VaultService.getTransactionsInRange(_from, _to),
      ]);
      if (!mounted) return;
      setState(() {
        _audit = results[0] as Map<String, dynamic>;
        _txs = results[1] as List<Map<String, dynamic>>;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatArabicError(e)), backgroundColor: AppTheme.coral),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate(bool isFrom) async {
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      initialDate: isFrom ? _from : _to,
    );
    if (d == null) return;
    setState(() {
      if (isFrom) {
        _from = d;
        if (_from.isAfter(_to)) _to = _from;
      } else {
        _to = d;
        if (_to.isBefore(_from)) _from = _to;
      }
    });
    _load();
  }


  Future<void> _exportPdf() async {
    if (_audit == null) return;
    setState(() => _exportingPdf = true);
    SoundService.playTap();
    try {
      final path = await PdfReportService.shareDetailedReport(
        title: 'جرد الخزنة الشامل',
        from: _from,
        to: _to,
        transactions: _txs,
        vaultAudit: _audit,
      );
      if (!mounted) return;
      await _showSavedDialog(path);
    } catch (e) {
      if (mounted) {
        final last = PdfReportService.lastLog.isNotEmpty
            ? PdfReportService.lastLog.last
            : e.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 10),
            content: Text('تعذر تصدير الـPDF: ${formatArabicError(e)}\n$last'),
            backgroundColor: AppTheme.coral,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Future<void> _showSavedDialog(String path) async {
    final name = path.split('/').last;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تم حفظ تقرير الجرد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('اسم الملف: $name'),
            const SizedBox(height: 8),
            Text('المكان: $path', style: const TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: path));
              Navigator.pop(ctx);
            },
            child: const Text('نسخ المسار'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('تم'),
          ),
        ],
      ),
    );
  }

  void _copyReport() {
    if (_audit == null) return;
    final fmt = NumberFormat('#,##0.##', 'en_US');
    final df = DateFormat('yyyy/MM/dd');
    final buf = StringBuffer();
    buf.writeln('تقرير جرد خزنتنا');
    buf.writeln('الفترة: من ${df.format(_from)} إلى ${df.format(_to)}');
    buf.writeln('--------------------');
    buf.writeln('إجمالي الإيداعات للخزنة: ${fmt.format(_audit!['deposits'])} ج.م');
    buf.writeln('إجمالي المسحوب للجيوب: ${fmt.format(_audit!['withdraws'])} ج.م');
    buf.writeln('إجمالي المصاريف الفعلية: ${fmt.format(_audit!['expenses'])} ج.م');
    buf.writeln('إجمالي المرتجع للخزنة: ${fmt.format(_audit!['returns'])} ج.م');
    buf.writeln('المفروض في الخزنة الآن: ${fmt.format(_audit!['vault_now'])} ج.م');
    buf.writeln('المفروض في جيوب الأفراد: ${fmt.format(_audit!['pockets_now'])} ج.م');
    buf.writeln('إجمالي السيولة الكلية: ${fmt.format(_audit!['total_liquid_now'])} ج.م');
    buf.writeln('--------------------');
    buf.writeln('تفصيل كل فرد:');
    for (final p in (_audit!['by_person'] as List)) {
      buf.writeln(
          '- ${p['full_name']}: سحب ${fmt.format(p['withdrawn'])} | صرف ${fmt.format(p['spent'])} | رجّع ${fmt.format(p['returned'])} | بجيبه ${fmt.format(p['current_pocket'])} ج');
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ تقرير الجرد المنظم — جاهز للّصق أو الحفظ')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');
    final fmt = NumberFormat('#,##0.##', 'en_US');

    return Scaffold(
      appBar: AppBar(
        title: const Text('جرد الخزنة الشامل'),
        actions: [
          IconButton(
            tooltip: 'تصدير PDF يوم بيوم',
            icon: _exportingPdf
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.picture_as_pdf_rounded, color: AppTheme.coral),
            onPressed: _exportingPdf ? null : _exportPdf,
          ),
          IconButton(
            tooltip: 'نسخ التقرير',
            icon: const Icon(Icons.copy_all_rounded, color: AppTheme.primary),
            onPressed: _copyReport,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDate(true),
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text('من: ${df.format(_from)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDate(false),
                    icon: const Icon(Icons.event_rounded, size: 16),
                    label: Text('إلى: ${df.format(_to)}'),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ActionChip(
                  label: const Text('آخر 7 أيام'),
                  onPressed: () {
                    setState(() {
                      _to = DateTime.now();
                      _from = _to.subtract(const Duration(days: 7));
                    });
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: const Text('آخر 30 يوم'),
                  onPressed: () {
                    setState(() {
                      _to = DateTime.now();
                      _from = _to.subtract(const Duration(days: 30));
                    });
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: const Text('الشهر الحالي'),
                  onPressed: () {
                    final now = DateTime.now();
                    setState(() {
                      _from = DateTime(now.year, now.month, 1);
                      _to = now;
                    });
                    _load();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading || _audit == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        color: AppTheme.primarySoft,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              const Text('ملخص حركة الخزنة للفترة',
                                  style: TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 10),
                              _row('إجمالي الإيداعات', _audit!['deposits'], AppTheme.primary, fmt),
                              _row('المسحوب للجيوب', _audit!['withdraws'], AppTheme.honey, fmt),
                              _row('المصروف الفعلي', _audit!['expenses'], AppTheme.coral, fmt),
                              _row('المرتجع للخزنة', _audit!['returns'], AppTheme.sky, fmt),
                              const Divider(),
                              _row('المفروض في الخزنة الآن', _audit!['vault_now'], AppTheme.textMain, fmt, bold: true),
                              _row('المفروض في جيوب الأفراد', _audit!['pockets_now'], AppTheme.textMain, fmt, bold: true),
                              _row('إجمالي السيولة الكلية', _audit!['total_liquid_now'], AppTheme.primary, fmt, bold: true),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('كشف مفصل لكل فرد',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      ...(_audit!['by_person'] as List).map((p) => Card(
                            child: ListTile(
                              title: Text(p['full_name'] ?? '',
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                              subtitle: Text(
                                'سحب: ${fmt.format(p['withdrawn'])}  •  صرف: ${fmt.format(p['spent'])}  •  رجّع: ${fmt.format(p['returned'])}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                '${fmt.format(p['current_pocket'])} ج',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900, color: AppTheme.sky),
                              ),
                            ),
                          )),
                      const SizedBox(height: 14),
                      const Text('المصاريف حسب التصنيف',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      ...(_audit!['by_category'] as List).map((c) => Card(
                            child: ListTile(
                              title: Text(c['category_name'] ?? ''),
                              trailing: Text(
                                '${fmt.format(c['total_amount'])} ج.م',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, color: AppTheme.coral),
                              ),
                            ),
                          )),
                      const SizedBox(height: 14),
                      Text('سجل العمليات التفصيلي (${_txs.length})',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      ..._txs.map((tx) {
                        final cat = tx['categories']?['name_ar'] as String?;
                        return Card(
                          child: ListTile(
                            dense: true,
                            title: Text('${tx['person_name']} — ${_label(tx['type'])}'),
                            subtitle: Text(
                                '${cat != null ? '$cat • ' : ''}${tx['note'] ?? ''} (${tx['tx_date']})'),
                            trailing: Text(
                              '${fmt.format(tx['amount'])} ج',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, dynamic val, Color color, NumberFormat fmt,
      {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
          Text('${fmt.format(val)} ج.م',
              style: TextStyle(
                  color: color,
                  fontWeight: bold ? FontWeight.w900 : FontWeight.w700)),
        ],
      ),
    );
  }

  String _label(String t) {
    switch (t) {
      case 'deposit': return 'إيداع';
      case 'withdraw': return 'سحب';
      case 'expense': return 'مصروف';
      case 'return_to_vault': return 'إرجاع';
      case 'reconcile_diff': return 'فرق جرد';
      case 'transfer_in': return 'تحويل وارد';
      case 'transfer_out': return 'تحويل صادر';
      case 'zero_spend': return 'مفيش مصاريف';
      default: return t;
    }
  }
}
