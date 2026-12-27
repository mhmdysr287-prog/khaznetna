import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// خدمة إنشاء تقارير PDF عربية احترافية ومنسقة يوم بيوم
class PdfReportService {
  /// آخر سطور اللوج — بتتعرض في رسالة الخطأ لو التصدير فشل
  static final List<String> lastLog = <String>[];

  static String _typeLabel(String t) {
    switch (t) {
      case 'deposit':
        return 'إيداع للخزنة';
      case 'withdraw':
        return 'سحب للجيب';
      case 'expense':
        return 'مصروف';
      case 'return_to_vault':
        return 'إرجاع للخزنة';
      case 'reconcile_diff':
        return 'فرق جرد';
      case 'transfer_in':
        return 'تحويل وارد';
      case 'transfer_out':
        return 'تحويل صادر';
      case 'zero_spend':
        return 'بدون مصاريف';
      default:
        return t;
    }
  }

  /// يبني ويفتح نافذة معاينة/مشاركة/حفظ ملف PDF مفصل يوم بيوم
  static Future<void> shareDetailedReport({
    required String title,
    required DateTime from,
    required DateTime to,
    required List<Map<String, dynamic>> transactions,
    Map<String, dynamic>? vaultAudit,
    String? memberName,
    double? memberPocketNow,
  }) async {
    final log = <String>[];
    lastLog.clear();
    void mark(String step) {
      final line = '${DateTime.now().toIso8601String()} | $step';
      log.add(line);
      lastLog.add(line);
    }

    mark('start');
    // فرصة للواجهة ترسم مؤشر التحميل قبل ما نبدأ نبني
    await Future.delayed(const Duration(milliseconds: 100));

    final args = <String, dynamic>{
      'title': title,
      'from': from.toIso8601String(),
      'to': to.toIso8601String(),
      'transactions': transactions,
      'vaultAudit': vaultAudit,
      'memberName': memberName,
      'memberPocketNow': memberPocketNow,
    };

    try {
      final bytes = await _buildPdfBytes(args)
          .timeout(const Duration(seconds: 10), onTimeout: () {
        throw Exception('بناء الـPDF خد أكتر من ١٠ ثواني');
      });
      mark('pdf_built bytes=${bytes.length}');

      final df = DateFormat('yyyy/MM/dd');
      final safeName =
          'khaznetna_${df.format(from).replaceAll('/', '-')}_to_${df.format(to).replaceAll('/', '-')}.pdf';

      await _writeLog(log);
      mark('sharing');
      await Printing.sharePdf(bytes: bytes, filename: safeName);
      mark('share_returned');
      await _writeLog(log);
    } catch (e) {
      mark('error: $e');
      await _writeLog(log);
      rethrow;
    }
  }

  /// بيكتب اللوج في ملف مؤقت بصمت — عشان لو التطبيق علّق نعرف وقف فين
  static Future<void> _writeLog(List<String> log) async {
    try {
      final dir = await getTemporaryDirectory();
      final lf = File('${dir.path}/khaznetna_export_log.txt');
      await lf.writeAsString(log.join('\n'), flush: true);
    } catch (_) {}
  }
}

/// بينضف النص قبل ما يدخل الـPDF: الفاضي/null يبقى — وأي رمز أو إيموجي
/// مش موجود في الخط (زي الإيموجي) بيتشال، عشان مكتبة pdf متقعش على العربي
String _cleanPdfText(Object? value, {String fallback = '—'}) {
  final raw = (value ?? '').toString();
  final buf = StringBuffer();
  for (final r in raw.runes) {
    if (r == 0x0A || r == 0x0D || r == 0x09) {
      buf.write(' ');
      continue;
    }
    if (r < 0x20) continue;
    if (r <= 0x7E) {
      buf.writeCharCode(r);
      continue;
    }
    if (r >= 0x0600 && r <= 0x06FF) {
      buf.writeCharCode(r);
      continue;
    }
    if (r >= 0x0750 && r <= 0x077F) {
      buf.writeCharCode(r);
      continue;
    }
    if (r >= 0xFB50 && r <= 0xFDFF) {
      buf.writeCharCode(r);
      continue;
    }
    if (r >= 0xFE70 && r <= 0xFEFF) {
      buf.writeCharCode(r);
      continue;
    }
    if (r == 0x2013 || r == 0x2014 || r == 0x00A0 || r == 0x2022) {
      buf.writeCharCode(r);
      continue;
    }
    // أي حاجة تانية (إيموجي/رموز مش مدعومة) بتتشال
  }
  final out = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  return out.isEmpty ? fallback : out;
}

