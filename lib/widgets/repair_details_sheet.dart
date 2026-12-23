import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../database_helper.dart';
import '../utils/pdf_helper.dart';

void showRepairDetailsSheet(
  BuildContext context,
  dynamic item,
  VoidCallback onChanged,
) {
  HapticFeedback.lightImpact();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => _RepairDetailsContent(
      item: item,
      onChanged: onChanged,
    ),
  );
}

class _RepairDetailsContent extends StatefulWidget {
  final dynamic item;
  final VoidCallback onChanged;

  const _RepairDetailsContent({
    required this.item,
    required this.onChanged,
  });

  @override
  State<_RepairDetailsContent> createState() => _RepairDetailsContentState();
}

class _RepairDetailsContentState extends State<_RepairDetailsContent> {
  bool _isEditing = false;
  bool _loadingLogs = true;
  List<dynamic> _logs = [];
  late double _currentCost;

  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _conditionCtrl;
  late TextEditingController _accessoriesCtrl;
  late TextEditingController _issueCtrl;
  late TextEditingController _costCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _paidCtrl;
  late TextEditingController _rejectionReasonCtrl;
  late String _status;

  final List<String> _statuses = const [
    'قيد الفحص',
    'قيد الصيانة',
    'جاهز للتسليم',
    'تم التسليم',
    'مرفوض',
  ];

