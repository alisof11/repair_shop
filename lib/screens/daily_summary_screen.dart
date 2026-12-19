import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../database_helper.dart';

class DailySummaryScreen extends StatefulWidget {
  const DailySummaryScreen({super.key});

  @override
  State<DailySummaryScreen> createState() => _DailySummaryScreenState();
}

class _DailySummaryScreenState extends State<DailySummaryScreen> {
  DateTime _selectedDate = DateTime.now();
  bool _loading = true;
  bool _exporting = false;

  double _tryRate = 52.0;
  double _sypRate = 150.0;
  String _shopName = 'عالم الصيانة';
  String _shopAddress = '';

  List<dynamic> _dayRepairs = [];
  List<dynamic> _daySales = [];
  List<dynamic> _dayDebtCollections = [];
  List<dynamic> _dayExpenses = [];
  List<dynamic> _daySupplierInvoices = [];

  double _repairsIncome = 0.0;
  double _salesIncome = 0.0;
  double _debtCollectionsIncome = 0.0;
  double _expensesOut = 0.0;
  double _suppliersOut = 0.0;

  @override
  void initState() {
    super.initState();
    _loadDailyData();
  }

  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '0') ?? 0.0;
  }

  String _formatDateIso(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String _formatDateDisplay(DateTime d) {
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  }

  bool get _isToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  Future<void> _loadDailyData() async {
    setState(() => _loading = true);

    final settings = await DatabaseHelper.instance.getSettings();
    final daily =
        await DatabaseHelper.instance.getDailyCashSummary(_selectedDate);

    if (!mounted) return;
    setState(() {
      _shopName = (settings['shop_name'] ?? 'عالم الصيانة').trim();
      _shopAddress = (settings['shop_address'] ?? '').trim();
      _tryRate = double.tryParse(settings['try_rate'] ?? '52.0') ?? 52.0;
      _sypRate = double.tryParse(settings['syp_rate'] ?? '150') ?? 150.0;

      _dayRepairs = (daily['day_repairs'] as List?) ?? [];
      _daySales = (daily['day_sales'] as List?) ?? [];
      _dayDebtCollections = (daily['day_debt_collections'] as List?) ?? [];
      _dayExpenses = (daily['day_expenses'] as List?) ?? [];
      _daySupplierInvoices = (daily['day_supplier_invoices'] as List?) ?? [];

      _repairsIncome = _toDouble(daily['repairs_income']);
      _salesIncome = _toDouble(daily['sales_income']);
      _debtCollectionsIncome = _toDouble(daily['debt_collections_income']);
      _expensesOut = _toDouble(daily['expenses_out']);
      _suppliersOut = _toDouble(daily['suppliers_out']);
      _loading = false;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      HapticFeedback.selectionClick();
      setState(() => _selectedDate = picked);
      await _loadDailyData();
    }
  }

  Future<void> _changeDay(int delta) async {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: delta));
    });
    await _loadDailyData();
  }

  double get _totalIncome =>
      _repairsIncome + _salesIncome + _debtCollectionsIncome;
  double get _totalOutflow => _expensesOut + _suppliersOut;
  double get _netCash => _totalIncome - _totalOutflow;

  // ===================== توليد تقرير PDF ليومية الصندوق =====================
  Future<Uint8List> _buildDailyPdf() async {
    final regularFont = await PdfGoogleFonts.cairoRegular();
    final boldFont = await PdfGoogleFonts.cairoBold();

    final doc = pw.Document();
    final dateLabel = _formatDateDisplay(_selectedDate);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          pw.Container(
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
                      _shopName.isEmpty ? 'عالم الصيانة' : _shopName,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (_shopAddress.isNotEmpty)
                      pw.Text(
                        _shopAddress,
                        style: pw.TextStyle(
                          color: PdfColor.fromHex('#CBD5E1'),
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'ملخص اليوم الشامل',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#2DD4BF'),
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'التاريخ: $dateLabel',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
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
                  'صافي الصندوق لليوم: \$${_netCash.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: _netCash >= 0
                        ? PdfColor.fromHex('#059669')
                        : PdfColor.fromHex('#DC2626'),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'بالتركي: ${(_netCash * _tryRate).toStringAsFixed(0)} TRY   |   بالسوري: ${(_netCash * _sypRate).toStringAsFixed(0)} SYP',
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
            headers: const ['المبلغ (\$)', 'العدد', 'البند'],
            data: [
              [
                '+\$${_repairsIncome.toStringAsFixed(2)}',
                '${_dayRepairs.length}',
                'مقبوضات الصيانة (اليوم)',
              ],
              [
                '+\$${_salesIncome.toStringAsFixed(2)}',
                '${_daySales.length}',
                'مبيعات الإكسسوارات والقطع',
              ],
              [
                '+\$${_debtCollectionsIncome.toStringAsFixed(2)}',
                '${_dayDebtCollections.length}',
                'تحصيلات الديون والدفعات',
              ],
              [
                '-\$${_expensesOut.toStringAsFixed(2)}',
                '${_dayExpenses.length}',
                'المصاريف اليومية',
              ],
              [
                '-\$${_suppliersOut.toStringAsFixed(2)}',
                '${_daySupplierInvoices.length}',
                'مدفوعات فواتير الموردين',
              ],
            ],
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 10.5,
            ),
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#0F766E'),
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {2: pw.Alignment.centerRight},
            border: pw.TableBorder.all(
              color: PdfColor.fromHex('#CBD5E1'),
              width: 0.5,
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<void> _printDailyReport() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _buildDailyPdf();
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'ملخص_اليوم_${_formatDateIso(_selectedDate)}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تجهيز الطباعة: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _shareDailyReport() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _buildDailyPdf();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'daily_summary_${_formatDateIso(_selectedDate)}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذرت مشاركة التقرير: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _buildStatCard({
    required String title,
    required double amount,
    required int count,
    required IconData icon,
    required Color color,
    bool isOutflow = false,
  }) {
    final prefix = isOutflow ? '-' : '+';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '$prefix\$${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$count عملية',
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionList({
    required String title,
    required IconData icon,
    required Color color,
    required List<Widget> items,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: ExpansionTile(
        initiallyExpanded: items.isNotEmpty,
        shape: const Border(),
        leading: CircleAvatar(
          radius: 17,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color, size: 19),
        ),
        title: Text(
          '$title (${items.length})',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14.5,
            color: Color(0xFF0F172A),
          ),
        ),
        children: items.isEmpty
            ? const [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Text(
                    'لا توجد عمليات مسجلة في هذا اليوم',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  ),
                ),
              ]
            : items,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final netColor =
        _netCash >= 0 ? const Color(0xFF2DD4BF) : const Color(0xFFF87171);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: const Text(
          'ملخص اليوم الشامل',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            onPressed: _exporting ? null : _printDailyReport,
            icon: const Icon(Icons.print_rounded),
            tooltip: 'طباعة اليومية PDF',
          ),
          IconButton(
            onPressed: _exporting ? null : _shareDailyReport,
            icon: const Icon(Icons.share_rounded),
            tooltip: 'مشاركة اليومية PDF',
          ),
        ],
      ),
      body: Column(
        children: [
          if (_exporting)
            const LinearProgressIndicator(
              color: Color(0xFF2DD4BF),
              backgroundColor: Color(0xFF0F172A),
            ),

          // شريط اختيار التاريخ
          Container(
            margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _changeDay(-1),
                  icon: const Icon(Icons.chevron_right_rounded),
                  tooltip: 'اليوم السابق',
                ),
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.calendar_today_rounded,
                              size: 16, color: Color(0xFF0F766E)),
                          const SizedBox(width: 8),
                          Text(
                            _isToday
                                ? 'اليوم  •  ${_formatDateDisplay(_selectedDate)}'
                                : _formatDateDisplay(_selectedDate),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _isToday ? null : () => _changeDay(1),
                  icon: const Icon(Icons.chevron_left_rounded),
                  tooltip: 'اليوم التالي',
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadDailyData,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                      children: [
                        // بطاقة صافي الصندوق الرئيسية
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0F172A), Color(0xFF134E4A)],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0F172A)
                                    .withValues(alpha: 0.2),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              const Text(
                                'صافي الصندوق لليوم',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '\$${_netCash.toStringAsFixed(2)}',
                                style: TextStyle(
                                  color: netColor,
                                  fontSize: 30,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${(_netCash * _tryRate).toStringAsFixed(0)} TRY   •   ${(_netCash * _sypRate).toStringAsFixed(0)} SYP',
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 10, horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        children: [
                                          const Text(
                                            'إجمالي الإيرادات',
                                            style: TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12),
                                          ),
                                          Text(
                                            '+\$${_totalIncome.toStringAsFixed(2)}',
                                            style: const TextStyle(
                                              color: Color(0xFF34D399),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 30,
                                      color: Colors.white24,
                                    ),
                                    Expanded(
                                      child: Column(
                                        children: [
                                          const Text(
                                            'إجمالي المدفوعات',
                                            style: TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12),
                                          ),
                                          Text(
                                            '-\$${_totalOutflow.toStringAsFixed(2)}',
                                            style: const TextStyle(
                                              color: Color(0xFFF87171),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // شبكة بطاقات الإيرادات والمدفوعات
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                title: 'مقبوضات الصيانة',
                                amount: _repairsIncome,
                                count: _dayRepairs.length,
                                icon: Icons.build_circle_rounded,
                                color: const Color(0xFF0F766E),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildStatCard(
                                title: 'المبيعات',
                                amount: _salesIncome,
                                count: _daySales.length,
                                icon: Icons.point_of_sale_rounded,
                                color: const Color(0xFF059669),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildStatCard(
                          title: 'تحصيلات الديون والدفعات',
                          amount: _debtCollectionsIncome,
                          count: _dayDebtCollections.length,
                          icon: Icons.payments_rounded,
                          color: const Color(0xFF0284C7),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                title: 'المصاريف',
                                amount: _expensesOut,
                                count: _dayExpenses.length,
                                icon: Icons.money_off_csred_rounded,
                                color: const Color(0xFFDC2626),
                                isOutflow: true,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildStatCard(
                                title: 'مدفوعات الموردين',
                                amount: _suppliersOut,
                                count: _daySupplierInvoices.length,
                                icon: Icons.local_shipping_rounded,
                                color: const Color(0xFFD97706),
                                isOutflow: true,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // قوائم تفصيلية قابلة للطي
                        _buildSectionList(
                          title: 'أجهزة الصيانة',
                          icon: Icons.build_circle_rounded,
                          color: const Color(0xFF0F766E),
                          items: _dayRepairs.map((r) {
                            final dayPaid = _toDouble(r['day_cash_in']);
                            final price = _toDouble(r['price']);
                            final totalPaid = _toDouble(r['paid_amount']);
                            final payStatus = DatabaseHelper.getPaymentStatus(
                                price, totalPaid);
                            return ListTile(
                              dense: true,
                              title: Text(
                                '${r['customer_name']} — ${r['device_model']}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                '${r['issue']}  •  ${r['status']}  •  $payStatus',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                '\$${dayPaid.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        _buildSectionList(
                          title: 'المبيعات اليومية',
                          icon: Icons.point_of_sale_rounded,
                          color: const Color(0xFF059669),
                          items: _daySales.map((s) {
                            final dayPaid = _toDouble(s['day_cash_in']);
                            final total = _toDouble(s['total_price']);
                            final totalPaid = _toDouble(s['paid_amount']);
                            final payStatus = DatabaseHelper.getPaymentStatus(
                                total, totalPaid);
                            final customer =
                                (s['customer_name'] ?? '').toString();
                            return ListTile(
                              dense: true,
                              title: Text(
                                '${s['item_name']} (×${s['quantity']})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                customer.isEmpty
                                    ? payStatus
                                    : '$customer  •  $payStatus',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                '\$${dayPaid.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF059669),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        _buildSectionList(
                          title: 'تحصيلات الديون',
                          icon: Icons.payments_rounded,
                          color: const Color(0xFF0284C7),
                          items: _dayDebtCollections.map((c) {
                            final amt = _toDouble(c['amount']);
                            return ListTile(
                              dense: true,
                              title: Text(
                                c['title']?.toString() ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                c['subtitle']?.toString() ?? '',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                '+\$${amt.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0284C7),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        _buildSectionList(
                          title: 'المصاريف اليومية',
                          icon: Icons.money_off_csred_rounded,
                          color: const Color(0xFFDC2626),
                          items: _dayExpenses.map((e) {
                            final amt = _toDouble(e['amount']);
                            return ListTile(
                              dense: true,
                              title: Text(
                                e['title']?.toString() ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                e['category']?.toString() ?? '',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                '-\$${amt.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFDC2626),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        _buildSectionList(
                          title: 'فواتير الموردين',
                          icon: Icons.local_shipping_rounded,
                          color: const Color(0xFFD97706),
                          items: _daySupplierInvoices.map((i) {
                            final paid = _toDouble(i['paid_amount']);
                            return ListTile(
                              dense: true,
                              title: Text(
                                '${i['supplier_name']} (#${i['invoice_number']})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                'الإجمالي: \$${_toDouble(i['total_amount']).toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                '-\$${paid.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}