/// يبني ملف الـPDF (نفس رسم v1.4 بالحرف)
Future<Uint8List> _buildPdfBytes(Map<String, dynamic> args) async {
  // خطوط ثابتة (Static TTF، مش Variable) من داخل التطبيق — مفيش أي طلب نت
  final fontRegular = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
  final fontBold = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
  final title = args['title'] as String;
  final from = DateTime.parse(args['from'] as String);
  final to = DateTime.parse(args['to'] as String);
  final transactions = (args['transactions'] as List).cast<Map<String, dynamic>>();
  final vaultAudit = args['vaultAudit'] as Map<String, dynamic>?;
  final memberName = args['memberName'] as String?;
  final memberPocketNow = args['memberPocketNow'] as double?;
    final df = DateFormat('yyyy/MM/dd');
    final fmt = NumberFormat('#,##0.##', 'en_US');

    final primary = PdfColor.fromHex('#3E8E68');
    final softBg = PdfColor.fromHex('#F0F5F1');
    final border = PdfColor.fromHex('#D3E0D6');
    final textDark = PdfColor.fromHex('#1F2E26');
    final coral = PdfColor.fromHex('#D96459');

    // Group transactions by date (tx_date)
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final tx in transactions) {
      final dateKey = (tx['tx_date'] ?? '').toString();
      grouped.putIfAbsent(dateKey, () => []).add(tx);
    }
    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    double totalDeposits = 0, totalWithdraw = 0, totalExpense = 0, totalReturn = 0;
    for (final tx in transactions) {
      final amt = (tx['amount'] as num?)?.toDouble() ?? 0;
      switch (tx['type']) {
        case 'deposit':
          totalDeposits += amt;
          break;
        case 'withdraw':
          totalWithdraw += amt;
          break;
        case 'expense':
        case 'reconcile_diff':
          totalExpense += amt;
          break;
        case 'return_to_vault':
          totalReturn += amt;
          break;
      }
    }

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        maxPages: 100,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(24),
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 10),
          decoration: pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: primary, width: 1.5)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'خزنتنا — ${_cleanPdfText(title)}',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: primary,
                    ),
                  ),
                  pw.Text(
                    'الفترة: من ${df.format(from)} إلى ${df.format(to)}',
                    style: pw.TextStyle(fontSize: 10, color: textDark),
                  ),
                ],
              ),
              pw.Text(
                'تاريخ الإصدار: ${df.format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerLeft,
          child: pw.Text(
            'صفحة ${ctx.pageNumber} من ${ctx.pagesCount} — تقرير خزنتنا',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (ctx) => [
          pw.SizedBox(height: 10),
          // Summary Box
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: softBg,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: border),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  memberName != null
                      ? 'ملخص حساب: ${_cleanPdfText(memberName)}'
                      : 'ملخص الخزنة الكامل للفترة',
                  style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: primary),
                ),
                pw.SizedBox(height: 6),
                pw.Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    if (memberName == null)
                      pw.Text('الإيداعات للخزنة: ${fmt.format(totalDeposits)} ج.م', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('المسحوب للجيوب: ${fmt.format(totalWithdraw)} ج.م', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('إجمالي المصاريف: ${fmt.format(totalExpense)} ج.م',
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: coral)),
                    pw.Text('المرتجع للخزنة: ${fmt.format(totalReturn)} ج.م', style: const pw.TextStyle(fontSize: 10)),
                    if (vaultAudit != null) ...[
                      pw.Text('المفروض في الخزنة الآن: ${fmt.format(vaultAudit['vault_now'])} ج.م',
                          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: primary)),
                      pw.Text('المفروض في جيوب الأفراد: ${fmt.format(vaultAudit['pockets_now'])} ج.م',
                          style: const pw.TextStyle(fontSize: 10)),
                    ],
                    if (memberPocketNow != null)
                      pw.Text('المتبقي في جيبه الآن: ${fmt.format(memberPocketNow)} ج.م',
                          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: primary)),
                  ],
                ),
              ],
            ),
          ),

          // Per-Person Breakdown (only in full vault report)
          if (vaultAudit != null && (vaultAudit['by_person'] as List).isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('ملخص كل فرد في الفترة',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: textDark)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 10),
              headerDecoration: pw.BoxDecoration(color: primary),
              cellStyle: const pw.TextStyle(fontSize: 9.5),
              border: pw.TableBorder.all(color: border, width: 0.5),
              cellAlignment: pw.Alignment.centerRight,
              headers: ['الاسم', 'سحب', 'صرف', 'رجّع', 'المتبقي بجيبه الآن'],
              data: (vaultAudit['by_person'] as List)
                  .map((p) => [
                        _cleanPdfText(p['full_name']),
                        '${fmt.format(p['withdrawn'])} ج',
                        '${fmt.format(p['spent'])} ج',
                        '${fmt.format(p['returned'])} ج',
                        '${fmt.format(p['current_pocket'])} ج',
                      ])
                  .toList(),
            ),
          ],

          // Day-by-Day Separated Tables
          pw.SizedBox(height: 16),
          pw.Text('التفاصيل اليومية (كل يوم منفصل)',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: textDark)),
          pw.SizedBox(height: 6),
          if (sortedDays.isEmpty)
            pw.Text('لا توجد عمليات مسجلة في هذه الفترة.', style: const pw.TextStyle(fontSize: 10))
          else
            ...sortedDays.map((day) {
              final list = grouped[day]!;
              final daySpent = list
                  .where((t) => t['type'] == 'expense' || t['type'] == 'reconcile_diff')
                  .fold<double>(0, (s, t) => s + ((t['amount'] as num?)?.toDouble() ?? 0));

              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 12),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: double.infinity,
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: pw.BoxDecoration(
                        color: softBg,
                        borderRadius: const pw.BorderRadius.vertical(top: pw.Radius.circular(6)),
                        border: pw.Border.all(color: border, width: 0.6),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('يوم: $day',
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: primary)),
                          pw.Text('صرف اليوم: ${fmt.format(daySpent)} ج.م',
                              style: pw.TextStyle(fontSize: 9.5, color: coral, fontWeight: pw.FontWeight.bold)),
                        ],
                      ),
                    ),
                    pw.TableHelper.fromTextArray(
                      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: textDark),
                      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
                      cellStyle: const pw.TextStyle(fontSize: 9),
                      border: pw.TableBorder.all(color: border, width: 0.5),
                      cellAlignment: pw.Alignment.centerRight,
                      headers: ['الشخص', 'نوع العملية', 'التصنيف', 'الملاحظة', 'المبلغ'],
                      data: list.map((tx) {
                        final cat = _cleanPdfText(tx['categories']?['name_ar']);
                        final note = _cleanPdfText(tx['note']);
                        return [
                          _cleanPdfText(tx['person_name']),
                          PdfReportService._typeLabel((tx['type'] ?? '').toString()),
                          cat,
                          note,
                          '${fmt.format(tx['amount'] ?? 0)} ج',
                        ];
                      }).toList(),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );

  return doc.save();
}
