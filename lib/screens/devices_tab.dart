import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../database_helper.dart';
import '../utils/pdf_helper.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/repair_details_sheet.dart';

class DevicesTab extends StatefulWidget {
  final List<dynamic> repairs;
  final VoidCallback onRefresh;
  final String initialFilter;

  const DevicesTab({
    super.key,
    required this.repairs,
    required this.onRefresh,
    this.initialFilter = 'الكل',
  });

  @override
  State<DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends State<DevicesTab> {
  String _searchQuery = '';
  late String _selectedStatus;
  final TextEditingController _searchCtrl = TextEditingController();

  static const Color _emeraldDark = Color(0xFF0A2E27);
  static const Color _emeraldMid = Color(0xFF13453B);
  static const Color _goldAccent = Color(0xFFC5A467);
  static const Color _goldSoft = Color(0xFFE7D3A3);
  static const Color _surfaceBg = Color(0xFFF6F8F7);
  static const Color _cardBorder = Color(0xFFE4EAE7);
  static const Color _textPrimary = Color(0xFF132A24);
  static const Color _textSecondary = Color(0xFF5F726C);

  final List<String> _statuses = [
    'قيد الصيانة',
    'جاهز للتسليم',
    'تم التسليم',
    'مرفوض',
  ];

  final List<String> _filterOptions = [
    'الكل',
    'قيد الصيانة',
    'جاهز للتسليم',
    'تم التسليم',
    'مرفوض',
  ];

  String _normalizeStatus(dynamic rawStatus) {
    final st = (rawStatus ?? '').toString().trim();
    if (st.isEmpty || st == 'قيد الفحص') return 'قيد الصيانة';
    return st;
  }

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.initialFilter == 'قيد الفحص'
        ? 'قيد الصيانة'
        : widget.initialFilter;
  }

