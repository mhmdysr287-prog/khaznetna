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
/// تعمل في Isolate منفصل (compute) حتى لا تتجمد الواجهة أو يغلق التطبيق (ANR)
class PdfReportService {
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

  /// يحمل خط ثابت من assets (يفضّل Amiri الثابت، وإلا Cairo)
  static Future<Map<String, Uint8List>> _loadFontBytes() async {
    Future<Uint8List> loadFirst(List<String> paths) async {
      for (final p in paths) {
        try {
          final data = await rootBundle.load(p);
          return data.buffer.asUint8List();
        } catch (_) {}
      }
      throw Exception('لم يتم العثور على ملف الخط العربي داخل assets/fonts/');
    }

    final regular = await loadFirst([
      'assets/fonts/Amiri-Regular.ttf',
      'assets/fonts/Cairo-Regular.ttf',
    ]);
    final bold = await loadFirst([
      'assets/fonts/Amiri-Bold.ttf',
      'assets/fonts/Cairo-Bold.ttf',
      'assets/fonts/Amiri-Regular.ttf',
      'assets/fonts/Cairo-Regular.ttf',
    ]);
    return {'regular': regular, 'bold': bold};
  }

  /// يبني ملف PDF يوم بيوم في الخلفية ثم يحفظه ويشاركه بأمان عبر share_plus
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

    try {
      mark('start');
      await Future.delayed(const Duration(milliseconds: 80));

      mark('loading_fonts');
      final fonts = await _loadFontBytes();

      // تحويل البيانات إلى JSON-safe Maps قبل تمريرها لـ compute isolate
      final safeTx = transactions.map((tx) {
        final cat = tx['categories'];
        return <String, dynamic>{
          'tx_date': tx['tx_date']?.toString() ?? '',
          'person_name': tx['person_name']?.toString() ?? '',
          'type': tx['type']?.toString() ?? '',
          'note': tx['note']?.toString() ?? '',
          'amount': _toDouble(tx['amount']),
          'category_name': cat is Map ? (cat['name_ar']?.toString() ?? '—') : '—',
        };
      }).toList();

      final safeByPerson = <Map<String, dynamic>>[];
      if (vaultAudit != null && vaultAudit['by_person'] is List) {
        for (final p in (vaultAudit['by_person'] as List)) {
          if (p is Map) {
            safeByPerson.add({
              'full_name': p['full_name']?.toString() ?? '—',
              'withdrawn': _toDouble(p['withdrawn']),
              'spent': _toDouble(p['spent']),
              'returned': _toDouble(p['returned']),
              'current_pocket': _toDouble(p['current_pocket']),
            });
          }
        }
      }

      final args = <String, dynamic>{
        'title': title,
        'from': from.toIso8601String(),
        'to': to.toIso8601String(),
        'transactions': safeTx,
        'hasVaultAudit': vaultAudit != null,
        'vaultNow': _toDouble(vaultAudit?['vault_now']),
        'pocketsNow': _toDouble(vaultAudit?['pockets_now']),
        'byPerson': safeByPerson,
        'memberName': memberName,
        'memberPocketNow': memberPocketNow,
        'fontRegular': fonts['regular']!,
        'fontBold': fonts['bold']!,
      };

      mark('building_in_isolate');
      final bytes = await compute(_buildPdfBytesIsolate, args);
      mark('pdf_built bytes=${bytes.length}');

      mark('writing_temp_file');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/khaznetna_report.pdf');
      await file.writeAsBytes(bytes, flush: true);
      mark('written ${file.path}');

      mark('sharing');
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf', name: 'khaznetna_report.pdf')],
        text: 'تقرير خزنتنا',
      );
      mark('share_done');
    } catch (e, st) {
      mark('error: $e');
      debugPrint('[PDF] stack: $st');
      rethrow;
    }
  }
}

double _toDouble(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

String _cleanPdfText(Object? value, {String fallback = '—'}) {
  final raw = (value ?? '').toString();
  final buf = StringBuffer();
  for (final r in raw.runes) {
    if (r == 0x0A || r == 0x0D || r == 0x09) {
      buf.write(' ');
      continue;
    }
    if (r < 0x20) continue;
    if ((r <= 0x7E) ||
        (r >= 0x0600 && r <= 0x06FF) ||
        (r >= 0x0750 && r <= 0x077F) ||
        (r >= 0xFB50 && r <= 0xFDFF) ||
        (r >= 0xFE70 && r <= 0xFEFF) ||
        r == 0x2013 ||
        r == 0x2014 ||
        r == 0x00A0 ||
        r == 0x2022) {
      buf.writeCharCode(r);
    }
  }
  final out = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  return out.isEmpty ? fallback : out;
}

pw.Widget _cell(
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
        maxLines: 3,
        style: pw.TextStyle(
          fontSize: size,
          color: color ?? PdfColors.black,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    ),
  );
}

