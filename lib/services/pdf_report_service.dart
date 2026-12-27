import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

/// خدمة إنشاء تقارير PDF عربية احترافية ومنسقة يوم بيوم
///
/// مفيش أي خط من النت: الخطوط (Cairo) ثابتة وجوه التطبيق في assets/fonts.
/// مفيش Printing.sharePdf: بنحفظ الملف في مجلد مؤقت وبنشاركه بـ share_plus.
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

  /// يبني ملف PDF مفصل يوم بيوم، يحفظه في مجلد مؤقت، وبعدين يفتح شاشة المشاركة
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
      debugPrint('[PDF] $step');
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
      mark('building');
      final bytes = await _buildPdfBytes(args)
          .timeout(const Duration(seconds: 10), onTimeout: () {
        throw Exception('بناء الـPDF خد أكتر من ١٠ ثواني');
      });
      mark('pdf_built bytes=${bytes.length}');

      mark('writing_temp_file');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/khaznetna_report.pdf');
      await file.writeAsBytes(bytes, flush: true);
      mark('written ${file.path}');
      await _writeLog(log);

      mark('sharing');
      await Share.shareXFiles([XFile(file.path)], text: 'تقرير خزنتنا');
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
/// مش موجود في الخط بيتشال، عشان مكتبة pdf متقعش على العربي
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

/// خلية جدول بسيطة: نص جوه Expanded — بدون أي pw.Table
pw.Widget _pdfCell(
  String text, {
  int flex = 1,
  bool bold = false,
  double size = 9,
  PdfColor? color,
  pw.TextAlign align = pw.TextAlign.center,
}) {
  return pw.Expanded(
    flex: flex,
    child: pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: size,
          color: color ?? PdfColors.black,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    ),
  );
}

/// صف جدول بسيط: pw.Row مباشرة — بدون أي pw.Table
pw.Widget _pdfRow(
  List<pw.Widget> cells, {
  PdfColor? background,
  PdfColor? borderColor,
}) {
  return pw.Container(
    decoration: pw.BoxDecoration(
      color: background,
      border: pw.Border(
        bottom: pw.BorderSide(color: borderColor ?? PdfColors.grey400, width: 0.4),
      ),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: cells,
    ),
  );
}