  double _toDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '0') ?? 0.0;
  }

  int _toInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString() ?? '0') ?? 0;
  }

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _currentCost = _toDouble(it['cost']);
    _nameCtrl =
        TextEditingController(text: (it['customer_name'] ?? '').toString());
    _phoneCtrl = TextEditingController(text: (it['phone'] ?? '').toString());
    _modelCtrl =
        TextEditingController(text: (it['device_model'] ?? '').toString());
    _conditionCtrl = TextEditingController(
        text: (it['device_condition'] ?? 'يعمل').toString());
    _accessoriesCtrl =
        TextEditingController(text: (it['accessories'] ?? '').toString());
    _issueCtrl = TextEditingController(text: (it['issue'] ?? '').toString());
    _costCtrl = TextEditingController(text: _currentCost.toString());
    _priceCtrl = TextEditingController(text: _toDouble(it['price']).toString());
    _paidCtrl =
        TextEditingController(text: _toDouble(it['paid_amount']).toString());
    _rejectionReasonCtrl =
        TextEditingController(text: (it['rejection_reason'] ?? '').toString());
    _status = (it['status'] ?? 'قيد الفحص').toString();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    try {
      final id = widget.item['id'] as int;
      final rows = await DatabaseHelper.instance.getRepairLogs(id);
      if (!mounted) return;
      setState(() {
        _logs = rows;
        _loadingLogs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingLogs = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _modelCtrl.dispose();
    _conditionCtrl.dispose();
    _accessoriesCtrl.dispose();
    _issueCtrl.dispose();
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _paidCtrl.dispose();
    _rejectionReasonCtrl.dispose();
    super.dispose();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'قيد الفحص':
        return const Color(0xFFF59E0B);
      case 'قيد الصيانة':
        return const Color(0xFF3B82F6);
      case 'جاهز للتسليم':
        return const Color(0xFF10B981);
      case 'تم التسليم':
        return Colors.blueGrey;
      case 'مرفوض':
        return const Color(0xFFDC2626);
      default:
        return Colors.black54;
    }
  }

  Color _paymentStatusColor(String payStatus) {
    switch (payStatus) {
      case 'نقدي':
        return const Color(0xFF059669);
      case 'دفعة جزئية':
        return const Color(0xFFD97706);
      case 'دين':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF64748B);
    }
  }

  String _formatDateTime(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '—';
    final dt = DateTime.tryParse(trimmed);
    if (dt == null) return trimmed;
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$y/$m/$d • $h:$min';
  }

  // ===================== سحب قطعة غيار من المستودع =====================
  Future<void> _openConsumePartDialog() async {
    HapticFeedback.lightImpact();
    final products = await DatabaseHelper.instance.getAvailableProducts();
    if (!mounted) return;

    if (products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد قطع متوفرة في المستودع حالياً (الكمية 0).'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFD97706),
        ),
      );
      return;
    }

    String search = '';
    Map<dynamic, dynamic>? selectedProduct;
    int qty = 1;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final filtered = products.where((p) {
            if (search.isEmpty) return true;
            final q = search.toLowerCase();
            final name = (p['name'] ?? '').toString().toLowerCase();
            final barcode = (p['barcode'] ?? '').toString().toLowerCase();
            final cat = (p['category'] ?? '').toString().toLowerCase();
            return name.contains(q) || barcode.contains(q) || cat.contains(q);
          }).toList();

          final maxStock = selectedProduct != null
              ? _toInt(selectedProduct!['stock_qty'])
              : 1;
          final unitCost = selectedProduct != null
              ? _toDouble(selectedProduct!['cost_price'])
              : 0.0;

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.inventory_2_outlined, color: Color(0xFF0F766E)),
                SizedBox(width: 8),
                Text(
                  'سحب قطعة من المستودع',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    onChanged: (v) => setLocal(() => search = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم القطعة أو الباركود...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'لا توجد قطع مطابقة للبحث.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, idx) {
                              final prod = filtered[idx] as Map;
                              final isSel = selectedProduct != null &&
                                  selectedProduct!['id'] == prod['id'];
                              final stock = _toInt(prod['stock_qty']);
                              final cost = _toDouble(prod['cost_price']);

                              return InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setLocal(() {
                                    selectedProduct = prod;
                                    qty = 1;
                                  });
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? const Color(0xFF0F766E)
                                            .withValues(alpha: 0.10)
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSel
                                          ? const Color(0xFF0F766E)
                                          : Colors.grey.shade200,
                                      width: isSel ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              (prod['name'] ?? '').toString(),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13.5,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${prod['category'] ?? ''} • المتوفر: $stock',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '\$${cost.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F766E),
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  if (selectedProduct != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF0F766E).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'الكمية المسحوبة:',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF334155),
                                ),
                              ),
                              Text(
                                'الإجمالي: \$${(unitCost * qty).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: qty > 1
                                    ? () => setLocal(() => qty--)
                                    : null,
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Text(
                                '$qty',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: qty < maxStock
                                    ? () => setLocal(() => qty++)
                                    : null,
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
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
                onPressed: selectedProduct == null
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: const Text('سحب وإضافة للتكلفة'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && selectedProduct != null && mounted) {
      final repairId = widget.item['id'] as int;
      final productId = _toInt(selectedProduct!['id']);
      final addedCost = _toDouble(selectedProduct!['cost_price']) * qty;

      final ok = await DatabaseHelper.instance.consumeProductForRepair(
        repairId: repairId,
        productId: productId,
        quantity: qty,
      );

      if (!mounted) return;
      if (ok) {
        HapticFeedback.mediumImpact();
        setState(() {
          _currentCost += addedCost;
          _costCtrl.text = _currentCost.toStringAsFixed(2);
        });
        await _loadLogs();
        widget.onChanged();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم سحب "${selectedProduct!['name']}" (×$qty) وإضافة \$${addedCost.toStringAsFixed(2)} للتكلفة.',
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF059669),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر سحب القطعة، تأكد من توفر الكمية في المستودع.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Future<void> _saveEdits() async {
    if (_nameCtrl.text.trim().isEmpty || _modelCtrl.text.trim().isEmpty) {
      HapticFeedback.vibrate();
      return;
    }

    final id = widget.item['id'] as int;
    final newCost = double.tryParse(_costCtrl.text.trim()) ?? 0.0;
    final newPrice = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final rawPaid = double.tryParse(_paidCtrl.text.trim()) ?? 0.0;
    final safePaid = (newPrice > 0 && rawPaid > newPrice)
        ? newPrice
        : (rawPaid < 0 ? 0.0 : rawPaid);

    final Map<String, dynamic> updates = {
      'customer_name': _nameCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'device_model': _modelCtrl.text.trim(),
      'device_condition': _conditionCtrl.text.trim(),
      'accessories': _accessoriesCtrl.text.trim(),
      'issue': _issueCtrl.text.trim(),
      'cost': newCost < 0 ? 0.0 : newCost,
      'price': newPrice < 0 ? 0.0 : newPrice,
      'paid_amount': safePaid,
      'status': _status,
      'rejection_reason': _rejectionReasonCtrl.text.trim(),
    };

    final existingDelivered =
        (widget.item['delivered_at'] ?? '').toString().trim();
    if ((_status == 'تم التسليم' || _status == 'مرفوض') &&
        existingDelivered.isEmpty) {
      updates['delivered_at'] = DateTime.now().toIso8601String();
    }

    await DatabaseHelper.instance.updateRepair(id, updates);

    await DatabaseHelper.instance.addRepairLog(
      repairId: id,
      action: 'تعديل بيانات السند',
      note:
          'الحالة: $_status | السعر: \$${newPrice.toStringAsFixed(2)} | المدفوع: \$${safePaid.toStringAsFixed(2)}',
      amount: safePaid,
    );

    HapticFeedback.mediumImpact();
    if (mounted) Navigator.pop(context);
    widget.onChanged();
  }

  Future<void> _confirmDelete() async {
    HapticFeedback.mediumImpact();
    final settings = await DatabaseHelper.instance.getSettings();
    final double sypRate =
        double.tryParse(settings['syp_rate'] ?? '150') ?? 150;

    final price = _toDouble(widget.item['price']);
    final paid = _toDouble(widget.item['paid_amount']);
    final remaining = (price - paid) > 0 ? (price - paid) : 0.0;
    final currency = (widget.item['payment_currency'] ?? 'USD').toString();
    final hasMoney = paid > 0 || remaining > 0;

    String formatWithCurrency(double usd) {
      if (currency == 'SYP') {
        return '\$${usd.toStringAsFixed(2)} (≈ ${(usd * sypRate).toStringAsFixed(0)} ل.س)';
      }
      return '\$${usd.toStringAsFixed(2)}';
    }

    if (!mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(
              hasMoney
                  ? Icons.warning_amber_rounded
                  : Icons.delete_outline_rounded,
              color: Colors.redAccent,
            ),
            const SizedBox(width: 8),
            const Text('تأكيد حذف السند'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'هل أنت متأكد من حذف سند "${widget.item['device_model']}" للزبون "${widget.item['customer_name']}"؟',
            ),
            if (hasMoney) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFDC2626).withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'تنبيه مالي مهم:',
                      style: TextStyle(
                        color: Color(0xFFDC2626),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (paid > 0)
                      Text(
                        '• مبلغ مدفوع: ${formatWithCurrency(paid)}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    if (remaining > 0)
                      Text(
                        '• دين متبقي: ${formatWithCurrency(remaining)}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    const SizedBox(height: 6),
                    const Text(
                      'حذف هذا السند سيؤدي إلى سحب هذه المبالغ من الصندوق والديون نهائياً ولا يمكن التراجع.',
                      style: TextStyle(
                        color: Color(0xFF991B1B),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف نهائياً'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final id = widget.item['id'] as int;
      await DatabaseHelper.instance.deleteRepairCompletely(id);
      HapticFeedback.heavyImpact();
      if (mounted) Navigator.pop(context);
      widget.onChanged();
    }
  }

  Future<void> _copyWhatsAppMessage() async {
    final settings = await DatabaseHelper.instance.getSettings();
    final shopName = (settings['shop_name'] ?? 'عالم الصيانة').trim();
    final id = widget.item['id'];
    final price = _toDouble(widget.item['price']);
    final paid = _toDouble(widget.item['paid_amount']);
    final remaining = (price - paid) > 0 ? (price - paid) : 0.0;
    final warrantyDays = _toInt(widget.item['warranty_days']);
    final rejectionReason =
        (widget.item['rejection_reason'] ?? '').toString().trim();

    final buffer = StringBuffer();
    buffer.writeln('مرحباً أستاذ *${widget.item['customer_name']}* 🌹');
    buffer.writeln('من *$shopName* (سند رقم #$id):');
    buffer.writeln('📱 *الجهاز:* ${widget.item['device_model']}');
    buffer.writeln('🔧 *العطل:* ${widget.item['issue']}');

    if (_status == 'جاهز للتسليم') {
      buffer.writeln('✅ *الحالة:* جهازك جاهز للتسليم الآن!');
    } else if (_status == 'مرفوض') {
      buffer.writeln('❌ *الحالة:* مرفوض / تعذّر الإصلاح');
      if (rejectionReason.isNotEmpty) {
        buffer.writeln('📝 *السبب:* $rejectionReason');
      }
    } else {
      buffer.writeln('📌 *الحالة الحالية:* $_status');
    }

    if (price > 0) {
      buffer.writeln('💰 *التكلفة:* \$${price.toStringAsFixed(2)}');
      buffer.writeln('💵 *المدفوع:* \$${paid.toStringAsFixed(2)}');
      if (remaining > 0) {
        buffer.writeln('🔴 *المتبقي:* \$${remaining.toStringAsFixed(2)}');
      } else {
        buffer.writeln('✅ *الحساب:* خالص بالكامل');
      }
    }

    if (warrantyDays > 0) {
      buffer.writeln('🛡️ *الضمان:* $warrantyDays يوم');
    }

    buffer.writeln('أهلاً وسهلاً بك في أي وقت.');

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    HapticFeedback.mediumImpact();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ رسالة الواتساب! يمكنك لصقها وإرسالها للزبون الآن'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF0F766E),
      ),
    );
  }

  Widget _infoRow(
    String label,
    String value, {
    Color? valueColor,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value.isEmpty ? '—' : value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: valueColor ?? const Color(0xFF0F172A),
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                fontSize: bold ? 15 : 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.history_rounded, size: 18, color: Color(0xFF0F766E)),
              SizedBox(width: 6),
              Text(
                'سجل حركات الجهاز',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loadingLogs)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_logs.isEmpty)
            Text(
              'لا توجد حركات مسجلة بعد لهذا الجهاز.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
            )
          else
            ..._logs.map((log) {
              final action = (log['action'] ?? '').toString();
              final note = (log['note'] ?? '').toString();
              final createdAt = (log['created_at'] ?? '').toString();
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            action,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          if (note.isNotEmpty)
                            Text(
                              note,
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                              ),
                            ),
                          Text(
                            _formatDateTime(createdAt),
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildViewMode() {
    final it = widget.item;
    final cost = _currentCost;
    final price = _toDouble(it['price']);
    final paid = _toDouble(it['paid_amount']);
    final remaining = (price - paid) > 0 ? (price - paid) : 0.0;
    final isDelivered = _status == 'تم التسليم';
    final profit = (_status == 'مرفوض' || price <= 0) ? 0.0 : (price - cost);
    final profitLabel = isDelivered
        ? 'صافي الربح (السعر - التكلفة)'
        : (_status == 'مرفوض'
            ? 'صافي الربح (السعر - التكلفة)'
            : 'الربح المتوقع (يُحسب عند التسليم)');
    final profitColor = isDelivered
        ? (profit >= 0 ? const Color(0xFF34D399) : const Color(0xFFF87171))
        : (_status == 'مرفوض'
            ? Colors.white60
            : (profit >= 0
                ? const Color(0xFFFBBF24)
                : const Color(0xFFF87171)));

    final warrantyDays = _toInt(it['warranty_days']);
    final rawCurrency = (it['payment_currency'] ?? 'USD').toString();
    final currency = rawCurrency == 'SYP' ? 'SYP' : 'USD';
    final deliveredAt = (it['delivered_at'] ?? '').toString();
    final rejectionReason = (it['rejection_reason'] ?? '').toString().trim();
    final isReturned = _toInt(it['is_returned_to_customer']) == 1;
    final color = _statusColor(_status);
    final payStatus = DatabaseHelper.getPaymentStatus(price, paid);
    final payColor = _paymentStatusColor(payStatus);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${it['device_model']} (#${it['id']})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            IconButton(
              tooltip: 'تعديل التذكرة',
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() => _isEditing = true);
              },
              icon: const Icon(Icons.edit_outlined, color: Color(0xFF0F766E)),
            ),
            IconButton(
              tooltip: 'حذف التذكرة',
              onPressed: _confirmDelete,
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _status,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              if (price > 0 && _status != 'مرفوض')
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: payColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    payStatus,
                    style: TextStyle(
                      color: payColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (warrantyDays > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'ضمان $warrantyDays يوم',
                    style: const TextStyle(
                      color: Color(0xFF0F766E),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              _infoRow('الزبون', (it['customer_name'] ?? '').toString()),
              _infoRow('الهاتف', (it['phone'] ?? '').toString()),
              _infoRow('تاريخ الاستلام',
                  _formatDateTime((it['created_at'] ?? '').toString())),
              if (deliveredAt.isNotEmpty)
                _infoRow(
                  _status == 'مرفوض' ? 'تاريخ الرفض' : 'تاريخ التسليم',
                  _formatDateTime(deliveredAt),
                ),
              const Divider(height: 16),
              _infoRow('حالة الاستلام',
                  (it['device_condition'] ?? 'يعمل').toString()),
              _infoRow('الملحقات', (it['accessories'] ?? '').toString()),
              _infoRow('العطل', (it['issue'] ?? '').toString()),
              if (_status == 'مرفوض') ...[
                const Divider(height: 16),
                _infoRow(
                  'سبب الرفض',
                  rejectionReason.isEmpty ? 'تعذّر الإصلاح' : rejectionReason,
                  valueColor: const Color(0xFFDC2626),
                ),
                _infoRow(
                  'وضع الجهاز',
                  isReturned ? 'تم تسليمه للزبون' : 'ما زال في الورشة',
                  valueColor: isReturned ? Colors.blueGrey : Colors.orange,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _darkRow('التكلفة علينا', '\$${cost.toStringAsFixed(2)}',
                  Colors.white70),
              _darkRow('السعر للزبون', '\$${price.toStringAsFixed(2)}',
                  Colors.white),
              _darkRow(
                'المدفوع ($currency)',
                '\$${paid.toStringAsFixed(2)}',
                const Color(0xFF2DD4BF),
              ),
              _darkRow(
                'المتبقي (دين)',
                '\$${remaining.toStringAsFixed(2)}',
                remaining > 0 ? const Color(0xFFF87171) : Colors.white60,
              ),
              const Divider(color: Colors.white12, height: 16),
              _darkRow(
                profitLabel,
                '\$${profit.toStringAsFixed(2)}',
                profitColor,
                bold: true,
              ),
            ],
          ),
        ),
        if (_status != 'مرفوض') ...[
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _openConsumePartDialog,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFFFBEB),
              foregroundColor: const Color(0xFFB45309),
              side: BorderSide(
                color: const Color(0xFFD97706).withValues(alpha: 0.35),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.inventory_2_outlined, size: 19),
            label: const Text(
              'سحب قطعة غيار من المستودع',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _buildTimelineSection(),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _copyWhatsAppMessage,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F766E),
                  side: const BorderSide(color: Color(0xFF0F766E)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.chat_outlined, size: 18),
                label: const Text('نسخ رسالة واتساب'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() => _isEditing = true);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('تعديل التذكرة'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  PdfHelper.generateRepairReceipt(widget.item,
                      shareOnly: false);
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F172A),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('طباعة سند PDF'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  PdfHelper.generateRepairReceipt(widget.item, shareOnly: true);
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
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
      ],
    );
  }

  Widget _darkRow(String label, String value, Color color,
      {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(label,
                style: const TextStyle(color: Colors.white60, fontSize: 13)),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              fontSize: bold ? 15 : 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditMode() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'تعديل بيانات التذكرة',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            TextButton(
              onPressed: () => setState(() => _isEditing = false),
              child: const Text('إلغاء'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'اسم الزبون *',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'الهاتف',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _modelCtrl,
          decoration: InputDecoration(
            labelText: 'الجهاز والموديل *',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _conditionCtrl,
                decoration: InputDecoration(
                  labelText: 'حالة الاستلام',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue:
                    _statuses.contains(_status) ? _status : _statuses.first,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'الحالة',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                items: _statuses
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _status = v);
                },
              ),
            ),
          ],
        ),
        if (_status == 'مرفوض') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _rejectionReasonCtrl,
            decoration: InputDecoration(
              labelText: 'سبب الرفض أو تعذّر الإصلاح',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
        const SizedBox(height: 10),
        TextField(
          controller: _accessoriesCtrl,
          decoration: InputDecoration(
            labelText: 'الملحقات',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _issueCtrl,
          decoration: InputDecoration(
            labelText: 'العطل',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _costCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'التكلفة \$',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _priceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'السعر \$',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _paidCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'المدفوع \$',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saveEdits,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF0F766E),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.save_outlined),
          label: const Text('حفظ التعديلات', style: TextStyle(fontSize: 16)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 18,
        top: 14,
        left: 16,
        right: 16,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              _isEditing ? _buildEditMode() : _buildViewMode(),
            ],
          ),
        ),
      ),
    );
  }
}