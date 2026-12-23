import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../database_helper.dart';
import '../widgets/biometric_lock_wrapper.dart';
import '../widgets/repair_details_sheet.dart';
import 'daily_summary_screen.dart';

class DashboardTab extends StatefulWidget {
  final List<dynamic> repairs;
  final VoidCallback onRefresh;
  final Function(String filter) onFilterSelected;
  final Function(String action) onQuickAction;

  const DashboardTab({
    super.key,
    required this.repairs,
    required this.onRefresh,
    required this.onFilterSelected,
    required this.onQuickAction,
  });

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  bool _hideBalance = false;
  Map<String, String> _config = Map<String, String>.from(
    DatabaseHelper.defaultSettings,
  );

  double _totalCash = 0.0;
  double _netProfit = 0.0;
  double _todayCashIn = 0.0;
  double _totalDebts = 0.0;
  double _supplierDebts = 0.0;

  static const Color _emeraldDark = Color(0xFF0A2E27);
  static const Color _emeraldMid = Color(0xFF114238);
  static const Color _goldAccent = Color(0xFFC5A467);
  static const Color _goldSoft = Color(0xFFE7D3A3);
  static const Color _surfaceBg = Color(0xFFF6F8F7);
  static const Color _cardBorder = Color(0xFFE4EAE7);
  static const Color _textPrimary = Color(0xFF132A24);
  static const Color _textSecondary = Color(0xFF5F726C);

  final List<String> _statuses = const [
    'قيد الصيانة',
    'جاهز للتسليم',
    'تم التسليم',
    'مرفوض',
  ];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  @override
  void didUpdateWidget(covariant DashboardTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    try {
      final s = await DatabaseHelper.instance.getSettings();
      final allSummary =
          await DatabaseHelper.instance.getAccountingSummary(periodMode: 0);
      final todaySummary =
          await DatabaseHelper.instance.getAccountingSummary(periodMode: 1);

      if (!mounted) return;
      setState(() {
        _config = s;
        _totalCash = allSummary['total_cash'] ?? 0.0;
        _netProfit = allSummary['net_profit'] ?? 0.0;
        _totalDebts = allSummary['total_debts'] ?? 0.0;
        _supplierDebts = allSummary['supplier_debts'] ?? 0.0;
        _todayCashIn = todaySummary['cash_in'] ?? 0.0;
      });
    } catch (_) {
      final s = await DatabaseHelper.instance.getSettings();
      if (!mounted) return;
      setState(() => _config = s);
    }
  }

