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

  static pw.Widget _header(
    String title,
    String subtitle, {
    String shopName = 'عالم الصيانة',
    String shopAddress = '',
  }) {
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
                shopName.trim().isEmpty ? 'عالم الصيانة' : shopName.trim(),
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (shopAddress.trim().isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  shopAddress.trim(),
                  style: pw.TextStyle(
                    color: PdfColor.fromHex('#CBD5E1'),
                    fontSize: 9.5,
                  ),
                ),
              ],
              pw.SizedBox(height: 4),
              pw.Text(
                subtitle,
                style: pw.TextStyle(
                  color: PdfColor.fromHex('#2DD4BF'),
                  fontSize: 10.5,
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
                fontSize: 12.5,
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
            style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 11.5),
          ),
          pw.Text(
            value.isEmpty ? '-' : value,
            style: pw.TextStyle(
              fontSize: bold ? 13.5 : 11.5,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: PdfColor.fromHex('#0F172A'),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 12.5,
          fontWeight: pw.FontWeight.bold,
          color: PdfColor.fromHex('#0F172A'),
        ),
      ),
    );
  }

  static pw.Widget _tableCell(
    String text, {
    bool isHeader = false,
    pw.TextAlign align = pw.TextAlign.center,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: isHeader ? 10 : 9,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? PdfColors.white : PdfColor.fromHex('#0F172A'),
        ),
      ),
    );
  }

  static Future<void> _outputPdf(
    pw.Document pdf,
    String fileName, {
    required bool shareOnly,
  }) async {
    final bytes = await pdf.save();
    if (shareOnly) {
      await Printing.sharePdf(bytes: bytes, filename: fileName);
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
    }
  }

  // ===================== 1. سند استلام / صيانة =====================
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
                shopName: 'عالم صيانة الأندرويد',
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

    await _outputPdf(
      pdf,
      'سند_صيانة_${item['id']}.pdf',
      shareOnly: shareOnly,
    );
  }

  // ===================== 2. كشف حساب دين تفصيلي =====================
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
          _sectionTitle('سجل الدفعات المسددة:'),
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

    await _outputPdf(
      pdf,
      'كشف_حساب_${debt['customer_name']}.pdf',
      shareOnly: shareOnly,
    );
  }

  // ===================== 3. تقرير الورشة الشامل =====================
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
          _sectionTitle('جدول الأجهزة المسجلة:'),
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

    await _outputPdf(pdf, 'تقرير_الورشة.pdf', shareOnly: false);
  }

  // ===================== 4. تقرير ملخص اليوم التفصيلي =====================
  static Future<void> generateDailySummaryReport({
    required String shopName,
    required String shopAddress,
    required String dateLabel,
    required String fileDateIso,
    required double tryRate,
    required double sypRate,
    required double repairsIncome,
    required double salesIncome,
    required double debtCollectionsIncome,
    required double expensesOut,
    required double suppliersOut,
    required List<dynamic> dayRepairs,
    required List<dynamic> daySales,
    required List<dynamic> dayDebtCollections,
    required List<dynamic> dayExpenses,
    required List<dynamic> daySupplierInvoices,
    bool shareOnly = false,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document();

    final totalIncome = repairsIncome + salesIncome + debtCollectionsIncome;
    final totalOutflow = expensesOut + suppliersOut;
    final netCash = totalIncome - totalOutflow;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          _header(
            'ملخص اليوم التفصيلي',
            'التاريخ: $dateLabel',
            shopName: shopName,
            shopAddress: shopAddress,
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColor.fromHex('#0F766E'),
                width: 1.2,
              ),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              children: [
                pw.Text(
                  'صافي الصندوق لليوم: \$${netCash.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: netCash >= 0
                        ? PdfColor.fromHex('#059669')
                        : PdfColor.fromHex('#DC2626'),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'الإيرادات: +\$${totalIncome.toStringAsFixed(2)}   |   المدفوعات: -\$${totalOutflow.toStringAsFixed(2)}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'بالتركي: ${(netCash * tryRate).toStringAsFixed(0)} TRY   |   بالسوري: ${(netCash * sypRate).toStringAsFixed(0)} SYP',
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    color: PdfColor.fromHex('#475569'),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: const ['المبلغ (\$)', 'العدد', 'البند'],
            data: [
              ['+\$${repairsIncome.toStringAsFixed(2)}', '${dayRepairs.length}', 'مقبوضات الصيانة'],
              ['+\$${salesIncome.toStringAsFixed(2)}', '${daySales.length}', 'المبيعات اليومية'],
              ['+\$${debtCollectionsIncome.toStringAsFixed(2)}', '${dayDebtCollections.length}', 'تحصيلات الديون والدفعات'],
              ['-\$${expensesOut.toStringAsFixed(2)}', '${dayExpenses.length}', 'المصاريف اليومية'],
              ['-\$${suppliersOut.toStringAsFixed(2)}', '${daySupplierInvoices.length}', 'مدفوعات الموردين'],
            ],
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F766E')),
            cellStyle: const pw.TextStyle(fontSize: 9.5),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {2: pw.Alignment.centerRight},
            border: pw.TableBorder.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
          ),
          if (dayRepairs.isNotEmpty) ...[
            _sectionTitle('أجهزة الصيانة (${dayRepairs.length})'),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F172A')),
                  children: [
                    _tableCell('الزبون', isHeader: true),
                    _tableCell('الجهاز والعطل', isHeader: true),
                    _tableCell('الحالة', isHeader: true),
                    _tableCell('مقبوض اليوم', isHeader: true),
                  ],
                ),
                ...dayRepairs.map((r) => pw.TableRow(
                      children: [
                        _tableCell((r['customer_name'] ?? '').toString()),
                        _tableCell('${r['device_model'] ?? ''} • ${r['issue'] ?? ''}'),
                        _tableCell((r['status'] ?? '').toString()),
                        _tableCell('\$${_toDouble(r['day_cash_in']).toStringAsFixed(2)}'),
                      ],
                    )),
              ],
            ),
          ],
          if (daySales.isNotEmpty) ...[
            _sectionTitle('المبيعات اليومية (${daySales.length})'),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F172A')),
                  children: [
                    _tableCell('الصنف', isHeader: true),
                    _tableCell('الكمية', isHeader: true),
                    _tableCell('الزبون', isHeader: true),
                    _tableCell('المقبوض', isHeader: true),
                  ],
                ),
                ...daySales.map((s) => pw.TableRow(
                      children: [
                        _tableCell((s['item_name'] ?? '').toString()),
                        _tableCell('${s['quantity'] ?? 1}'),
                        _tableCell((s['customer_name'] ?? '-').toString()),
                        _tableCell('\$${_toDouble(s['day_cash_in']).toStringAsFixed(2)}'),
                      ],
                    )),
              ],
            ),
          ],
          if (dayDebtCollections.isNotEmpty) ...[
            _sectionTitle('تحصيلات الديون والدفعات (${dayDebtCollections.length})'),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F172A')),
                  children: [
                    _tableCell('البيان', isHeader: true),
                    _tableCell('ملاحظة', isHeader: true),
                    _tableCell('المبلغ', isHeader: true),
                  ],
                ),
                ...dayDebtCollections.map((c) => pw.TableRow(
                      children: [
                        _tableCell((c['title'] ?? '').toString()),
                        _tableCell((c['subtitle'] ?? '-').toString()),
                        _tableCell('+\$${_toDouble(c['amount']).toStringAsFixed(2)}'),
                      ],
                    )),
              ],
            ),
          ],
          if (dayExpenses.isNotEmpty) ...[
            _sectionTitle('المصاريف اليومية (${dayExpenses.length})'),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F172A')),
                  children: [
                    _tableCell('البيان', isHeader: true),
                    _tableCell('الفئة', isHeader: true),
                    _tableCell('المبلغ', isHeader: true),
                  ],
                ),
                ...dayExpenses.map((e) => pw.TableRow(
                      children: [
                        _tableCell((e['title'] ?? '').toString()),
                        _tableCell((e['category'] ?? 'متفرقات').toString()),
                        _tableCell('-\$${_toDouble(e['amount']).toStringAsFixed(2)}'),
                      ],
                    )),
              ],
            ),
          ],
          if (daySupplierInvoices.isNotEmpty) ...[
            _sectionTitle('مدفوعات الموردين (${daySupplierInvoices.length})'),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F172A')),
                  children: [
                    _tableCell('المورد', isHeader: true),
                    _tableCell('رقم الفاتورة', isHeader: true),
                    _tableCell('الإجمالي', isHeader: true),
                    _tableCell('المدفوع', isHeader: true),
                  ],
                ),
                ...daySupplierInvoices.map((inv) => pw.TableRow(
                      children: [
                        _tableCell((inv['supplier_name'] ?? '').toString()),
                        _tableCell((inv['invoice_number'] ?? '-').toString()),
                        _tableCell('\$${_toDouble(inv['total_amount']).toStringAsFixed(2)}'),
                        _tableCell('-\$${_toDouble(inv['paid_amount']).toStringAsFixed(2)}'),
                      ],
                    )),
              ],
            ),
          ],
        ],
      ),
    );

    await _outputPdf(
      pdf,
      'ملخص_اليوم_$fileDateIso.pdf',
      shareOnly: shareOnly,
    );
  }

  // ===================== 5. تقرير الحسابات والمصاريف (يومي / شهري / شامل) =====================
  static Future<void> generatePeriodAccountsReport({
    required String shopName,
    required String shopAddress,
    required String periodLabel,
    required double tryRate,
    required double sypRate,
    required double repairsProfit,
    required double salesProfit,
    required double expensesTotal,
    required double suppliersOut,
    required double totalCash,
    required double grossProfit,
    required double netProfit,
    required List<dynamic> expensesItems,
    bool shareOnly = false,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';

    final expenseRows = expensesItems.map((raw) {
      final e = raw is Map ? raw : const <dynamic, dynamic>{};
      final title = (e['title'] ?? e['note'] ?? 'مصروف').toString();
      final cat = (e['category'] ?? 'متفرقات').toString();
      final amt = _toDouble(e['amount'] ?? e['price'] ?? 0);
      final created = (e['created_at'] ?? '').toString();
      final shortDate = created.length >= 10 ? created.substring(0, 10) : created;
      return ['-\$${amt.toStringAsFixed(2)}', shortDate, cat, title];
    }).toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          _header(
            'تقرير الحسابات ($periodLabel)',
            'تاريخ الإصدار: $dateStr',
            shopName: shopName,
            shopAddress: shopAddress,
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColor.fromHex('#0F766E'),
                width: 1.2,
              ),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              children: [
                pw.Text(
                  'صافي الربح الحقيقي: \$${netProfit.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: netProfit >= 0
                        ? PdfColor.fromHex('#059669')
                        : PdfColor.fromHex('#DC2626'),
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'السيولة النقدية: \$${totalCash.toStringAsFixed(2)}  |  إجمالي الأرباح قبل المصاريف: \$${grossProfit.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontSize: 10, color: PdfColor.fromHex('#334155')),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'بالتركي: ${(netProfit * tryRate).toStringAsFixed(0)} TRY   |   بالسوري: ${(netProfit * sypRate).toStringAsFixed(0)} SYP',
                  style: pw.TextStyle(fontSize: 9.5, color: PdfColor.fromHex('#64748B')),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: const ['المبلغ (\$)', 'البند'],
            data: [
              ['\$${repairsProfit.toStringAsFixed(2)}', 'أرباح الصيانة (السعر - التكلفة)'],
              ['\$${salesProfit.toStringAsFixed(2)}', 'أرباح المبيعات (السعر - التكلفة)'],
              ['-\$${expensesTotal.toStringAsFixed(2)}', 'إجمالي المصاريف'],
              if (suppliersOut > 0)
                ['-\$${suppliersOut.toStringAsFixed(2)}', 'مدفوعات الموردين (خارج من السيولة)'],
            ],
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F766E')),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {1: pw.Alignment.centerRight},
            border: pw.TableBorder.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
          ),
          _sectionTitle('تفاصيل المصاريف (${expenseRows.length} بند)'),
          if (expenseRows.isEmpty)
            pw.Text(
              'لا توجد مصاريف مسجلة في هذه الفترة.',
              style: pw.TextStyle(fontSize: 10, color: PdfColor.fromHex('#64748B')),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: const ['المبلغ', 'التاريخ', 'الفئة', 'البيان'],
              data: expenseRows,
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9.5,
              ),
              headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F172A')),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellAlignment: pw.Alignment.center,
              cellAlignments: {3: pw.Alignment.centerRight},
              border: pw.TableBorder.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
            ),
        ],
      ),
    );

    await _outputPdf(
      pdf,
      'تقرير_الحسابات_$periodLabel.pdf',
      shareOnly: shareOnly,
    );
  }

  // ===================== 6. كشف الديون المستحقة الشامل =====================
  static Future<void> generateAllDebtsReport({
    required String shopName,
    required String shopAddress,
    required double tryRate,
    required double sypRate,
    required List<dynamic> debts,
    bool shareOnly = false,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document();

    double totalRem = 0;
    final List<List<String>> rows = [];

    for (final d in debts) {
      totalRem += _toDouble(d['remaining']);
      final type = d['source_type'].toString();
      final typeLabel = type == 'manual'
          ? 'يدوي'
          : type == 'sale'
              ? 'مبيعات'
              : 'صيانة';
      rows.add([
        '\$${_toDouble(d['remaining']).toStringAsFixed(2)}',
        '\$${_toDouble(d['paid']).toStringAsFixed(2)}',
        '\$${_toDouble(d['total']).toStringAsFixed(2)}',
        typeLabel,
        '${d['customer_name']} (${d['title']})',
      ]);
    }

    final now = DateTime.now();
    final dateStr =
        '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          _header(
            'كشف الديون المستحقة',
            'التاريخ: $dateStr  •  عدد الحسابات: ${debts.length}',
            shopName: shopName,
            shopAddress: shopAddress,
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColor.fromHex('#0F766E'),
                width: 1.2,
              ),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              children: [
                pw.Text(
                  'إجمالي المتبقي المستحق: \$${totalRem.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#DC2626'),
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'بالتركي: ${(totalRem * tryRate).toStringAsFixed(0)} TRY   |   بالسوري: ${(totalRem * sypRate).toStringAsFixed(0)} SYP',
                  style: pw.TextStyle(
                    fontSize: 10,
                    color: PdfColor.fromHex('#475569'),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: const [
              'المتبقي',
              'المدفوع',
              'الإجمالي',
              'النوع',
              'الزبون والبيان',
            ],
            data: rows,
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9.5,
            ),
            headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F766E')),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {4: pw.Alignment.centerRight},
            border: pw.TableBorder.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
          ),
        ],
      ),
    );

    await _outputPdf(pdf, 'كشف_الديون_المستحقة.pdf', shareOnly: shareOnly);
  }
}