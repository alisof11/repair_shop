import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../database_helper.dart';

class AccountsTab extends StatefulWidget {
  final List<dynamic> repairs;
  final VoidCallback onRefresh;

  const AccountsTab({
    super.key,
    required this.repairs,
    required this.onRefresh,
  });

  @override
  State<AccountsTab> createState() => _AccountsTabState();
}

class _AccountsTabState extends State<AccountsTab> {
  // 0: الكل، 1: اليوم، 2: هذا الشهر
  int _selectedFilterIndex = 0;
  String _selectedCategory = 'الكل';
  String _searchQuery = '';

  List<dynamic> _expenses = [];
  Map<String, double> _summary = const {};
  Map<String, String> _settings = Map<String, String>.from(
    DatabaseHelper.defaultSettings,
  );

  bool _loading = true;
  bool _exporting = false;
  bool _openingExpenseDialog = false;

  static const Color _emeraldDark = Color(0xFF0A2E27);
  static const Color _emeraldMid = Color(0xFF114238);
  static const Color _goldAccent = Color(0xFFC5A467);
  static const Color _goldSoft = Color(0xFFE7D3A3);
  static const Color _surfaceBg = Color(0xFFF6F8F7);

  final List<String> _expenseCategories = const [
    'الكل',
    'إيجار',
    'كهرباء وإنترنت',
    'قطع ومستهلكات',
    'ضيافة وصيانة',
    'متفرقات',
  ];

  @override
  void initState() {
    super.initState();
    _loadAccountsData();
  }

  @override
  void didUpdateWidget(covariant AccountsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadAccountsData();
  }

  Future<void> _loadAccountsData() async {
    try {
      final settings = await DatabaseHelper.instance.getSettings();
      final expRows = await DatabaseHelper.instance.getAllExpenses();
      final summary = await DatabaseHelper.instance.getAccountingSummary(
        periodMode: _selectedFilterIndex,
      );
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _expenses = expRows;
        _summary = summary;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _selectAllOnTap(TextEditingController ctrl) {
    if (ctrl.text.isNotEmpty) {
      ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: ctrl.text.length,
      );
    }
  }

  bool _matchesSelectedPeriod(String? dateStr) {
    if (_selectedFilterIndex == 0) return true;
    if (dateStr == null || dateStr.trim().isEmpty) return false;

    final now = DateTime.now();
    final normalized = dateStr.trim().replaceAll('/', '-');
    final parsed = DateTime.tryParse(normalized);
    if (parsed == null) {
      final todayPrefix =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      if (_selectedFilterIndex == 1) return normalized.startsWith(todayPrefix);
      final monthPrefix =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
      return normalized.startsWith(monthPrefix);
    }

    if (_selectedFilterIndex == 1) {
      return parsed.year == now.year &&
          parsed.month == now.month &&
          parsed.day == now.day;
    }
    return parsed.year == now.year && parsed.month == now.month;
  }

  String get _periodLabel {
    switch (_selectedFilterIndex) {
      case 1:
        return 'اليوم';
      case 2:
        return 'هذا الشهر';
      default:
        return 'الكل';
    }
  }

  double _toDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0.0;
  }

