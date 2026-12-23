import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../database_helper.dart';
import '../widgets/barcode_scanner_sheet.dart';

class SalesTab extends StatefulWidget {
  final VoidCallback onRefresh;

  const SalesTab({
    super.key,
    required this.onRefresh,
  });

  @override
  State<SalesTab> createState() => _SalesTabState();
}

class _SalesTabState extends State<SalesTab> {
  List<dynamic> _sales = [];
  String _searchQuery = '';
  String _selectedCategory = 'الكل';
  final TextEditingController _searchCtrl = TextEditingController();

  final List<String> _categories = const [
    'الكل',
    'شواحن وكابلات',
    'كفرات ولصقات',
    'سماعات',
    'قطع غيار',
    'إكسسوارات',
  ];

  final List<String> _quickItems = const [
    'شاحن أصلي',
    'كبل شحن',
    'لصقة حماية',
    'كفر سيليكون',
    'سماعة سلكية',
    'سماعة بلوتوث',
  ];

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSales() async {
    final data = await DatabaseHelper.instance.getAllSales();
    if (!mounted) return;
    setState(() => _sales = data);
  }

  double _toDouble(dynamic val) {
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString() ?? '0') ?? 0.0;
  }

  int _toInt(dynamic val) {
    if (val is int) return val;
    return int.tryParse(val?.toString() ?? '1') ?? 1;
  }

  List<dynamic> get _filteredSales {
    return _sales.where((s) {
      final cat = (s['category'] ?? '').toString();
      if (_selectedCategory != 'الكل' && cat != _selectedCategory) {
        return false;
      }
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      return (s['item_name'] ?? '').toString().toLowerCase().contains(q) ||
          (s['customer_name'] ?? '').toString().toLowerCase().contains(q) ||
          (s['barcode'] ?? '').toString().toLowerCase().contains(q) ||
          cat.toLowerCase().contains(q);
    }).toList();
  }

  double get _todaySalesTotal {
    final todayPrefix = DateTime.now().toString().substring(0, 10);
    double sum = 0;
    for (final s in _sales) {
      if ((s['created_at'] ?? '').toString().startsWith(todayPrefix)) {
        sum += _toDouble(s['paid_amount']);
      }
    }
    return sum;
  }

  double get _allSalesTotal {
    double sum = 0;
    for (final s in _sales) {
      sum += _toDouble(s['total_price']);
    }
    return sum;
  }

  double get _allSalesProfit {
    double sum = 0;
    for (final s in _sales) {
      final qty = _toInt(s['quantity']) > 0 ? _toInt(s['quantity']) : 1;
      final cost = _toDouble(s['cost_price']) * qty;
      final total = _toDouble(s['total_price']);
      sum += (total - cost);
    }
    return sum;
  }

  Color _paymentStatusColor(String status) {
    switch (status) {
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

  Future<void> _quickScanAndSell() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    final product = await DatabaseHelper.instance.getProductByBarcode(code);
    if (!mounted) return;
    _showAddSaleSheet(initialBarcode: code, savedProduct: product);
  }

  void _showAddSaleSheet({String? initialBarcode, dynamic savedProduct}) {
    final barcodeCtrl = TextEditingController(text: initialBarcode ?? '');
    final itemCtrl = TextEditingController(
      text: savedProduct != null ? (savedProduct['name'] ?? '').toString() : '',
    );
    final qtyCtrl = TextEditingController(text: '1');
    final costCtrl = TextEditingController(
      text: savedProduct != null
          ? _toDouble(savedProduct['cost_price']).toString()
          : '',
    );
    final priceCtrl = TextEditingController(
      text: savedProduct != null
          ? _toDouble(savedProduct['sale_price']).toString()
          : '',
    );
    final paidCtrl = TextEditingController();
    final customerCtrl = TextEditingController();

    String selectedCat = savedProduct != null &&
            _categories.contains(savedProduct['category'])
        ? savedProduct['category'].toString()
        : 'شواحن وكابلات';
    bool isFullCash = true;

    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final qty = int.tryParse(qtyCtrl.text.trim()) ?? 1;
          final safeQty = qty > 0 ? qty : 1;
          final cost = double.tryParse(costCtrl.text.trim()) ?? 0.0;
          final price = double.tryParse(priceCtrl.text.trim()) ?? 0.0;
          final total = price * safeQty;
          final profit = total - (cost * safeQty);

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              top: 14,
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
                    'تسجيل عملية بيع جديدة',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: barcodeCtrl,
                          decoration: InputDecoration(
                            labelText: 'الباركود (اختياري)',
                            prefixIcon: const Icon(Icons.qr_code_2, size: 20),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 54,
                        child: FilledButton.tonalIcon(
                          onPressed: () async {
                            final code = await scanBarcode(ctx);
                            if (code == null) return;
                            final found = await DatabaseHelper.instance
                                .getProductByBarcode(code);
                            setSheetState(() {
                              barcodeCtrl.text = code;
                              if (found != null) {
                                itemCtrl.text = (found['name'] ?? '').toString();
                                costCtrl.text =
                                    _toDouble(found['cost_price']).toString();
                                priceCtrl.text =
                                    _toDouble(found['sale_price']).toString();
                                if (_categories.contains(found['category'])) {
                                  selectedCat = found['category'].toString();
                                }
                              }
                            });
                          },
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                          label: const Text('مسح'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _quickItems.map((qItem) {
                      return ActionChip(
                        label: Text(qItem, style: const TextStyle(fontSize: 11)),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setSheetState(() => itemCtrl.text = qItem);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),

                  TextField(
                    controller: itemCtrl,
                    decoration: InputDecoration(
                      labelText: 'اسم المنتج / الإكسسوار *',
                      prefixIcon:
                          const Icon(Icons.shopping_bag_outlined, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedCat,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'الفئة',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: _categories
                              .where((c) => c != 'الكل')
                              .map((c) =>
                                  DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => selectedCat = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            labelText: 'الكمية',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: costCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            labelText: 'التكلفة للقطعة \$',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            labelText: 'سعر البيع للقطعة \$ *',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'الإجمالي: \$${total.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'الربح: \$${profit.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: profit >= 0
                                ? const Color(0xFF0F766E)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'الدفع نقداً بالكامل',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isFullCash
                          ? 'سيُضاف كامل المبلغ للصندوق'
                          : 'سيظهر المتبقي تلقائياً في صفحة الديون (بدون تكرار)',
                      style: const TextStyle(fontSize: 11),
                    ),
                    value: isFullCash,
                    onChanged: (v) => setSheetState(() => isFullCash = v),
                  ),

                  if (!isFullCash) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: customerCtrl,
                            decoration: InputDecoration(
                              labelText: 'اسم الزبون (للدين) *',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: paidCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'المدفوع الآن \$',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],

                  const SizedBox(height: 6),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () async {
                      if (itemCtrl.text.trim().isEmpty || total <= 0) {
                        HapticFeedback.vibrate();
                        return;
                      }
                      if (!isFullCash && customerCtrl.text.trim().isEmpty) {
                        HapticFeedback.vibrate();
                        return;
                      }

                      final rawPaid = isFullCash
                          ? total
                          : (double.tryParse(paidCtrl.text.trim()) ?? 0.0);
                      final safePaid =
                          rawPaid > total ? total : (rawPaid < 0 ? 0.0 : rawPaid);
                      final nowStr = DateTime.now().toString().substring(0, 16);
                      final barcode = barcodeCtrl.text.trim();

                      await DatabaseHelper.instance.insertSale({
                        'barcode': barcode,
                        'item_name': itemCtrl.text.trim(),
                        'category': selectedCat,
                        'quantity': safeQty,
                        'cost_price': cost,
                        'sale_price': price,
                        'total_price': total,
                        'paid_amount': safePaid,
                        'customer_name':
                            isFullCash ? 'زبون نقدي' : customerCtrl.text.trim(),
                        'created_at': nowStr,
                      });

                      if (barcode.isNotEmpty) {
                        await DatabaseHelper.instance.upsertProduct({
                          'barcode': barcode,
                          'name': itemCtrl.text.trim(),
                          'category': selectedCat,
                          'cost_price': cost,
                          'sale_price': price,
                          'created_at': nowStr,
                        });
                      }

                      HapticFeedback.mediumImpact();
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadSales();
                      widget.onRefresh();
                    },
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('تأكيد البيع',
                        style: TextStyle(fontSize: 16)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteSale(dynamic sale) async {
    HapticFeedback.mediumImpact();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('حذف عملية بيع'),
        content: Text(
          'هل تريد حذف "${sale['item_name']}" من سجل المبيعات مع أي دفعات مرتبطة بها؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteSaleCompletely(sale['id'] as int);
      await _loadSales();
      widget.onRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredSales;

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2563EB).withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'مبيعات اليوم (النقدي)',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '\$${_todaySalesTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      IconButton.filled(
                        tooltip: 'مسح باركود سريع',
                        onPressed: _quickScanAndSell,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () => _showAddSaleSheet(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF1E3A8A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        icon: const Icon(Icons.add_shopping_cart_rounded,
                            size: 18),
                        label: const Text(
                          'بيع جديد',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'الإجمالي',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          Text(
                            '\$${_allSalesTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'صافي الربح',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          Text(
                            '\$${_allSalesProfit.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Color(0xFF6EE7B7),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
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

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              hintText: 'ابحث باسم المنتج، الباركود، أو الزبون...',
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
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, index) {
              final cat = _categories[index];
              return ChoiceChip(
                label: Text(cat, style: const TextStyle(fontSize: 12)),
                selected: _selectedCategory == cat,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedCategory = cat);
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),

        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shopping_bag_outlined,
                        size: 56,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'لا توجد مبيعات مسجلة بعد.\nاضغط على أيقونة الباركود أو "بيع جديد" للبدء.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                  itemCount: list.length,
                  itemBuilder: (_, index) {
                    final sale = list[index];
                    final qty =
                        _toInt(sale['quantity']) > 0 ? _toInt(sale['quantity']) : 1;
                    final total = _toDouble(sale['total_price']);
                    final cost = _toDouble(sale['cost_price']) * qty;
                    final profit = total - cost;
                    final paid = _toDouble(sale['paid_amount']);
                    final payStatus =
                        DatabaseHelper.getPaymentStatus(total, paid);
                    final payColor = _paymentStatusColor(payStatus);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: const Color(0xFFDBEAFE),
                            child: const Icon(
                              Icons.shopping_bag_rounded,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '${sale['item_name']} (×$qty)',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: Color(0xFF0F172A),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: payColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        payStatus,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: payColor,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${sale['category']} • ${sale['customer_name']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                Text(
                                  '${sale['created_at']}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey.shade400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '\$${total.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'ربح \$${profit.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF0F766E),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () => _confirmDeleteSale(sale),
                            icon: Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}