import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../database_helper.dart';
import '../utils/pdf_helper.dart';

typedef PdfTableRow = List<String>;

class DebtsTab extends StatefulWidget {
  final List repairs;
  final VoidCallback onRefresh;

  const DebtsTab({
    super.key,
    required this.repairs,
    required this.onRefresh,
  });

  @override
  State<DebtsTab> createState() => _DebtsTabState();
}

class _DebtsTabState extends State<DebtsTab> {
  String _searchQuery = '';
  String _typeFilter = 'الكل';
  List _manualDebts = [];
  List _sales = [];
  Map _settings = {};
  bool _loading = true;
  bool _exporting = false;

  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _settings = Map.from(DatabaseHelper.defaultSettings);
    _loadDebtsData();
  }

  @override
  void didUpdateWidget(covariant DebtsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadDebtsData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future _loadDebtsData() async {
    try {
      final s = await DatabaseHelper.instance.getSettings();
      final m = await DatabaseHelper.instance.getAllManualDebts();
      final sales = await DatabaseHelper.instance.getAllSales();
      if (!mounted) return;
      setState(() {
        _settings = s;
        _manualDebts = m;
        _sales = sales;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  double _toDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return double.tryParse(val == null ? '0' : val.toString()) ?? 0.0;
  }

  int _toInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val == null ? '0' : val.toString()) ?? 0;
  }

  void _selectAllOnTap(TextEditingController ctrl) {
    if (ctrl.text.isNotEmpty) {
      ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: ctrl.text.length,
      );
    }
  }

  List _collectOpenDebts() {
    final result = [];

    // 1. ديون الصيانة (تُستثنى الأجهزة المرفوضة)
    for (final item in widget.repairs) {
      if (item is Map) {
        final status = (item['status'] ?? '').toString().trim();
        if (status == 'مرفوض') continue;
        final total = _toDouble(item['price']);
        final paid = _toDouble(item['paid_amount']);
        final rem = total - paid;
        if (rem > 0.009) {
          result.add({
            'source_type': 'repair',
            'source_id': _toInt(item['id']),
            'customer_name': (item['customer_name'] ?? '').toString(),
            'phone': (item['phone'] ?? '').toString(),
            'title': (item['device_model'] ?? '').toString(),
            'subtitle': (item['issue'] ?? 'صيانة جهاز').toString(),
            'total': total,
            'paid': paid,
            'remaining': rem,
            'created_at': (item['created_at'] ?? '').toString(),
          });
        }
      }
    }

    // 2. ديون المبيعات الآجلة (مباشرة من جدول sales بدون تكرار)
    for (final item in _sales) {
      if (item is Map) {
        final total = _toDouble(item['total_price']);
        final paid = _toDouble(item['paid_amount']);
        final rem = total - paid;
        if (rem > 0.009) {
          final qty = _toInt(item['quantity']) > 0 ? _toInt(item['quantity']) : 1;
          result.add({
            'source_type': 'sale',
            'source_id': _toInt(item['id']),
            'customer_name': (item['customer_name'] ?? 'زبون').toString(),
            'phone': '',
            'title': '${item['item_name']} (×$qty)',
            'subtitle': 'مبيعات • ${item['category'] ?? ''}',
            'total': total,
            'paid': paid,
            'remaining': rem,
            'created_at': (item['created_at'] ?? '').toString(),
          });
        }
      }
    }

    // 3. الديون اليدوية
    for (final item in _manualDebts) {
      if (item is Map) {
        final total = _toDouble(item['total_amount']);
        final paid = _toDouble(item['paid_amount']);
        final rem = total - paid;
        if (rem > 0.009) {
          result.add({
            'source_type': 'manual',
            'source_id': _toInt(item['id']),
            'customer_name': (item['customer_name'] ?? '').toString(),
            'phone': (item['phone'] ?? '').toString(),
            'title': (item['description'] ?? 'دين يدوي').toString(),
            'subtitle': 'دين مباشر',
            'total': total,
            'paid': paid,
            'remaining': rem,
            'created_at': (item['created_at'] ?? '').toString(),
          });
        }
      }
    }

    return result;
  }

  List _filterDebts(List openDebts) {
    final out = [];
    final q = _searchQuery.trim().toLowerCase();

    for (final d in openDebts) {
      final paid = _toDouble(d['paid']);
      if (_typeFilter == 'صيانة' && d['source_type'] != 'repair') continue;
      if (_typeFilter == 'مبيعات' && d['source_type'] != 'sale') continue;
      if (_typeFilter == 'دين يدوي' && d['source_type'] != 'manual') continue;
      if (_typeFilter == 'مسددة جزئياً' && paid <= 0.009) continue;

      if (q.isNotEmpty) {
        final n = d['customer_name'].toString().toLowerCase();
        final p = d['phone'].toString().toLowerCase();
        final t = d['title'].toString().toLowerCase();
        if (!n.contains(q) && !p.contains(q) && !t.contains(q)) continue;
      }
      out.add(d);
    }
    return out;
  }

  void _showAddManualDebtSheet() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final totalCtrl = TextEditingController();
    final paidCtrl = TextEditingController();

    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          top: 16,
          left: 16,
          right: 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const Text(
                'تسجيل دين جديد',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      onTap: () => _selectAllOnTap(nameCtrl),
                      decoration: InputDecoration(
                        labelText: 'اسم الزبون *',
                        prefixIcon: const Icon(Icons.person_outline, size: 20),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      onTap: () => _selectAllOnTap(phoneCtrl),
                      decoration: InputDecoration(
                        labelText: 'الهاتف',
                        prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                onTap: () => _selectAllOnTap(descCtrl),
                decoration: InputDecoration(
                  labelText: 'البيان / سبب الدين *',
                  prefixIcon: const Icon(Icons.description_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: totalCtrl,
                      onTap: () => _selectAllOnTap(totalCtrl),
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'المبلغ الإجمالي \$ *',
                        hintText: '0.0',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: paidCtrl,
                      onTap: () => _selectAllOnTap(paidCtrl),
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'المدفوع (اختياري) \$',
                        hintText: '0.0',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () async {
                  final total = double.tryParse(totalCtrl.text.trim()) ?? 0.0;
                  final paid = double.tryParse(paidCtrl.text.trim()) ?? 0.0;
                  if (nameCtrl.text.trim().isEmpty ||
                      descCtrl.text.trim().isEmpty ||
                      total <= 0) {
                    return;
                  }
                  final safePaid =
                      paid > total ? total : (paid < 0 ? 0.0 : paid);
                  await DatabaseHelper.instance.insertManualDebt({
                    'customer_name': nameCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    'description': descCtrl.text.trim(),
                    'total_amount': total,
                    'paid_amount': safePaid,
                    'created_at': DateTime.now().toString().substring(0, 16),
                  });
                  HapticFeedback.mediumImpact();
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _loadDebtsData();
                  widget.onRefresh();
                },
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('حفظ الدين', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future _deleteManualDebt(dynamic debt) async {
    final id = _toInt(debt['source_id']);
    if (id <= 0 || debt['source_type'] != 'manual') return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('حذف الدين اليدوي'),
        content: Text(
          'هل تريد حذف دين "${debt['customer_name']}" (${debt['title']}) مع جميع دفعاته؟',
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
    await DatabaseHelper.instance.deleteManualDebtCompletely(id);
    HapticFeedback.mediumImpact();
    await _loadDebtsData();
    widget.onRefresh();
  }

  void _showPaymentDialog(dynamic debt) {
    final remaining = _toDouble(debt['remaining']);
    final amountCtrl = TextEditingController(
      text: remaining.toStringAsFixed(2),
    );
    final noteCtrl = TextEditingController();

    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'تسديد دفعة - ${debt['customer_name']}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'المتبقي الحالي: \$${remaining.toStringAsFixed(2)}',
              style: const TextStyle(
                color: Color(0xFFB91C1C),
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountCtrl,
              autofocus: true,
              onTap: () => _selectAllOnTap(amountCtrl),
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'المبلغ المدفوع الآن (\$)',
                prefixIcon: const Icon(Icons.payments_outlined),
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
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
            ),
            onPressed: () async {
              final payNow = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
              if (payNow <= 0) return;

              final sourceType = debt['source_type'].toString();
              final sourceId = _toInt(debt['source_id']);

              await DatabaseHelper.instance.recordDebtPayment(
                sourceType: sourceType,
                sourceId: sourceId,
                requestedAmount: payNow,
                note: noteCtrl.text.trim(),
              );

              HapticFeedback.mediumImpact();
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadDebtsData();
              widget.onRefresh();
            },
            child: const Text('تأكيد التسديد'),
          ),
        ],
      ),
    );
  }

  Future _copyStatement(dynamic debt, List payments) async {
    final shopName = (_settings['shop_name'] ?? 'عالم الصيانة').toString().trim();
    final buffer = StringBuffer();
    buffer.writeln('🧾 *كشف حساب - $shopName*');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('👤 *الزبون:* ${debt['customer_name']}');
    if (debt['phone'].toString().isNotEmpty) {
      buffer.writeln('📞 *الهاتف:* ${debt['phone']}');
    }
    buffer.writeln('📌 *البيان:* ${debt['title']}');
    buffer.writeln('📅 *التاريخ:* ${debt['created_at']}');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln(
      '💰 *الإجمالي:* \$${_toDouble(debt['total']).toStringAsFixed(2)}',
    );
    buffer.writeln(
      '✅ *المدفوع:* \$${_toDouble(debt['paid']).toStringAsFixed(2)}',
    );
    buffer.writeln(
      '🔴 *المتبقي:* \$${_toDouble(debt['remaining']).toStringAsFixed(2)}',
    );

    if (payments.isNotEmpty) {
      buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
      buffer.writeln('📋 *سجل الدفعات:*');
      for (final p in payments) {
        final note = (p['note'] ?? '').toString();
        final noteStr = note.isNotEmpty ? ' ($note)' : '';
        buffer.writeln(
          '• \$${_toDouble(p['amount']).toStringAsFixed(2)} بتاريخ ${p['created_at']}$noteStr',
        );
      }
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    HapticFeedback.mediumImpact();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ الكشف التفصيلي بنجاح! يمكنك لصقه الآن في واتساب'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF0F766E),
      ),
    );
  }

  Future _showDetailedStatement(dynamic debt) async {
    HapticFeedback.lightImpact();
    final payments = await DatabaseHelper.instance.getDebtPayments(
      debt['source_type'].toString(),
      _toInt(debt['source_id']),
    );

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'كشف حساب تفصيلي',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Row(
                    children: [
                      if (debt['source_type'] == 'manual')
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFDC2626),
                          ),
                          tooltip: 'حذف الدين اليدوي',
                          onPressed: () {
                            Navigator.pop(ctx);
                            _deleteManualDebt(debt);
                          },
                        ),
                      FilledButton.tonalIcon(
                        onPressed: () => _copyStatement(debt, payments),
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('نسخ نص'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    _detailRow('الزبون', debt['customer_name'].toString()),
                    _detailRow(
                      'الهاتف',
                      debt['phone'].toString().isEmpty
                          ? 'غير مسجل'
                          : debt['phone'].toString(),
                    ),
                    _detailRow('البيان', debt['title'].toString()),
                    _detailRow('التاريخ', debt['created_at'].toString()),
                    const Divider(height: 18),
                    _detailRow(
                      'الإجمالي',
                      '\$${_toDouble(debt['total']).toStringAsFixed(2)}',
                    ),
                    _detailRow(
                      'المدفوع',
                      '\$${_toDouble(debt['paid']).toStringAsFixed(2)}',
                      valueColor: const Color(0xFF0F766E),
                    ),
                    _detailRow(
                      'المتبقي',
                      '\$${_toDouble(debt['remaining']).toStringAsFixed(2)}',
                      valueColor: const Color(0xFFB91C1C),
                      bold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'سجل الدفعات المسددة:',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (payments.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'لا توجد دفعات مسجلة بعد لهذا الدين.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ...payments.map((p) {
                  final note = (p['note'] ?? '').toString();
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      radius: 16,
                      backgroundColor: Color(0xFFCCFBF1),
                      child: Icon(
                        Icons.check,
                        size: 16,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                    title: Text(
                      'دفعة: \$${_toDouble(p['amount']).toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      note.isEmpty
                          ? '${p['created_at']}'
                          : '${p['created_at']} • $note',
                      style: const TextStyle(fontSize: 11),
                    ),
                  );
                }),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        PdfHelper.generateDebtStatement(
                          debt,
                          payments,
                          shareOnly: false,
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: const Text('طباعة PDF'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        PdfHelper.generateDebtStatement(
                          debt,
                          payments,
                          shareOnly: true,
                        );
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('مشاركة PDF'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _showPaymentDialog(debt);
                },
                icon: const Icon(Icons.payments_outlined),
                label: const Text('تسديد دفعة جديدة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<Uint8List> _buildAllDebtsPdf(dynamic sourceList) async {
    final regularFont = await PdfGoogleFonts.cairoRegular();
    final boldFont = await PdfGoogleFonts.cairoBold();

    final shopName = (_settings['shop_name'] ?? 'عالم الصيانة').toString().trim();
    final shopAddress = (_settings['shop_address'] ?? '').toString().trim();
    final tryRate =
        double.tryParse((_settings['try_rate'] ?? '52.0').toString()) ?? 52.0;
    final sypRate =
        double.tryParse((_settings['syp_rate'] ?? '150').toString()) ?? 150.0;

    final items = sourceList is Iterable ? sourceList.toList() : const [];
    double totalRem = 0;
    final List<PdfTableRow> rows = [];

    for (final d in items) {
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
                      'كشف الديون المستحقة',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#2DD4BF'),
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'التاريخ: $dateStr  •  عدد الحسابات: ${items.length}',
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
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#0F766E'),
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {4: pw.Alignment.centerRight},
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

  Future _printAllDebts(dynamic sourceList) async {
    final items = sourceList is Iterable ? sourceList.toList() : const [];
    if (_exporting || items.isEmpty) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _buildAllDebtsPdf(items);
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'كشف_الديون_المستحقة.pdf',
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

  Future _shareAllDebts(dynamic sourceList) async {
    final items = sourceList is Iterable ? sourceList.toList() : const [];
    if (_exporting || items.isEmpty) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _buildAllDebtsPdf(items);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'debts_summary.pdf',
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

  Widget _detailRow(
    String label,
    String value, {
    Color? valueColor,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? const Color(0xFF0F172A),
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              fontSize: bold ? 15 : 13,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final openDebts = _collectOpenDebts();
    final debts = _filterDebts(openDebts);

    double totalRem = 0;
    double totalOrig = 0;
    for (final d in openDebts) {
      totalRem += _toDouble(d['remaining']);
      totalOrig += _toDouble(d['total']);
    }

    final collectionRate = totalOrig <= 0.009
        ? 1.0
        : ((totalOrig - totalRem).clamp(0.0, totalOrig)) / totalOrig;

    final tryRate =
        double.tryParse((_settings['try_rate'] ?? '52.0').toString()) ?? 52.0;
    final sypRate =
        double.tryParse((_settings['syp_rate'] ?? '150').toString()) ?? 150.0;

    return Column(
      children: [
        if (_exporting)
          const LinearProgressIndicator(
            color: Color(0xFF2DD4BF),
            backgroundColor: Color(0xFF0F172A),
          ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 10),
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
                color: const Color(0xFF0F172A).withValues(alpha: 0.25),
                blurRadius: 14,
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
                    'إجمالي الديون المستحقة (${openDebts.length} حساب)',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: debts.isEmpty || _exporting
                            ? null
                            : () => _printAllDebts(debts),
                        icon: const Icon(
                          Icons.print_rounded,
                          color: Color(0xFF2DD4BF),
                          size: 20,
                        ),
                        tooltip: 'طباعة كشف الديون PDF',
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: debts.isEmpty || _exporting
                            ? null
                            : () => _shareAllDebts(debts),
                        icon: const Icon(
                          Icons.share_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        tooltip: 'مشاركة كشف الديون PDF',
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '\$${totalRem.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${(totalRem * tryRate).toStringAsFixed(0)} TRY  •  ${(totalRem * sypRate).toStringAsFixed(0)} SYP',
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: Color(0xFF99F6E4),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: _showAddManualDebtSheet,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2DD4BF),
                      foregroundColor: const Color(0xFF0F172A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    label: const Text(
                      'دين جديد',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'نسبة التحصيل الإجمالية',
                    style: TextStyle(color: Colors.white60, fontSize: 11.5),
                  ),
                  Text(
                    '${(collectionRate * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(
                      color: Color(0xFF2DD4BF),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: collectionRate,
                  minHeight: 6,
                  backgroundColor: Colors.white12,
                  valueColor: const AlwaysStoppedAnimation(Color(0xFF2DD4BF)),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              hintText: 'ابحث باسم الزبون، الهاتف، أو البيان...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: ['الكل', 'صيانة', 'مبيعات', 'دين يدوي', 'مسددة جزئياً']
                .map((type) {
              final selected = _typeFilter == type;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  label: Text(
                    type,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: selected ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                  selected: selected,
                  selectedColor: const Color(0xFF0F766E),
                  backgroundColor: Colors.white,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _typeFilter = type);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : debts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 56,
                            color: Colors.green.shade400,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'لا توجد ديون مفتوحة في هذا القسم.',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                      itemCount: debts.length,
                      itemBuilder: (_, index) {
                        final debt = debts[index];
                        final sourceType = debt['source_type'].toString();
                        final total = _toDouble(debt['total']);
                        final paid = _toDouble(debt['paid']);
                        final rem = _toDouble(debt['remaining']);
                        final progress =
                            total > 0 ? (paid / total).clamp(0.0, 1.0) : 0.0;

                        final badgeLabel = sourceType == 'manual'
                            ? 'يدوي'
                            : sourceType == 'sale'
                                ? 'مبيعات'
                                : 'صيانة';
                        final badgeBg = sourceType == 'manual'
                            ? const Color(0xFFFEF3C7)
                            : sourceType == 'sale'
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFE0F2FE);
                        final badgeColor = sourceType == 'manual'
                            ? const Color(0xFFB45309)
                            : sourceType == 'sale'
                                ? const Color(0xFF15803D)
                                : const Color(0xFF0369A1);

                        return InkWell(
                          onTap: () => _showDetailedStatement(debt),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  '${debt['customer_name']}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16,
                                                    color: Color(0xFF0F172A),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: badgeBg,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  badgeLabel,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: badgeColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            debt['phone'].toString().isEmpty
                                                ? '${debt['title']}'
                                                : '${debt['title']} • ${debt['phone']}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        'متبقي \$${rem.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          color: Color(0xFFB91C1C),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'مدفوع: \$${paid.toStringAsFixed(2)} من \$${total.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                    Text(
                                      '${(progress * 100).toStringAsFixed(0)}%',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F766E),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 5,
                                    backgroundColor: const Color(0xFFE2E8F0),
                                    valueColor: const AlwaysStoppedAnimation(
                                      Color(0xFF0F766E),
                                    ),
                                  ),
                                ),
                                const Divider(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () =>
                                            _showDetailedStatement(debt),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              const Color(0xFF0F172A),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.receipt_long_outlined,
                                          size: 17,
                                        ),
                                        label: const Text('كشف تفصيلي'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed: () =>
                                            _showPaymentDialog(debt),
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF0F766E),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.payments_outlined,
                                          size: 17,
                                        ),
                                        label: const Text('تسديد دفعة'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}