/// يبني ملف الـPDF (نفس أعمدة ومعلومات تقرير v1.4، بس بدون pw.Table)
Future<Uint8List> _buildPdfBytes(Map<String, dynamic> args) async {
  debugPrint('[PDF] 1) load static fonts from assets');
  final fontRegular = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
  final fontBold = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Bold.ttf'));

  final title = _cleanPdfText(args['title'], fallback: 'تقرير');
  final from = DateTime.parse(args['from'] as String);
  final to = DateTime.parse(args['to'] as String);
  final transactions = (args['transactions'] as List).cast<Map<String, dynamic>>();
  final vaultAudit = args['vaultAudit'] as Map<String, dynamic>?;
  final rawMemberName = args['memberName'] as String?;
  final memberName = rawMemberName == null ? null : _cleanPdfText(rawMemberName);
  final memberPocketNow = args['memberPocketNow'] as double?;

  final df = DateFormat('yyyy/MM/dd');
  final fmt = NumberFormat('#,##0.##', 'en_US');

  final primary = PdfColor.fromHex('#3E8E68');
  final softBg = PdfColor.fromHex('#F0F5F1');
  final border = PdfColor.fromHex('#D3E0D6');
  final textDark = PdfColor.fromHex('#1F2E26');
  final coral = PdfColor.fromHex('#D96459');

  debugPrint('[PDF] 2) group ${transactions.length} transactions by day');
  final grouped = <String, List<Map<String, dynamic>>>{};
  for (final tx in transactions) {
    final dateKey = _cleanPdfText(tx['tx_date'], fallback: '');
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

  debugPrint('[PDF] 3) build document (${sortedDays.length} days)');
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold),
  );

  final summaryChildren = <pw.Widget>[
    pw.Text(
      memberName != null ? 'ملخص حساب: $memberName' : 'ملخص الخزنة الكامل للفترة',
      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: primary),
    ),
    pw.SizedBox(height: 6),
  ];

  final summaryLines = <String>[
    if (memberName == null) 'الإيداعات للخزنة: ${fmt.format(totalDeposits)} ج.م',
    'المسحوب للجيوب: ${fmt.format(totalWithdraw)} ج.م',
    'إجمالي المصاريف: ${fmt.format(totalExpense)} ج.م',
    'المرتجع للخزنة: ${fmt.format(totalReturn)} ج.م',
    if (vaultAudit != null) 'المفروض في الخزنة الآن: ${fmt.format(vaultAudit['vault_now'])} ج.م',
    if (vaultAudit != null) 'المفروض في جيوب الأفراد: ${fmt.format(vaultAudit['pockets_now'])} ج.م',
    if (memberPocketNow != null) 'المتبقي في جيبه الآن: ${fmt.format(memberPocketNow)} ج.م',
  ];
  for (final line in summaryLines) {
    summaryChildren.add(pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Text(line, style: const pw.TextStyle(fontSize: 10)),
    ));
  }

  final byPerson = vaultAudit == null
      ? const <dynamic>[]
      : (vaultAudit['by_person'] as List?) ?? const <dynamic>[];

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
                  'خزنتنا — $title',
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

        // ملخص الفترة
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: softBg,
            borderRadius: pw.BorderRadius.circular(10),
            border: pw.Border.all(color: border),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: summaryChildren,
          ),
        ),

        // ملخص كل فرد
        if (byPerson.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          pw.Text(
            'ملخص كل فرد في الفترة',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: textDark),
          ),
          pw.SizedBox(height: 6),
          _pdfRow(
            [
              _pdfCell('الاسم', bold: true, color: PdfColors.white, align: pw.TextAlign.right),
              _pdfCell('سحب', bold: true, color: PdfColors.white),
              _pdfCell('صرف', bold: true, color: PdfColors.white),
              _pdfCell('رجّع', bold: true, color: PdfColors.white),
              _pdfCell('المتبقي بجيبه الآن', flex: 2, bold: true, color: PdfColors.white),
            ],
            background: primary,
            borderColor: primary,
          ),
          ...byPerson.map((p) => _pdfRow([
                _pdfCell(_cleanPdfText(p['full_name']), align: pw.TextAlign.right),
                _pdfCell('${fmt.format(p['withdrawn'])} ج'),
                _pdfCell('${fmt.format(p['spent'])} ج'),
                _pdfCell('${fmt.format(p['returned'])} ج'),
                _pdfCell('${fmt.format(p['current_pocket'])} ج', flex: 2),
              ])),
        ],

        // التفاصيل اليومية
        pw.SizedBox(height: 16),
        pw.Text(
          'التفاصيل اليومية (كل يوم منفصل)',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: textDark),
        ),
        pw.SizedBox(height: 6),
        if (sortedDays.isEmpty)
          pw.Text('لا توجد عمليات مسجلة في هذه الفترة.', style: const pw.TextStyle(fontSize: 10))
        else
          ...sortedDays.expand((day) {
            final list = grouped[day]!;
            final daySpent = list
                .where((t) => t['type'] == 'expense' || t['type'] == 'reconcile_diff')
                .fold<double>(0, (s, t) => s + ((t['amount'] as num?)?.toDouble() ?? 0));

            return <pw.Widget>[
              pw.Container(
                margin: const pw.EdgeInsets.only(top: 10),
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: pw.BoxDecoration(
                  color: softBg,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: border, width: 0.6),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'يوم: ${_cleanPdfText(day)}',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10.5,
                        color: primary,
                      ),
                    ),
                    pw.Text(
                      'صرف اليوم: ${fmt.format(daySpent)} ج.م',
                      style: pw.TextStyle(
                        fontSize: 9.5,
                        color: coral,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              _pdfRow(
                [
                  _pdfCell('الشخص', bold: true, color: textDark, align: pw.TextAlign.right),
                  _pdfCell('نوع العملية', flex: 2, bold: true, color: textDark),
                  _pdfCell('التصنيف', flex: 2, bold: true, color: textDark),
                  _pdfCell('الملاحظة', flex: 2, bold: true, color: textDark),
                  _pdfCell('المبلغ', bold: true, color: textDark),
                ],
                background: PdfColors.grey200,
              ),
              ...list.map((tx) => _pdfRow([
                    _pdfCell(_cleanPdfText(tx['person_name']), align: pw.TextAlign.right),
                    _pdfCell(
                      PdfReportService._typeLabel(_cleanPdfText(tx['type'], fallback: '')),
                      flex: 2,
                    ),
                    _pdfCell(_cleanPdfText(tx['categories']?['name_ar']), flex: 2),
                    _pdfCell(_cleanPdfText(tx['note']), flex: 2),
                    _pdfCell('${fmt.format(tx['amount'] ?? 0)} ج'),
                  ])),
            ];
          }),
      ],
    ),
  );

  debugPrint('[PDF] 4) save bytes');
  final bytes = await doc.save();
  debugPrint('[PDF] 5) done, ${bytes.length} bytes');
  return bytes;
}