  Future<void> _openExpenseFormDialog({Map<dynamic, dynamic>? existing}) async {
    if (_openingExpenseDialog || !mounted) return;
    _openingExpenseDialog = true;

    final isEdit = existing != null;
    final existingAmount = isEdit ? _toDouble(existing['amount']) : 0.0;

    final titleCtrl = TextEditingController(
      text: isEdit ? (existing['title'] ?? '').toString() : '',
    );
    final amountCtrl = TextEditingController(
      text: (isEdit && existingAmount > 0) ? existingAmount.toString() : '',
    );
    final noteCtrl = TextEditingController(
      text: isEdit ? (existing['note'] ?? '').toString() : '',
    );

    String category = isEdit
        ? (existing['category'] ?? 'متفرقات').toString()
        : 'متفرقات';
    if (!_expenseCategories.contains(category) || category == 'الكل') {
      category = 'متفرقات';
    }

    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              isEdit ? 'تعديل مصروف' : 'إضافة مصروف جديد',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    onTap: () => _selectAllOnTap(titleCtrl),
                    decoration: InputDecoration(
                      labelText: 'بيان المصروف *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: InputDecoration(
                      labelText: 'الفئة',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: _expenseCategories
                        .where((c) => c != 'الكل')
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocal(() => category = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    onTap: () => _selectAllOnTap(amountCtrl),
                    textAlign: TextAlign.center,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'المبلغ (\$) *',
                      hintText: '0.0',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    onTap: () => _selectAllOnTap(noteCtrl),
                    decoration: InputDecoration(
                      labelText: 'ملاحظة (اختياري)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(isEdit ? 'حفظ التعديل' : 'حفظ'),
              ),
            ],
          ),
        ),
      );

      if (saved == true && mounted) {
        final title = titleCtrl.text.trim();
        final amount = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
        final note = noteCtrl.text.trim();

        if (title.isNotEmpty && amount > 0) {
          final db = await DatabaseHelper.instance.database;
          if (isEdit && existing['id'] is int) {
            await db.update(
              'expenses',
              {
                'title': title,
                'category': category,
                'amount': amount,
                'note': note,
              },
              where: 'id = ?',
              whereArgs: [existing['id']],
            );
          } else {
            await db.insert('expenses', {
              'title': title,
              'category': category,
              'amount': amount,
              'note': note,
              'created_at': DateTime.now().toIso8601String(),
            });
          }
          HapticFeedback.mediumImpact();
          await _loadAccountsData();
          widget.onRefresh();
        }
      }
    } finally {
      _openingExpenseDialog = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        titleCtrl.dispose();
        amountCtrl.dispose();
        noteCtrl.dispose();
      });
    }
  }

  Future<void> _deleteExpense(Map<dynamic, dynamic> item) async {
    final id = item['id'];
    if (id is! int) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('حذف مصروف'),
        content: Text(
          'هل تريد حذف المصروف "${item['title'] ?? 'مصروف'}"؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    await DatabaseHelper.instance.deleteExpense(id);
    HapticFeedback.mediumImpact();
    await _loadAccountsData();
    widget.onRefresh();
  }

  Future<Uint8List> _buildAccountsPdf({
    required double repairsProfit,
    required double salesProfit,
    required double expensesTotal,
    required double suppliersOut,
    required double totalCash,
    required double grossProfit,
    required double netProfit,
    required List<dynamic> expensesItems,
  }) async {
    final regularFont = await PdfGoogleFonts.cairoRegular();
    final boldFont = await PdfGoogleFonts.cairoBold();

    final shopName = (_settings['shop_name'] ?? 'عالم الصيانة').trim();
    final shopAddress = (_settings['shop_address'] ?? '').trim();
    final tryRate = double.tryParse(_settings['try_rate'] ?? '52.0') ?? 52.0;
    final sypRate = double.tryParse(_settings['syp_rate'] ?? '150') ?? 150.0;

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
      return [
        '-\$${amt.toStringAsFixed(2)}',
        shortDate,
        cat,
        title,
      ];
    }).toList();

    final doc = pw.Document();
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
                      shopName.isEmpty ? 'عالم الصيانة' : shopName,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (shopAddress.isNotEmpty)
                      pw.Text(
                        shopAddress,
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
                      'تقرير الحسابات والمصاريف ($_periodLabel)',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#2DD4BF'),
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'تاريخ الإصدار: $dateStr',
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
                  style: pw.TextStyle(
                    fontSize: 10,
                    color: PdfColor.fromHex('#334155'),
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'بالتركي: ${(netProfit * tryRate).toStringAsFixed(0)} TRY   |   بالسوري: ${(netProfit * sypRate).toStringAsFixed(0)} SYP',
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    color: PdfColor.fromHex('#64748B'),
                  ),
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
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#0F766E'),
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {1: pw.Alignment.centerRight},
            border: pw.TableBorder.all(
              color: PdfColor.fromHex('#CBD5E1'),
              width: 0.5,
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'تفاصيل المصاريف (${expenseRows.length} بند)',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (expenseRows.isEmpty)
            pw.Text(
              'لا توجد مصاريف مسجلة في هذه الفترة.',
              style: pw.TextStyle(
                fontSize: 10,
                color: PdfColor.fromHex('#64748B'),
              ),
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
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#0F172A'),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellAlignment: pw.Alignment.center,
              cellAlignments: {3: pw.Alignment.centerRight},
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

  Future<void> _printReport(Future<Uint8List> Function() builder) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await builder();
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'كشف_الحسابات_$_periodLabel.pdf',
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

  Future<void> _shareReport(Future<Uint8List> Function() builder) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await builder();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'accounts_report_$_selectedFilterIndex.pdf',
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

  Widget _buildHeaderIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _goldAccent.withValues(alpha: 0.35),
            ),
          ),
          child: Icon(icon, color: _goldSoft, size: 18),
        ),
      ),
    );
  }

  Widget _buildPeriodSegment({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedFilterIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_selectedFilterIndex == index) return;
          HapticFeedback.selectionClick();
          setState(() {
            _selectedFilterIndex = index;
            _loading = true;
          });
          _loadAccountsData();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? _emeraldDark : Colors.white70,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? _emeraldDark : Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final periodExpenses = _expenses.where((e) {
      final map = e is Map ? e : const {};
      final dateVal = map['created_at']?.toString() ?? map['date']?.toString();
      return _matchesSelectedPeriod(dateVal);
    }).toList();

    final repairsProfit = _summary['repairs_profit'] ?? 0.0;
    final salesProfit = _summary['sales_profit'] ?? 0.0;
    final expensesTotal = _summary['expenses_total'] ?? 0.0;
    final suppliersOut = _summary['suppliers_out'] ?? 0.0;
    final totalCash = _summary['total_cash'] ?? 0.0;
    final grossProfit = _summary['gross_profit'] ?? 0.0;
    final netProfit = _summary['net_profit'] ?? 0.0;

    final tryRate = double.tryParse(_settings['try_rate'] ?? '52.0') ?? 52.0;
    final sypRate = double.tryParse(_settings['syp_rate'] ?? '150') ?? 150.0;

    final visibleExpenses = periodExpenses.where((e) {
      final map = e is Map ? e : const {};
      final cat = (map['category'] ?? 'متفرقات').toString();
      if (_selectedCategory != 'الكل' && cat != _selectedCategory) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final title = (map['title'] ?? '').toString().toLowerCase();
        final note = (map['note'] ?? '').toString().toLowerCase();
        if (!title.contains(q) &&
            !note.contains(q) &&
            !cat.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    Future<Uint8List> buildPdf() => _buildAccountsPdf(
          repairsProfit: repairsProfit,
          salesProfit: salesProfit,
          expensesTotal: expensesTotal,
          suppliersOut: suppliersOut,
          totalCash: totalCash,
          grossProfit: grossProfit,
          netProfit: netProfit,
          expensesItems: periodExpenses,
        );

    return Container(
      color: _surfaceBg,
      child: Column(
        children: [
          // الترويسة الإبداعية المحمية بـ SafeArea مع فلاتر الفترة المدمجة
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_emeraldDark, _emeraldMid],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x260A2E27),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.08),
                                  border: Border.all(
                                    color: _goldAccent.withValues(alpha: 0.85),
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: _goldSoft,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'الحسابات والمصاريف',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'الفترة: $_periodLabel  •  ${periodExpenses.length} مصروف',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: _goldSoft.withValues(alpha: 0.85),
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Row(
                          children: [
                            _buildHeaderIconBtn(
                              icon: Icons.print_rounded,
                              tooltip: 'طباعة تقرير الحسابات PDF',
                              onTap: _exporting
                                  ? null
                                  : () => _printReport(buildPdf),
                            ),
                            const SizedBox(width: 6),
                            _buildHeaderIconBtn(
                              icon: Icons.share_rounded,
                              tooltip: 'مشاركة تقرير الحسابات PDF',
                              onTap: _exporting
                                  ? null
                                  : () => _shareReport(buildPdf),
                            ),
                            const SizedBox(width: 6),
                            Material(
                              color: _goldAccent,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                onTap: () => _openExpenseFormDialog(),
                                borderRadius: BorderRadius.circular(12),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.add_rounded,
                                        color: _emeraldDark,
                                        size: 17,
                                      ),
                                      SizedBox(width: 2),
                                      Text(
                                        'مصروف',
                                        style: TextStyle(
                                          color: _emeraldDark,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // شريط التبديل الزجاجي للفترة الزمنية
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildPeriodSegment(
                            index: 0,
                            label: 'الكل',
                            icon: Icons.layers_rounded,
                          ),
                          _buildPeriodSegment(
                            index: 1,
                            label: 'اليوم',
                            icon: Icons.today_rounded,
                          ),
                          _buildPeriodSegment(
                            index: 2,
                            label: 'هذا الشهر',
                            icon: Icons.calendar_month_rounded,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (_exporting)
            const LinearProgressIndicator(
              color: _goldAccent,
              backgroundColor: _emeraldDark,
            ),

          Expanded(
            child: RefreshIndicator(
              color: _emeraldDark,
              onRefresh: () async {
                await _loadAccountsData();
                widget.onRefresh();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
                children: [
                  // بطاقة صافي الربح
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F172A), Color(0xFF0F766E)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.20),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'صافي الربح الحقيقي ($_periodLabel)',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'السيولة: \$${totalCash.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '\$${netProfit.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${(netProfit * tryRate).toStringAsFixed(0)} TRY   •   ${(netProfit * sypRate).toStringAsFixed(0)} SYP',
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: Color(0xFF99F6E4),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'إجمالي الأرباح قبل المصاريف: \$${grossProfit.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _statBox(
                          title: 'أرباح الصيانة',
                          value: '\$${repairsProfit.toStringAsFixed(2)}',
                          icon: Icons.build_circle_outlined,
                          color: const Color(0xFF0284C7),
                          bg: const Color(0xFFF0F9FF),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _statBox(
                          title: 'أرباح المبيعات',
                          value: '\$${salesProfit.toStringAsFixed(2)}',
                          icon: Icons.shopping_bag_outlined,
                          color: const Color(0xFFD97706),
                          bg: const Color(0xFFFFFBEB),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _statBox(
                          title: 'المصاريف',
                          value: '\$${expensesTotal.toStringAsFixed(2)}',
                          icon: Icons.trending_down_rounded,
                          color: const Color(0xFFDC2626),
                          bg: const Color(0xFFFEF2F2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'ابحث في المصاريف (بيان، فئة، ملاحظة)...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: Colors.grey.shade200),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 46,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      children: _expenseCategories.map((cat) {
                        final sel = _selectedCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text(
                              cat,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: sel
                                    ? Colors.white
                                    : const Color(0xFF334155),
                              ),
                            ),
                            selected: sel,
                            selectedColor: const Color(0xFF0F766E),
                            backgroundColor: Colors.white,
                            onSelected: (_) =>
                                setState(() => _selectedCategory = cat),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${visibleExpenses.length} بند',
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 12.5),
                      ),
                      const Text(
                        'سجل المصاريف',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (visibleExpenses.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Text(
                        'لا توجد مصاريف مطابقة للفلتر الحالي.\nاضغط على زر (+ مصروف) بالأعلى لإضافة مصروف جديد.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF64748B), height: 1.5),
                      ),
                    )
                  else
                    ...visibleExpenses.map((e) {
                      final map = e is Map ? e : const <dynamic, dynamic>{};
                      final title =
                          (map['title'] ?? map['note'] ?? 'مصروف').toString();
                      final cat = (map['category'] ?? 'متفرقات').toString();
                      final note = (map['note'] ?? '').toString();
                      final amount = _toDouble(map['amount'] ?? map['price'] ?? 0);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      color: Color(0xFF0F172A),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    note.isEmpty ? cat : '$cat • $note',
                                    style: const TextStyle(
                                      color: Color(0xFF64748B),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '-\$${amount.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: Color(0xFFDC2626),
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 19,
                                color: Color(0xFF0F766E),
                              ),
                              onPressed: () =>
                                  _openExpenseFormDialog(existing: map),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                                color: Color(0xFFDC2626),
                              ),
                              onPressed: () => _deleteExpense(map),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}