  @override
  void didUpdateWidget(covariant DevicesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      _selectedStatus = widget.initialFilter == 'قيد الفحص'
          ? 'قيد الصيانة'
          : widget.initialFilter;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  double _toDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '0') ?? 0.0;
  }

  int _countByStatus(String status) {
    if (status == 'الكل') return widget.repairs.length;
    return widget.repairs
        .where((item) => _normalizeStatus(item['status']) == status)
        .length;
  }

  List<dynamic> get _filteredRepairs {
    return widget.repairs.where((item) {
      final status = _normalizeStatus(item['status']);
      final matchesStatus =
          _selectedStatus == 'الكل' || status == _selectedStatus;

      if (_searchQuery.trim().isEmpty) return matchesStatus;

      final q = _searchQuery.trim().toLowerCase();
      final name = (item['customer_name'] ?? '').toString().toLowerCase();
      final phone = (item['phone'] ?? '').toString().toLowerCase();
      final device = (item['device_model'] ?? '').toString().toLowerCase();
      final issue = (item['issue'] ?? '').toString().toLowerCase();
      final reason = (item['rejection_reason'] ?? '').toString().toLowerCase();
      final idStr = (item['id'] ?? '').toString();

      return matchesStatus &&
          (name.contains(q) ||
              phone.contains(q) ||
              device.contains(q) ||
              issue.contains(q) ||
              reason.contains(q) ||
              idStr == q);
    }).toList();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'قيد الصيانة':
        return const Color(0xFF0284C7);
      case 'جاهز للتسليم':
        return const Color(0xFF059669);
      case 'تم التسليم':
        return const Color(0xFF475569);
      case 'مرفوض':
        return const Color(0xFFDC2626);
      default:
        return _emeraldMid;
    }
  }

  Color _paymentStatusColor(String paymentStatus) {
    switch (paymentStatus) {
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

  IconData _statusIcon(String status) {
    switch (status) {
      case 'الكل':
        return Icons.apps_rounded;
      case 'قيد الصيانة':
        return Icons.handyman_outlined;
      case 'جاهز للتسليم':
        return Icons.check_circle_outline_rounded;
      case 'تم التسليم':
        return Icons.verified_outlined;
      case 'مرفوض':
        return Icons.block_rounded;
      default:
        return Icons.smartphone_rounded;
    }
  }

  Future<void> _sendReadyWhatsApp(
    dynamic item, {
    required double finalPrice,
    String noteText = '',
  }) async {
    final phone = (item['phone'] ?? '').toString().trim();
    if (phone.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا يوجد رقم هاتف مسجل لهذا الزبون.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    final settings = await DatabaseHelper.instance.getSettings();
    final shopName = (settings['shop_name'] ?? 'عالم الصيانة').trim();

    final opened = await WhatsAppHelper.sendReadyNotification(
      phone: phone,
      customerName: (item['customer_name'] ?? '').toString(),
      deviceModel: (item['device_model'] ?? '').toString(),
      finalPrice: finalPrice,
      issue: (item['issue'] ?? '').toString(),
      shopName: shopName,
      note: noteText,
    );

    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر فتح واتساب على هذا الجهاز.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _copyQuickWhatsApp(dynamic item) async {
    final settings = await DatabaseHelper.instance.getSettings();
    final shopName = (settings['shop_name'] ?? 'عالم الصيانة').trim();
    final id = item['id'];
    final status = _normalizeStatus(item['status']);
    final price = _toDouble(item['price']);
    final paid = _toDouble(item['paid_amount']);
    final remaining = (price - paid) > 0 ? (price - paid) : 0.0;
    final rejectionReason =
        (item['rejection_reason'] ?? '').toString().trim();

    final buffer = StringBuffer();
    buffer.writeln('مرحباً أستاذ *${item['customer_name']}* 🌹');
    buffer.writeln('من *$shopName* (سند #$id):');
    buffer.writeln('📱 *الجهاز:* ${item['device_model']}');
    if (status == 'جاهز للتسليم') {
      buffer.writeln('✅ *الحالة:* جهازك جاهز للتسليم الآن!');
    } else if (status == 'مرفوض') {
      buffer.writeln('❌ *الحالة:* مرفوض / تعذّر الإصلاح');
      if (rejectionReason.isNotEmpty) {
        buffer.writeln('📝 *السبب:* $rejectionReason');
      }
    } else {
      buffer.writeln('📌 *الحالة:* $status');
    }
    if (price > 0) {
      buffer.writeln('💰 *التكلفة:* \$${price.toStringAsFixed(2)}');
      if (remaining > 0) {
        buffer.writeln('🔴 *المتبقي:* \$${remaining.toStringAsFixed(2)}');
      }
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    HapticFeedback.mediumImpact();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ رسالة الواتساب للزبون بنجاح'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _emeraldMid,
      ),
    );
  }

  void _changeStatus(dynamic item) {
    final int id = item['id'] as int;
    final String currentStatus = _normalizeStatus(item['status']);

    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'تحديث حالة الجهاز',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        children: _statuses.map((status) {
          final isCurrent = status == currentStatus;
          final color = _statusColor(status);
          return SimpleDialogOption(
            onPressed: () async {
              Navigator.pop(ctx);
              await _handleStatusTransition(item, id, status);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isCurrent
                    ? color.withValues(alpha: 0.12)
                    : _surfaceBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isCurrent
                      ? color.withValues(alpha: 0.4)
                      : _cardBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(_statusIcon(status), size: 18, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      status,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight:
                            isCurrent ? FontWeight.bold : FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                  ),
                  if (isCurrent)
                    Icon(Icons.check_circle_rounded, size: 18, color: color),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _handleStatusTransition(
    dynamic item,
    int id,
    String newStatus,
  ) async {
    if (newStatus == 'جاهز للتسليم') {
      await _showReadyPricingDialog(item, id);
      return;
    }
    if (newStatus == 'تم التسليم') {
      await _showDeliveryPaymentDialog(item, id);
      return;
    }
    if (newStatus == 'مرفوض') {
      await _showRejectionDialog(item, id);
      return;
    }

    await DatabaseHelper.instance.updateRepairWorkflow(
      repairId: id,
      newStatus: newStatus,
      logAction: 'تغيير الحالة إلى $newStatus',
      logNote: 'تم تحديث حالة الجهاز',
    );
    widget.onRefresh();
  }

  Future<void> _showReadyPricingDialog(dynamic item, int id) async {
    final currentPrice = _toDouble(item['price']);
    final currentCost = _toDouble(item['cost']);

    final priceCtrl = TextEditingController(
      text: currentPrice > 0 ? currentPrice.toStringAsFixed(2) : '',
    );
    final costCtrl = TextEditingController(
      text: currentCost > 0 ? currentCost.toStringAsFixed(2) : '',
    );
    final noteCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF059669)),
            SizedBox(width: 8),
            Text('تسعير الجهاز (جاهز للتسليم)', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: priceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'السعر النهائي للزبون (\$)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.attach_money_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: costCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'تكلفة القطع (اختياري \$)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.memory_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة الإصلاح (اختياري)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.note_alt_outlined),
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
              backgroundColor: const Color(0xFF059669),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الجاهزية'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final finalPrice = double.tryParse(priceCtrl.text.trim()) ?? currentPrice;
      final finalCost = double.tryParse(costCtrl.text.trim()) ?? currentCost;
      final noteText = noteCtrl.text.trim();

      await DatabaseHelper.instance.updateRepairWorkflow(
        repairId: id,
        newStatus: 'جاهز للتسليم',
        price: finalPrice,
        cost: finalCost,
        logAction: 'جاهز للتسليم',
        logNote: noteText.isEmpty
            ? 'السعر النهائي: \$${finalPrice.toStringAsFixed(2)}'
            : '$noteText | السعر: \$${finalPrice.toStringAsFixed(2)}',
        logAmount: finalPrice,
      );
      widget.onRefresh();

      if (!mounted) return;

      final phone = (item['phone'] ?? '').toString().trim();
      if (phone.isNotEmpty) {
        final sendNow = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Row(
              children: [
                Icon(Icons.chat_rounded, color: Color(0xFF059669)),
                SizedBox(width: 8),
                Text('إشعار الزبون عبر واتساب', style: TextStyle(fontSize: 16)),
              ],
            ),
            content: Text(
              'تم تحويل الجهاز إلى «جاهز للتسليم».\nهل تريد إرسال رسالة واتساب إلى ${item['customer_name']} الآن؟',
              style: const TextStyle(fontSize: 14, height: 1.45),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('لاحقاً'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.send_rounded, size: 17),
                label: const Text('إرسال واتساب'),
              ),
            ],
          ),
        );

        if (sendNow == true) {
          await _sendReadyWhatsApp(
            item,
            finalPrice: finalPrice,
            noteText: noteText,
          );
        }
      }
    }

    priceCtrl.dispose();
    costCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showDeliveryPaymentDialog(dynamic item, int id) async {
    final settings = await DatabaseHelper.instance.getSettings();
    final double tryRate = double.tryParse(settings['try_rate'] ?? '52') ?? 52;
    final double sypRate =
        double.tryParse(settings['syp_rate'] ?? '150') ?? 150;

    final double currentPrice = _toDouble(item['price']);
    final double alreadyPaid = _toDouble(item['paid_amount']);

    final priceCtrl = TextEditingController(
      text: currentPrice > 0 ? currentPrice.toStringAsFixed(2) : '0',
    );
    final partialCtrl = TextEditingController(
      text: alreadyPaid > 0 ? alreadyPaid.toStringAsFixed(2) : '',
    );

    int paymentMode = 0;
    String selectedCurrency = 'USD';
    int warrantyDays = 0;

    if (!mounted) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) {
          final double totalPrice =
              double.tryParse(priceCtrl.text.trim()) ?? 0.0;
          double paidUsd = totalPrice;
          if (paymentMode == 1) {
            paidUsd = double.tryParse(partialCtrl.text.trim()) ?? 0.0;
          } else if (paymentMode == 2) {
            paidUsd = alreadyPaid;
          }
          final double remainingUsd =
              (totalPrice - paidUsd).clamp(0.0, double.infinity);

          String convertedText(double usd) {
            if (selectedCurrency == 'TRY') {
              return '${(usd * tryRate).toStringAsFixed(0)} ل.ت';
            }
            if (selectedCurrency == 'SYP') {
              return '${(usd * sypRate).toStringAsFixed(0)} ل.س';
            }
            return '\$${usd.toStringAsFixed(2)}';
          }

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Row(
              children: [
                Icon(Icons.payments_rounded, color: _emeraldMid),
                SizedBox(width: 8),
                Text('تسليم الجهاز والتحصيل', style: TextStyle(fontSize: 16)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: priceCtrl,
                    onChanged: (_) => setLocalState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'المبلغ الإجمالي (\$)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (alreadyPaid > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'مدفوع مسبقاً كعربون: \$${alreadyPaid.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: _emeraldMid,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'طريقة الدفع:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('دفع كامل'),
                        selected: paymentMode == 0,
                        onSelected: (_) => setLocalState(() => paymentMode = 0),
                      ),
                      ChoiceChip(
                        label: const Text('دفعة على الحساب'),
                        selected: paymentMode == 1,
                        onSelected: (_) => setLocalState(() => paymentMode = 1),
                      ),
                      ChoiceChip(
                        label: const Text('آجل / دين'),
                        selected: paymentMode == 2,
                        onSelected: (_) => setLocalState(() => paymentMode = 2),
                      ),
                    ],
                  ),
                  if (paymentMode == 1) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: partialCtrl,
                      onChanged: (_) => setLocalState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'إجمالي المبلغ المدفوع (\$)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'عملة الدفع:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: ['USD', 'TRY', 'SYP'].map((cur) {
                      return ChoiceChip(
                        label: Text(cur),
                        selected: selectedCurrency == cur,
                        onSelected: (_) =>
                            setLocalState(() => selectedCurrency = cur),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _surfaceBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'المطلوب تحصيله الآن: ${convertedText(paidUsd)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _emeraldMid,
                          ),
                        ),
                        if (remainingUsd > 0)
                          Text(
                            'المتبقي كدين: \$${remainingUsd.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFDC2626),
                              fontSize: 12.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'مدة الضمان (اختياري):',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      const MapEntry(0, 'بدون'),
                      const MapEntry(3, '3 أيام'),
                      const MapEntry(7, 'أسبوع'),
                      const MapEntry(30, 'شهر'),
                    ].map((entry) {
                      return ChoiceChip(
                        label: Text(entry.value),
                        selected: warrantyDays == entry.key,
                        onSelected: (_) =>
                            setLocalState(() => warrantyDays = entry.key),
                      );
                    }).toList(),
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
                  backgroundColor: _emeraldDark,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('تأكيد التسليم'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) {
      final totalPrice = double.tryParse(priceCtrl.text.trim()) ?? currentPrice;
      double finalPaid = totalPrice;
      String modeLabel = 'دفع كامل';
      if (paymentMode == 1) {
        finalPaid = double.tryParse(partialCtrl.text.trim()) ?? alreadyPaid;
        modeLabel = 'دفعة على الحساب';
      } else if (paymentMode == 2) {
        finalPaid = alreadyPaid;
        modeLabel = 'آجل / دين';
      }

      if (finalPaid > totalPrice && totalPrice > 0) {
        finalPaid = totalPrice;
      }
      final remaining = (totalPrice - finalPaid).clamp(0.0, double.infinity);

      await DatabaseHelper.instance.updateRepairWorkflow(
        repairId: id,
        newStatus: 'تم التسليم',
        price: totalPrice,
        paidAmount: finalPaid,
        warrantyDays: warrantyDays,
        paymentCurrency: selectedCurrency,
        isReturnedToCustomer: true,
        logAction: 'تم التسليم ($modeLabel)',
        logNote:
            'المدفوع: \$${finalPaid.toStringAsFixed(2)} ($selectedCurrency) | المتبقي: \$${remaining.toStringAsFixed(2)}',
        logAmount: finalPaid,
      );
      widget.onRefresh();
    }

    priceCtrl.dispose();
    partialCtrl.dispose();
  }

  Future<void> _showRejectionDialog(dynamic item, int id) async {
    final double alreadyPaid = _toDouble(item['paid_amount']);
    final reasonCtrl = TextEditingController(
      text: (item['rejection_reason'] ?? '').toString(),
    );
    final feeCtrl = TextEditingController(text: '0');

    bool refundPaidAmount = alreadyPaid > 0;
    bool returnedToCustomer = (item['is_returned_to_customer'] ?? 0) == 1;

    final List<String> quickReasons = [
      'رفض الزبون السعر',
      'القطعة غير متوفرة',
      'عطل بورد غير قابل للإصلاح',
      'الزبون ألغى الصيانة',
    ];

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Row(
              children: [
                Icon(Icons.cancel_rounded, color: Color(0xFFDC2626)),
                SizedBox(width: 8),
                Text('رفض / تعذّر الإصلاح', style: TextStyle(fontSize: 16)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: quickReasons.map((r) {
                      return ActionChip(
                        label: Text(r, style: const TextStyle(fontSize: 12)),
                        onPressed: () {
                          reasonCtrl.text = r;
                          setLocalState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'سبب الرفض أو تعذّر الإصلاح',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'تم تسليم الجهاز للزبون',
                      style: TextStyle(fontSize: 13.5),
                    ),
                    subtitle: Text(
                      returnedToCustomer
                          ? 'الجهاز بحوزة الزبون'
                          : 'الجهاز ما زال في الورشة بانتظار الاستلام',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    value: returnedToCustomer,
                    onChanged: (v) =>
                        setLocalState(() => returnedToCustomer = v),
                  ),
                  if (alreadyPaid > 0) ...[
                    const Divider(),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFDC2626).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تنبيه مالي: الزبون دفع مسبقاً \$${alreadyPaid.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Color(0xFFDC2626),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: refundPaidAmount,
                            onChanged: (v) => setLocalState(
                              () => refundPaidAmount = v ?? true,
                            ),
                            title: const Text(
                              'إرجاع المبلغ للزبون وسحبه من الصندوق',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: feeCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'أجور فحص (0 إذا بدون أجور \$)',
                      border: OutlineInputBorder(),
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
                  backgroundColor: const Color(0xFFDC2626),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('تأكيد الرفض'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) {
      final reason = reasonCtrl.text.trim().isEmpty
          ? 'تعذّر الإصلاح'
          : reasonCtrl.text.trim();
      final inspectionFee = double.tryParse(feeCtrl.text.trim()) ?? 0.0;

      final double newPrice = inspectionFee;
      final double newPaid = refundPaidAmount ? inspectionFee : alreadyPaid;

      final String refundNote = alreadyPaid > 0 && refundPaidAmount
          ? ' | تم إرجاع \$${(alreadyPaid - inspectionFee).clamp(0.0, alreadyPaid).toStringAsFixed(2)} للزبون'
          : '';

      await DatabaseHelper.instance.updateRepairWorkflow(
        repairId: id,
        newStatus: 'مرفوض',
        price: newPrice,
        cost: 0,
        paidAmount: newPaid,
        rejectionReason: reason,
        isReturnedToCustomer: returnedToCustomer,
        logAction: 'مرفوض / تعذّر الإصلاح',
        logNote: 'السبب: $reason$refundNote',
        logAmount: newPaid,
      );
      widget.onRefresh();
    }

    reasonCtrl.dispose();
    feeCtrl.dispose();
  }

  Widget _buildFilterStrip() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _filterOptions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final option = _filterOptions[index];
          final isSelected = _selectedStatus == option;
          final color = _statusColor(option);
          final count = _countByStatus(option);

          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedStatus = option);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: isSelected ? _emeraldDark : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isSelected ? _goldAccent : _cardBorder,
                  width: isSelected ? 1.3 : 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _statusIcon(option),
                    size: 15,
                    color: isSelected ? _goldSoft : color,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    option,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? Colors.white : _textPrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? _goldAccent.withValues(alpha: 0.25)
                          : _surfaceBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? _goldSoft : _textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// بطاقة الجهاز النظيفة المستوحاة من تصميم الخدمات الفخم
  Widget _buildDeviceCard(dynamic item) {
    final status = _normalizeStatus(item['status']);
    final color = _statusColor(status);
    final price = _toDouble(item['price']);
    final paid = _toDouble(item['paid_amount']);
    final remaining = (price - paid).clamp(0.0, double.infinity);
    final payStatus = DatabaseHelper.getPaymentStatus(price, paid);
    final payColor = _paymentStatusColor(payStatus);
    final rejectionReason =
        (item['rejection_reason'] ?? '').toString().trim();
    final isReturned = (item['is_returned_to_customer'] ?? 0) == 1;
    final phone = (item['phone'] ?? '').toString().trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: _emeraldDark.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => showRepairDetailsSheet(
              context,
              item,
              widget.onRefresh,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // الجزء العلوي من البطاقة (الأيقونة الدائرية + العنوان + الحالة + السعر)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // الأيقونة الدائرية الناعمة
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.withValues(alpha: 0.10),
                          border: Border.all(
                            color: color.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Icon(
                          _statusIcon(status),
                          color: color,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 12),

                      // تفاصيل الجهاز والزبون
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '${item['device_model']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: _textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '#${item['id']}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: _goldAccent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              phone.isEmpty
                                  ? '${item['customer_name']} • ${item['issue']}'
                                  : '${item['customer_name']} • $phone',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: _textSecondary,
                              ),
                            ),
                            if (phone.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${item['issue']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                            if (status == 'مرفوض') ...[
                              const SizedBox(height: 3),
                              Text(
                                '${rejectionReason.isEmpty ? 'تعذّر الإصلاح' : rejectionReason} • ${isReturned ? 'مسلّم' : 'في الورشة'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFDC2626),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // السعر والسهم الأنيق على اليسار
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          GestureDetector(
                            onTap: () => _changeStatus(item),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '\$${price.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: _textPrimary,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.chevron_left_rounded,
                                color: _textSecondary,
                                size: 20,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // الشريط السفلي المصغّر للإجراءات السريعة وحالة الدفع
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFAFCFB),
                    border: Border(
                      top: BorderSide(color: _cardBorder, width: 0.8),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (price > 0 && status != 'مرفوض') ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: payColor.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            remaining > 0.009
                                ? '$payStatus • متبقي \$${remaining.toStringAsFixed(2)}'
                                : payStatus,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: payColor,
                            ),
                          ),
                        ),
                      ] else
                        Text(
                          'اضغط لعرض التفاصيل',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      const Spacer(),
                      _quickActionIcon(
                        icon: Icons.sync_alt_rounded,
                        tooltip: 'تحديث الحالة',
                        color: color,
                        onTap: () => _changeStatus(item),
                      ),
                      if (status == 'جاهز للتسليم' && phone.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        _quickActionIcon(
                          icon: Icons.send_rounded,
                          tooltip: 'إرسال إشعار جاهز للتسليم (واتساب)',
                          color: const Color(0xFF16A34A),
                          onTap: () => _sendReadyWhatsApp(
                            item,
                            finalPrice: price,
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      _quickActionIcon(
                        icon: Icons.chat_bubble_outline_rounded,
                        tooltip: 'نسخ رسالة واتساب',
                        color: const Color(0xFF059669),
                        onTap: () => _copyQuickWhatsApp(item),
                      ),
                      const SizedBox(width: 6),
                      _quickActionIcon(
                        icon: Icons.print_outlined,
                        tooltip: 'طباعة السند',
                        color: _emeraldDark,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          PdfHelper.generateRepairReceipt(
                            item,
                            shareOnly: false,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _quickActionIcon({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(6.5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16.5, color: color),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _filteredRepairs;

    return Container(
      color: _surfaceBg,
      child: Column(
        children: [
          // 1. الهيدر العلوي الزمردي الموحّد مع شريط البحث المدمج
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_emeraldDark, _emeraldMid],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x220A2E27),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'الأجهزة والصيانة',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'إجمالي السندات: ${widget.repairs.length}  •  المعروض: ${filteredList.length}',
                              style: const TextStyle(
                                color: _goldSoft,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                            border: Border.all(
                              color: _goldAccent.withValues(alpha: 0.8),
                              width: 1.4,
                            ),
                          ),
                          child: const Icon(
                            Icons.smartphone_rounded,
                            color: _goldSoft,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 13.5,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        hintText:
                            'ابحث برقم السند، الزبون، الهاتف، الموديل، أو العطل...',
                        hintStyle: const TextStyle(
                          fontSize: 12.5,
                          color: _textSecondary,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: _emeraldMid,
                          size: 20,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: _textSecondary,
                                ),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // 2. شريط التصفية السريعة
          _buildFilterStrip(),
          const SizedBox(height: 10),

          // 3. قائمة الأجهزة
          Expanded(
            child: filteredList.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _emeraldDark.withValues(alpha: 0.06),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.devices_other_rounded,
                              size: 40,
                              color: _emeraldMid,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.repairs.isEmpty
                                ? 'لا توجد أجهزة مسجلة بعد.\nاضغط على الزر الدائري (+) بالأسفل لاستلام جهاز جديد.'
                                : 'لا توجد أجهزة مطابقة للبحث أو التصفية الحالية.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: _textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 110),
                    itemCount: filteredList.length,
                    itemBuilder: (_, index) =>
                        _buildDeviceCard(filteredList[index]),
                  ),
          ),
        ],
      ),
    );
  }
}