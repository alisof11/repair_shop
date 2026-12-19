import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfHelper {
  static double _toDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '0') ?? 0.0;
  }

  static Future<({pw.Font regular, pw.Font bold})> _loadFonts() async {
    try {
      final regular = await PdfGoogleFonts.cairoRegular();
      final bold = await PdfGoogleFonts.cairoBold();
      return (regular: regular, bold: bold);
    } catch (_) {
      final data = await rootBundle.load('assets/fonts/arabic.ttf');
      final fallback = pw.Font.ttf(data);
      return (regular: fallback, bold: fallback);
    }
  }

  static pw.Widget _header(String title, String subtitle) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#0F172A'),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'عالم صيانة الأندرويد',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                subtitle,
                style: pw.TextStyle(
                  color: PdfColor.fromHex('#2DD4BF'),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#0F766E'),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text(
              title,
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _rowItem(String label, String value, {bool bold = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 12),
          ),
          pw.Text(
            value.isEmpty ? '-' : value,
            style: pw.TextStyle(
              fontSize: bold ? 14 : 12,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: PdfColor.fromHex('#0F172A'),
            ),
          ),
        ],
      ),
    );
  }

  // 1. طباعة أو مشاركة سند استلام / صيانة
  static Future<void> generateRepairReceipt(
    dynamic item, {
    bool shareOnly = false,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document();

    final price = _toDouble(item['price']);
    final paid = _toDouble(item['paid_amount']);
    final remaining = (price - paid) > 0 ? (price - paid) : 0.0;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
        margin: const pw.EdgeInsets.all(20),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _header(
                'سند صيانة #${item['id']}',
                'التاريخ: ${item['created_at']}',
              ),
              pw.SizedBox(height: 16),
              _rowItem('اسم الزبون', (item['customer_name'] ?? '').toString()),
              _rowItem('رقم الهاتف', (item['phone'] ?? '').toString()),
              _rowItem(
                'الجهاز والموديل',
                (item['device_model'] ?? '').toString(),
                bold: true,
              ),
              _rowItem(
                'حالة الجهاز عند الاستلام',
                (item['device_condition'] ?? 'يعمل').toString(),
              ),
              _rowItem('الملحقات', (item['accessories'] ?? '').toString()),
              _rowItem('العطل المطلوب', (item['issue'] ?? '').toString()),
              _rowItem(
                'الحالة الحالية',
                (item['status'] ?? '').toString(),
                bold: true,
              ),
              pw.SizedBox(height: 14),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F8FAFC'),
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  children: [
                    _rowItem('السعر الإجمالي', '\$${price.toStringAsFixed(2)}'),
                    _rowItem(
                      'المدفوع / العربون',
                      '\$${paid.toStringAsFixed(2)}',
                    ),
                    _rowItem(
                      'المتبقي للدفع',
                      '\$${remaining.toStringAsFixed(2)}',
                      bold: true,
                    ),
                  ],
                ),
              ),
              pw.Spacer(),
              pw.Divider(color: PdfColors.grey300),
              pw.Text(
                'ملاحظة: الورشة غير مسؤولة عن الجهاز بعد مرور 30 يوماً من تاريخ الجاهزية.',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            ],
          );
        },
      ),
    );

    final bytes = await pdf.save();
    final fileName = 'سند_صيانة_${item['id']}.pdf';
    if (shareOnly) {
      await Printing.sharePdf(bytes: bytes, filename: fileName);
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
    }
  }

  // 2. طباعة أو مشاركة كشف حساب دين تفصيلي
  static Future<void> generateDebtStatement(
    dynamic debt,
    List<dynamic> payments, {
    bool shareOnly = false,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document();

    final total = _toDouble(debt['total']);
    final paid = _toDouble(debt['paid']);
    final remaining = _toDouble(debt['remaining']);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          _header(
            'كشف حساب ذمة',
            'تاريخ الطباعة: ${DateTime.now().toString().substring(0, 16)}',
          ),
          pw.SizedBox(height: 16),
          _rowItem(
            'اسم الزبون',
            (debt['customer_name'] ?? '').toString(),
            bold: true,
          ),
          _rowItem('رقم الهاتف', (debt['phone'] ?? '').toString()),
          _rowItem('البيان', (debt['title'] ?? '').toString()),
          _rowItem('تاريخ التسجيل', (debt['created_at'] ?? '').toString()),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#FEF2F2'),
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: PdfColor.fromHex('#FCA5A5')),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Text(
                  'الإجمالي: \$${total.toStringAsFixed(2)}',
                  style: const pw.TextStyle(fontSize: 13),
                ),
                pw.Text(
                  'المدفوع: \$${paid.toStringAsFixed(2)}',
                  style: const pw.TextStyle(fontSize: 13),
                ),
                pw.Text(
                  'المتبقي: \$${remaining.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#B91C1C'),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'سجل الدفعات المسددة:',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          if (payments.isEmpty)
            pw.Text(
              'لا توجد دفعات مسجلة حتى الآن.',
              style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 12),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300),
              children: [
                pw.TableRow(
                  decoration:
                      pw.BoxDecoration(color: PdfColor.fromHex('#0F172A')),
                  children: [
                    _tableCell('التاريخ', isHeader: true),
                    _tableCell('المبلغ المدفوع', isHeader: true),
                    _tableCell('ملاحظة', isHeader: true),
                  ],
                ),
                ...payments.map((p) {
                  return pw.TableRow(
                    children: [
                      _tableCell((p['created_at'] ?? '').toString()),
                      _tableCell(
                        '\$${_toDouble(p['amount']).toStringAsFixed(2)}',
                      ),
                      _tableCell((p['note'] ?? '-').toString()),
                    ],
                  );
                }),
              ],
            ),
        ],
      ),
    );

    final bytes = await pdf.save();
    final fileName = 'كشف_حساب_${debt['customer_name']}.pdf';
    if (shareOnly) {
      await Printing.sharePdf(bytes: bytes, filename: fileName);
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
    }
  }

  // 3. طباعة تقرير ورشة شامل
  static Future<void> generateShopReport(List<dynamic> repairs) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document();

    double totalRevenue = 0;
    double totalCost = 0;
    double totalDebts = 0;

    for (final item in repairs) {
      final cost = _toDouble(item['cost']);
      final price = _toDouble(item['price']);
      final paid = _toDouble(item['paid_amount']);
      totalCost += cost;
      totalRevenue += (price > 0 || paid > 0) ? paid : cost;
      if (price - paid > 0) totalDebts += (price - paid);
    }
    final netProfit = totalRevenue - totalCost;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          _header(
            'تقرير الورشة الشامل',
            'التاريخ: ${DateTime.now().toString().substring(0, 16)}',
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F8FAFC'),
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Column(
              children: [
                _rowItem('عدد الأجهزة الكلي', '${repairs.length} جهاز'),
                _rowItem(
                  'إجمالي المقبوضات (الصندوق)',
                  '\$${totalRevenue.toStringAsFixed(2)}',
                ),
                _rowItem('إجمالي التكلفة', '\$${totalCost.toStringAsFixed(2)}'),
                _rowItem(
                  'إجمالي الديون المفتوحة',
                  '\$${totalDebts.toStringAsFixed(2)}',
                ),
                _rowItem(
                  'صافي الربح',
                  '\$${netProfit.toStringAsFixed(2)}',
                  bold: true,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'جدول الأجهزة المسجلة:',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            children: [
              pw.TableRow(
                decoration:
                    pw.BoxDecoration(color: PdfColor.fromHex('#0F172A')),
                children: [
                  _tableCell('الزبون', isHeader: true),
                  _tableCell('الجهاز', isHeader: true),
                  _tableCell('الحالة', isHeader: true),
                  _tableCell('السعر', isHeader: true),
                  _tableCell('المدفوع', isHeader: true),
                ],
              ),
              ...repairs.map((r) {
                return pw.TableRow(
                  children: [
                    _tableCell((r['customer_name'] ?? '').toString()),
                    _tableCell((r['device_model'] ?? '').toString()),
                    _tableCell((r['status'] ?? '').toString()),
                    _tableCell('\$${_toDouble(r['price']).toStringAsFixed(2)}'),
                    _tableCell(
                      '\$${_toDouble(r['paid_amount']).toStringAsFixed(2)}',
                    ),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'تقرير_الورشة.pdf',
    );
  }

  static pw.Widget _tableCell(String text, {bool isHeader = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: isHeader ? 11 : 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? PdfColors.white : PdfColor.fromHex('#0F172A'),
        ),
      ),
    );
  }
}