pw.Widget _row(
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

/// دالة علوية (Top-level) لكي تعمل داخل compute() Isolate بدون تجميد التطبيق
Future<Uint8List> _buildPdfBytesIsolate(Map<String, dynamic> args) async {
  final regBytes = args['fontRegular'] as Uint8List;
  final boldBytes = args['fontBold'] as Uint8List;
  final fontRegular = pw.Font.ttf(regBytes.buffer.asByteData());
  final fontBold = pw.Font.ttf(boldBytes.buffer.asByteData());

  final title = _cleanPdfText(args['title'], fallback: 'تقرير');
  final from = DateTime.parse(args['from'] as String);
  final to = DateTime.parse(args['to'] as String);
  final transactions = (args['transactions'] as List).cast<Map<String, dynamic>>();
  final hasVaultAudit = args['hasVaultAudit'] as bool;
  final vaultNow = args['vaultNow'] as double;
  final pocketsNow = args['pocketsNow'] as double;
  final byPerson = (args['byPerson'] as List).cast<Map<String, dynamic>>();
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

  final grouped = <String, List<Map<String, dynamic>>>{};
  for (final tx in transactions) {
    final dateKey = _cleanPdfText(tx['tx_date'], fallback: '');
    grouped.putIfAbsent(dateKey, () => []).add(tx);
  }
  final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

  double totalDeposits = 0, totalWithdraw = 0, totalExpense = 0, totalReturn = 0;
  for (final tx in transactions) {
    final amt = _toDouble(tx['amount']);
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

  final summaryLines = <String>[
    if (memberName == null) 'الإيداعات للخزنة: ${fmt.format(totalDeposits)} ج.م',
    'المسحوب للجيوب: ${fmt.format(totalWithdraw)} ج.م',
    'إجمالي المصاريف: ${fmt.format(totalExpense)} ج.م',
    'المرتجع للخزنة: ${fmt.format(totalReturn)} ج.م',
    if (hasVaultAudit) 'المفروض في الخزنة الآن: ${fmt.format(vaultNow)} ج.م',
    if (hasVaultAudit) 'المفروض في جيوب الأفراد: ${fmt.format(pocketsNow)} ج.م',
    if (memberPocketNow != null) 'المتبقي في جيبه الآن: ${fmt.format(memberPocketNow)} ج.م',
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 100,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.all(24),
      header: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: primary, width: 1.5)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'خزنتنا — $title',
                    style: pw.TextStyle(
                      fontSize: 15,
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
            ),
            pw.Text(
              'تاريخ الإصدار: ${df.format(DateTime.now())}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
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
            children: [
              pw.Text(
                memberName != null ? 'ملخص حساب: $memberName' : 'ملخص الخزنة الكامل للفترة',
                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: primary),
              ),
              pw.SizedBox(height: 6),
              ...summaryLines.map(
                (line) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 3),
                  child: pw.Text(line, style: const pw.TextStyle(fontSize: 10)),
                ),
              ),
            ],
          ),
        ),
        if (byPerson.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          pw.Text(
            'ملخص كل فرد في الفترة',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: textDark),
          ),
          pw.SizedBox(height: 6),
          _row(
            [
              _cell('الاسم', bold: true, color: PdfColors.white, align: pw.TextAlign.right),
              _cell('سحب', bold: true, color: PdfColors.white),
              _cell('صرف', bold: true, color: PdfColors.white),
              _cell('رجّع', bold: true, color: PdfColors.white),
              _cell('المتبقي بجيبه الآن', flex: 2, bold: true, color: PdfColors.white),
            ],
            background: primary,
            borderColor: primary,
          ),
          ...byPerson.map((p) => _row([
                _cell(_cleanPdfText(p['full_name']), align: pw.TextAlign.right),
                _cell('${fmt.format(p['withdrawn'])} ج'),
                _cell('${fmt.format(p['spent'])} ج'),
                _cell('${fmt.format(p['returned'])} ج'),
                _cell('${fmt.format(p['current_pocket'])} ج', flex: 2),
              ])),
        ],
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
                .fold<double>(0, (s, t) => s + _toDouble(t['amount']));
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
              _row(
                [
                  _cell('الشخص', bold: true, color: textDark, align: pw.TextAlign.right),
                  _cell('نوع العملية', flex: 2, bold: true, color: textDark),
                  _cell('التصنيف', flex: 2, bold: true, color: textDark),
                  _cell('الملاحظة', flex: 2, bold: true, color: textDark),
                  _cell('المبلغ', bold: true, color: textDark),
                ],
                background: PdfColors.grey200,
              ),
              ...list.map((tx) => _row([
                    _cell(_cleanPdfText(tx['person_name']), align: pw.TextAlign.right),
                    _cell(
                      PdfReportService._typeLabel(_cleanPdfText(tx['type'], fallback: '')),
                      flex: 2,
                    ),
                    _cell(_cleanPdfText(tx['category_name']), flex: 2),
                    _cell(_cleanPdfText(tx['note']), flex: 2),
                    _cell('${fmt.format(tx['amount'])} ج'),
                  ])),
            ];
          }),
      ],
    ),
  );

  return await doc.save();
}