  Future<void> _openDailySummary() async {
    HapticFeedback.lightImpact();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DailySummaryScreen()),
    );
    await _loadDashboardData();
    widget.onRefresh();
  }

  void _toggleHideBalance() {
    HapticFeedback.selectionClick();
    setState(() => _hideBalance = !_hideBalance);
  }

  String get _todayDate {
    final now = DateTime.now();
    return '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';
  }

  double _toDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '0') ?? 0.0;
  }

  String _normalizeStatus(dynamic rawStatus) {
    final st = (rawStatus ?? '').toString().trim();
    if (st.isEmpty || st == 'قيد الفحص') return 'قيد الصيانة';
    return st;
  }

  // ===================== منطق تنبيهات الأجهزة المتأخرة على الرف =====================

  bool get _shelfAlertsEnabled =>
      (_config['shelf_alerts_enabled'] ?? '1') == '1';

  int get _inProgressAlertDays =>
      (int.tryParse(_config['in_progress_alert_days'] ?? '3') ?? 3)
          .clamp(1, 365);

  int get _readyAlertDays =>
      (int.tryParse(_config['ready_alert_days'] ?? '15') ?? 15).clamp(1, 365);

  DateTime? _parseDate(dynamic raw) {
    final str = (raw ?? '').toString().trim();
    if (str.isEmpty) return null;
    final normalized = str.replaceAll('/', '-');
    return DateTime.tryParse(normalized) ??
        (normalized.length >= 10
            ? DateTime.tryParse(normalized.substring(0, 10))
            : null);
  }

  int _daysElapsed(dynamic item) {
    final dt = _parseDate(item['created_at']);
    if (dt == null) return 0;
    final diff = DateTime.now().difference(dt).inDays;
    return diff < 0 ? 0 : diff;
  }

  bool _isInProgressDelayed(dynamic item) {
    if (!_shelfAlertsEnabled) return false;
    final st = _normalizeStatus(item['status']);
    if (st != 'قيد الصيانة') return false;
    return _daysElapsed(item) >= _inProgressAlertDays;
  }

  bool _isReadyDelayed(dynamic item) {
    if (!_shelfAlertsEnabled) return false;
    final st = _normalizeStatus(item['status']);
    if (st != 'جاهز للتسليم') return false;
    return _daysElapsed(item) >= _readyAlertDays;
  }

  List<dynamic> get _delayedDevices {
    if (!_shelfAlertsEnabled) return const [];
    return widget.repairs
        .where((e) => _isInProgressDelayed(e) || _isReadyDelayed(e))
        .toList();
  }

  void _showDelayedDevicesSheet(List<dynamic> delayed) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        maxChildSize: 0.85,
        minChildSize: 0.35,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'الأجهزة المتأخرة على الرف (${delayed.length})',
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(14),
                itemCount: delayed.length,
                itemBuilder: (_, idx) {
                  final item = delayed[idx];
                  final isReady = _isReadyDelayed(item);
                  final days = _daysElapsed(item);
                  final badgeColor = isReady
                      ? const Color(0xFFDC2626)
                      : const Color(0xFFD97706);
                  final model =
                      _capitalize((item['device_model'] ?? '').toString());
                  final customer = (item['customer_name'] ?? '').toString();

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: _surfaceBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: badgeColor.withValues(alpha: 0.30),
                      ),
                    ),
                    child: ListTile(
                      onTap: () {
                        Navigator.pop(ctx);
                        showRepairDetailsSheet(context, item, () {
                          _loadDashboardData();
                          widget.onRefresh();
                        });
                      },
                      leading: CircleAvatar(
                        backgroundColor: badgeColor.withValues(alpha: 0.14),
                        child: Icon(
                          isReady
                              ? Icons.inventory_2_outlined
                              : Icons.hourglass_bottom_rounded,
                          color: badgeColor,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        model,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: _textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        '$customer • ${_normalizeStatus(item['status'])}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: _textSecondary,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'منذ $days يوم',
                          style: TextStyle(
                            color: badgeColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  int get _inProgressCount => widget.repairs
      .where((e) => e['status'] == 'قيد الفحص' || e['status'] == 'قيد الصيانة')
      .length;

  int get _readyCount =>
      widget.repairs.where((e) => e['status'] == 'جاهز للتسليم').length;

  int get _doneCount =>
      widget.repairs.where((e) => e['status'] == 'تم التسليم').length;

  double get _completionRate {
    if (widget.repairs.isEmpty) return 0;
    return (_readyCount + _doneCount) / widget.repairs.length;
  }

  String _capitalize(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'قيد الفحص':
        return const Color(0xFFD97706);
      case 'قيد الصيانة':
        return const Color(0xFF0284C7);
      case 'جاهز للتسليم':
        return const Color(0xFF059669);
      case 'تم التسليم':
        return const Color(0xFF64748B);
      case 'مرفوض':
        return const Color(0xFFDC2626);
      default:
        return Colors.black54;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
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

  // ===================== دورة تحديث الحالة الموحّدة مع صفحة الأجهزة =====================

  void _changeStatus(dynamic item) {
    final int id = item['id'] as int;
    final String currentStatus = _normalizeStatus(item['status']);
    HapticFeedback.lightImpact();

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
                color: isCurrent ? color.withValues(alpha: 0.12) : _surfaceBg,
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
    await _loadDashboardData();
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
      await _loadDashboardData();
      widget.onRefresh();
    }

    priceCtrl.dispose();
    costCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showDeliveryPaymentDialog(dynamic item, int id) async {
    final settings = await DatabaseHelper.instance.getSettings();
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
                    children: ['USD', 'SYP'].map((cur) {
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
      await _loadDashboardData();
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
      await _loadDashboardData();
      widget.onRefresh();
    }

    reasonCtrl.dispose();
    feeCtrl.dispose();
  }

  void _showExchangeRatesSheet() {
    HapticFeedback.lightImpact();
    final usd = _config['usd_rate'] ?? '1.00';
    final syp = _config['syp_rate'] ?? '150';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const Text(
              'أسعار الصرف السريعة',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _rateRow('الدولار الأمريكي (\$)', '$usd \$', _emeraldMid),
            _rateRow('الليرة السورية (ل.س)', '$syp ل.س', const Color(0xFF059669)),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _rateRow(String name, String value, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _surfaceBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            name,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recent = widget.repairs.take(5).toList();
    final delayedList = _delayedDevices;
    final delayedReadyCount =
        delayedList.where((e) => _isReadyDelayed(e)).length;
    final delayedInProgCount = delayedList.length - delayedReadyCount;

    final shopName = (_config['shop_name'] ?? 'عالم الصيانة').trim().isEmpty
        ? 'عالم الصيانة'
        : _config['shop_name']!.trim();
    final tagline = (_config['shop_tagline'] ?? '').trim();

    return Container(
      color: _surfaceBg,
      child: Column(
        children: [
          // 1. الهيدر العلوي الفخم باللون الأخضر الزمردي والذهبي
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.07),
                              border: Border.all(
                                color: _goldAccent.withValues(alpha: 0.85),
                                width: 1.6,
                              ),
                            ),
                            child: const Icon(
                              Icons.phonelink_setup_rounded,
                              color: _goldSoft,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  shopName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tagline.isEmpty
                                      ? _todayDate
                                      : '$tagline • $_todayDate',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _goldSoft.withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        _headerCircleBtn(
                          icon: Icons.search_rounded,
                          tooltip: 'بحث في الأجهزة',
                          onTap: () => widget.onFilterSelected('الكل'),
                        ),
                        const SizedBox(width: 8),
                        _headerCircleBtn(
                          icon: Icons.lock_outline_rounded,
                          tooltip: 'قفل التطبيق بالبصمة',
                          onTap: () => BiometricLockWrapper.lockNow(context),
                        ),
                        const SizedBox(width: 8),
                        _headerCircleBtn(
                          icon: Icons.power_settings_new_rounded,
                          tooltip: 'خروج آمن',
                          iconColor: const Color(0xFFDC2626),
                          onTap: () => widget.onQuickAction('exit'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2. محتوى الصفحة الرئيسية القابل للتمرير
          Expanded(
            child: RefreshIndicator(
              color: _emeraldDark,
              onRefresh: () async {
                await _loadDashboardData();
                widget.onRefresh();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                children: [
                  // بطاقة صندوق الورشة والملخص المالي (الهيرو)
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF0A2E27),
                          Color(0xFF12453B),
                          Color(0xFF18564A),
                        ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: _goldAccent.withValues(alpha: 0.40),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _emeraldDark.withValues(alpha: 0.22),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: -30,
                          left: -20,
                          child: Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _goldAccent.withValues(alpha: 0.08),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: -40,
                          right: -15,
                          child: Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.04),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'صندوق الورشة',
                                        style: TextStyle(
                                          color: _goldSoft,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      InkWell(
                                        onTap: _toggleHideBalance,
                                        borderRadius: BorderRadius.circular(20),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.10),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: _goldAccent
                                                  .withValues(alpha: 0.35),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                _hideBalance
                                                    ? Icons
                                                        .visibility_off_rounded
                                                    : Icons.visibility_rounded,
                                                color: _goldSoft,
                                                size: 14,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                _hideBalance
                                                    ? 'إظهار'
                                                    : 'إخفاء',
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          _goldAccent.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color:
                                            _goldAccent.withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.circle,
                                            size: 6, color: _goldSoft),
                                        SizedBox(width: 5),
                                        Text(
                                          'نشط الآن',
                                          style: TextStyle(
                                            color: _goldSoft,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                child: Text(
                                  _hideBalance
                                      ? '••••••'
                                      : '\$${_totalCash.toStringAsFixed(2)}',
                                  key: ValueKey(_hideBalance),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              // الصف الأول: وارد اليوم + صافي الربح
                              Row(
                                children: [
                                  _miniFinancePill(
                                    label: 'وارد اليوم',
                                    value: _hideBalance
                                        ? '••••'
                                        : '\$${_todayCashIn.toStringAsFixed(2)}',
                                    accent: const Color(0xFF6EE7B7),
                                    icon: Icons.trending_up_rounded,
                                    onTap: _openDailySummary,
                                  ),
                                  const SizedBox(width: 10),
                                  _miniFinancePill(
                                    label: 'صافي الربح',
                                    value: _hideBalance
                                        ? '••••'
                                        : '\$${_netProfit.toStringAsFixed(2)}',
                                    accent: _netProfit >= 0
                                        ? const Color(0xFF34D399)
                                        : const Color(0xFFFCA5A5),
                                    icon: Icons.account_balance_wallet_outlined,
                                    onTap: null,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // الصف الثاني: ديون لنا (الزبائن) + ديون علينا (الموردين)
                              Row(
                                children: [
                                  _miniFinancePill(
                                    label: 'ديون لنا',
                                    value: _hideBalance
                                        ? '••••'
                                        : '\$${_totalDebts.toStringAsFixed(2)}',
                                    accent: _goldSoft,
                                    icon: Icons.call_received_rounded,
                                    onTap: () => widget.onQuickAction('debts'),
                                  ),
                                  const SizedBox(width: 10),
                                  _miniFinancePill(
                                    label: 'ديون علينا',
                                    value: _hideBalance
                                        ? '••••'
                                        : '\$${_supplierDebts.toStringAsFixed(2)}',
                                    accent: const Color(0xFFFCA5A5),
                                    icon: Icons.call_made_rounded,
                                    onTap: null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // شريط تنبيه الأجهزة المتأخرة على الرف (يظهر فقط عند وجود أجهزة متأخرة)
                  if (delayedList.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => _showDelayedDevicesSheet(delayedList),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: delayedReadyCount > 0
                              ? const Color(0xFFFEF2F2)
                              : const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: delayedReadyCount > 0
                                ? const Color(0xFFDC2626).withValues(alpha: 0.35)
                                : const Color(0xFFD97706).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: (delayedReadyCount > 0
                                        ? const Color(0xFFDC2626)
                                        : const Color(0xFFD97706))
                                    .withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.notifications_active_rounded,
                                color: delayedReadyCount > 0
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFFD97706),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'تنبيه الرف: ${delayedList.length} جهاز متأخر',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: delayedReadyCount > 0
                                          ? const Color(0xFFB91C1C)
                                          : const Color(0xFFB45309),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      if (delayedInProgCount > 0)
                                        '$delayedInProgCount قيد الصيانة (+$_inProgressAlertDays أيام)',
                                      if (delayedReadyCount > 0)
                                        '$delayedReadyCount جاهز على الرف (+$_readyAlertDays يوم)',
                                    ].join('  •  '),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: _textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_left_rounded,
                              color: delayedReadyCount > 0
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFFD97706),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),

                  // 3. قسم الوصول السريع
                  const Text(
                    'الوصول السريع',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _quickAccessTile(
                        icon: Icons.summarize_outlined,
                        label: 'ملخص اليوم',
                        onTap: _openDailySummary,
                      ),
                      _quickAccessTile(
                        icon: Icons.payments_outlined,
                        label: 'تسجيل دفعة',
                        onTap: () => widget.onQuickAction('payment'),
                      ),
                      _quickAccessTile(
                        icon: Icons.shopping_bag_outlined,
                        label: 'بيع إكسسوار',
                        onTap: () => widget.onQuickAction('sale'),
                      ),
                      _quickAccessTile(
                        icon: Icons.currency_exchange_rounded,
                        label: 'أسعار الصرف',
                        onTap: _showExchangeRatesSheet,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 4. بطاقة حالة الورشة والإنجاز
                  const Text(
                    'حالة الورشة',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _cardBorder),
                      boxShadow: [
                        BoxShadow(
                          color: _emeraldDark.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _statusMetricItem(
                                label: 'قيد العمل',
                                value: '$_inProgressCount',
                                color: const Color(0xFFD97706),
                                onTap: () =>
                                    widget.onFilterSelected('قيد الفحص'),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 36,
                              color: _cardBorder,
                            ),
                            Expanded(
                              child: _statusMetricItem(
                                label: 'جاهز للتسليم',
                                value: '$_readyCount',
                                color: const Color(0xFF059669),
                                onTap: () =>
                                    widget.onFilterSelected('جاهز للتسليم'),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 36,
                              color: _cardBorder,
                            ),
                            Expanded(
                              child: _statusMetricItem(
                                label: 'الإجمالي',
                                value: '${widget.repairs.length}',
                                color: _emeraldDark,
                                onTap: () => widget.onFilterSelected('الكل'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'نسبة الإنجاز (${_readyCount + _doneCount} من ${widget.repairs.length})',
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              '${(_completionRate * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(
                                color: _emeraldMid,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: _completionRate,
                            minHeight: 7,
                            backgroundColor: const Color(0xFFE9F0ED),
                            valueColor:
                                const AlwaysStoppedAnimation(_emeraldMid),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => widget.onQuickAction('add_device'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _emeraldDark,
                            side: const BorderSide(
                              color: _emeraldMid,
                              width: 1.2,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'استقبال جهاز جديد',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 5. أحدث الأجهزة المستلمة
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'أحدث الأجهزة المستلمة',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: _textPrimary,
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onFilterSelected('الكل'),
                        style: TextButton.styleFrom(
                          foregroundColor: _goldAccent,
                        ),
                        child: const Text(
                          'عرض الكل',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  if (recent.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _cardBorder),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _emeraldDark.withValues(alpha: 0.07),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.phonelink_setup_rounded,
                              size: 30,
                              color: _emeraldMid,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'لا توجد أجهزة مستلمة بعد',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: _textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'اضغط على الزر الدائري (+) بالأسفل لاستقبال أول جهاز.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...recent.map((item) {
                      final status = _normalizeStatus(item['status']);
                      final model =
                          _capitalize((item['device_model'] ?? '').toString());
                      final customer = (item['customer_name'] ?? '').toString();
                      final issue = (item['issue'] ?? '').toString();
                      final created = (item['created_at'] ?? '').toString();
                      final price = _toDouble(item['price']);
                      final paid = _toDouble(item['paid_amount']);
                      final paymentStatus =
                          DatabaseHelper.getPaymentStatus(price, paid);
                      final payColor = _paymentStatusColor(paymentStatus);
                      final color = _statusColor(status);

                      final isReadyDel = _isReadyDelayed(item);
                      final isInProgDel = _isInProgressDelayed(item);
                      final days = _daysElapsed(item);

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => showRepairDetailsSheet(
                            context,
                            item,
                            () {
                              _loadDashboardData();
                              widget.onRefresh();
                            },
                          ),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isReadyDel
                                    ? const Color(0xFFDC2626)
                                        .withValues(alpha: 0.45)
                                    : isInProgDel
                                        ? const Color(0xFFD97706)
                                            .withValues(alpha: 0.45)
                                        : _cardBorder,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _emeraldDark.withValues(alpha: 0.025),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Icon(
                                    _statusIcon(status),
                                    color: color,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              model,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14.5,
                                                color: _textPrimary,
                                              ),
                                            ),
                                          ),
                                          if (price > 0 &&
                                              status != 'مرفوض') ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: payColor.withValues(
                                                    alpha: 0.12),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                paymentStatus,
                                                style: TextStyle(
                                                  color: payColor,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                          if (isReadyDel || isInProgDel) ...[
                                            const SizedBox(width: 5),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: (isReadyDel
                                                        ? const Color(
                                                            0xFFDC2626)
                                                        : const Color(
                                                            0xFFD97706))
                                                    .withValues(alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                isReadyDel
                                                    ? 'على الرف $days ي'
                                                    : 'متأخر $days ي',
                                                style: TextStyle(
                                                  color: isReadyDel
                                                      ? const Color(0xFFDC2626)
                                                      : const Color(0xFFD97706),
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        issue.isEmpty
                                            ? customer
                                            : '$customer • $issue',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: _textSecondary,
                                        ),
                                      ),
                                      if (created.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          created,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: Colors.grey.shade400,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      _hideBalance
                                          ? '••••'
                                          : '\$${price.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5,
                                        color: _textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    InkWell(
                                      onTap: () => _changeStatus(item),
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.circle,
                                                size: 6, color: color),
                                            const SizedBox(width: 4),
                                            Text(
                                              status,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: color,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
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

  Widget _headerCircleBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color iconColor = _emeraldDark,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, size: 19, color: iconColor),
        ),
      ),
    );
  }

  Widget _miniFinancePill({
    required String label,
    required String value,
    required Color accent,
    required IconData icon,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _goldAccent.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: accent, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                      ),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickAccessTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          borderRadius: BorderRadius.circular(18),
          child: Column(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _cardBorder),
                  boxShadow: [
                    BoxShadow(
                      color: _emeraldDark.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(icon, color: _emeraldMid, size: 26),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusMetricItem({
    required String label,
    required String value,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: _textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}