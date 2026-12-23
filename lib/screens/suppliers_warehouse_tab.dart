import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../database_helper.dart';
import 'supplier_invoice_editor_screen.dart';
import 'warehouse_inventory_screen.dart';

class SuppliersWarehouseTab extends StatefulWidget {
  final VoidCallback onRefresh;

  const SuppliersWarehouseTab({
    super.key,
    required this.onRefresh,
  });

  @override
  State<SuppliersWarehouseTab> createState() => _SuppliersWarehouseTabState();
}

class _SuppliersWarehouseTabState extends State<SuppliersWarehouseTab>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<dynamic> _products = [];
  List<dynamic> _invoices = [];
  bool _loading = true;

  String _warehouseSearch = '';
  String _selectedCategory = 'الكل';
  String _invoiceSearch = '';

  final List<String> _categories = const [
    'الكل',
    'قطع غيار',
    'شاشات',
    'بطاريات',
    'إكسسوارات',
    'شواحن وكابلات',
    'أخرى',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAllData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _loading = true);
    final products = await DatabaseHelper.instance.getAllProducts();
    final invoices = await DatabaseHelper.instance.getAllSupplierInvoices();
    if (!mounted) return;
    setState(() {
      _products = products;
      _invoices = invoices;
      _loading = false;
    });
  }

  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '0') ?? 0.0;
  }

  int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '0') ?? 0;
  }

  void _selectAllOnTap(TextEditingController ctrl) {
    if (ctrl.text.isNotEmpty) {
      ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: ctrl.text.length,
      );
    }
  }

  Future<String?> _scanBarcodeDialog() async {
    String? scanned;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 360,
          child: Stack(
            children: [
              MobileScanner(
                onDetect: (capture) {
                  if (scanned != null) return;
                  final barcodes = capture.barcodes;
                  if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                    scanned = barcodes.first.rawValue!;
                    HapticFeedback.mediumImpact();
                    Navigator.pop(ctx);
                  }
                },
              ),
              Positioned(
                top: 10,
                right: 10,
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ),
              const Positioned(
                bottom: 14,
                left: 0,
                right: 0,
                child: Text(
                  'وجّه الكاميرا نحو الباركود',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return scanned;
  }

  // ===================== فتح شاشة جرد المستودع السريع =====================
  Future<void> _openInventoryScreen() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const WarehouseInventoryScreen()),
    );
    if (updated == true) {
      await _loadAllData();
      widget.onRefresh();
    }
  }

  // ===================== فتح شاشة فاتورة مورد جديدة =====================
  Future<void> _openNewInvoiceScreen() async {
    final nextNum = (_invoices.length + 1).toString();
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SupplierInvoiceEditorScreen(
          initialInvoiceNumber: nextNum,
          existingProducts: _products,
          previousSuppliers: _invoices
              .map((e) => (e['supplier_name'] ?? '').toString())
              .where((name) => name.trim().isNotEmpty)
              .toSet()
              .toList(),
        ),
      ),
    );

    if (saved == true) {
      await _loadAllData();
      widget.onRefresh();
    }
  }

  // ===================== إضافة / تعديل صنف في المستودع =====================
  Future<void> _showProductSheet({dynamic existing}) async {
    final isEdit = existing != null;
    final existingCost = isEdit ? _toDouble(existing['cost_price']) : 0.0;
    final existingSale = isEdit ? _toDouble(existing['sale_price']) : 0.0;
    final existingQty = isEdit ? _toInt(existing['stock_qty']) : 0;

    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final barcodeCtrl =
        TextEditingController(text: existing?['barcode']?.toString() ?? '');
    final costCtrl = TextEditingController(
      text: (isEdit && existingCost > 0) ? existingCost.toString() : '',
    );
    final saleCtrl = TextEditingController(
      text: (isEdit && existingSale > 0) ? existingSale.toString() : '',
    );
    final qtyCtrl = TextEditingController(
      text: isEdit ? existingQty.toString() : '',
    );

    String category = existing?['category']?.toString() ?? 'قطع غيار';
    if (!_categories.contains(category) || category == 'الكل') {
      category = 'قطع غيار';
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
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
                Text(
                  isEdit ? 'تعديل صنف في المستودع' : 'إدراج بضاعة جديدة للمستودع',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  onTap: () => _selectAllOnTap(nameCtrl),
                  decoration: InputDecoration(
                    labelText: 'اسم الصنف / القطعة *',
                    prefixIcon: const Icon(Icons.inventory_2_outlined),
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
                        controller: barcodeCtrl,
                        onTap: () => _selectAllOnTap(barcodeCtrl),
                        decoration: InputDecoration(
                          labelText: 'الباركود (اختياري)',
                          prefixIcon: const Icon(Icons.qr_code_rounded),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      onPressed: () async {
                        final code = await _scanBarcodeDialog();
                        if (code != null) {
                          setLocal(() => barcodeCtrl.text = code);
                        }
                      },
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      tooltip: 'مسح باركود',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: InputDecoration(
                    labelText: 'التصنيف',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: _categories
                      .where((c) => c != 'الكل')
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        onTap: () => _selectAllOnTap(costCtrl),
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: 'سعر الشراء (\$)',
                          hintText: '0.0',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: saleCtrl,
                        onTap: () => _selectAllOnTap(saleCtrl),
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: 'سعر المبيع (\$)',
                          hintText: '0.0',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        onTap: () => _selectAllOnTap(qtyCtrl),
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'الكمية',
                          hintText: '1',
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
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;

                    final barcode = barcodeCtrl.text.trim().isEmpty
                        ? 'ITEM-${DateTime.now().millisecondsSinceEpoch}'
                        : barcodeCtrl.text.trim();
                    final cost = double.tryParse(costCtrl.text.trim()) ?? 0.0;
                    final sale = double.tryParse(saleCtrl.text.trim()) ?? 0.0;
                    final qty = int.tryParse(qtyCtrl.text.trim()) ??
                        (isEdit ? 0 : 1);

                    if (isEdit) {
                      await DatabaseHelper.instance.updateProduct(
                        existing['id'] as int,
                        {
                          'name': name,
                          'barcode': barcode,
                          'category': category,
                          'cost_price': cost,
                          'sale_price': sale,
                          'stock_qty': qty,
                        },
                      );
                    } else {
                      await DatabaseHelper.instance.upsertProduct({
                        'name': name,
                        'barcode': barcode,
                        'category': category,
                        'cost_price': cost,
                        'sale_price': sale,
                        'stock_qty': qty,
                        'created_at': DateTime.now().toString().substring(0, 16),
                      });
                    }

                    HapticFeedback.mediumImpact();
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _loadAllData();
                    widget.onRefresh();
                  },
                  icon: const Icon(Icons.save_rounded),
                  label: Text(
                    isEdit ? 'حفظ التعديلات' : 'إضافة للمستودع',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteProduct(dynamic product) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('حذف الصنف'),
        content: Text('هل تريد حذف "${product['name']}" من المستودع؟'),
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

    await DatabaseHelper.instance.deleteProduct(product['id'] as int);
    HapticFeedback.mediumImpact();
    await _loadAllData();
    widget.onRefresh();
  }

  // ===================== عرض تفاصيل فاتورة مورد وسدادها =====================
  Future<void> _showInvoiceDetailsSheet(dynamic inv) async {
    final invId = inv['id'] as int;
    final items = await DatabaseHelper.instance.getSupplierInvoiceItems(invId);
    if (!mounted) return;

    final total = _toDouble(inv['total_amount']);
    final paid = _toDouble(inv['paid_amount']);
    final remaining = (total - paid) < 0 ? 0.0 : (total - paid);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.68,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        builder: (ctx, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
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
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inv['supplier_name']?.toString() ?? 'مورد',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'فاتورة رقم #${inv['invoice_number']}  •  ${inv['created_at']}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: Color(0xFFDC2626)),
                    tooltip: 'حذف الفاتورة',
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _deleteInvoice(inv);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _miniMetric('الإجمالي', '\$${total.toStringAsFixed(2)}',
                        const Color(0xFF0F172A)),
                    _miniMetric('المدفوع', '\$${paid.toStringAsFixed(2)}',
                        const Color(0xFF059669)),
                    _miniMetric(
                        'المتبقي',
                        '\$${remaining.toStringAsFixed(2)}',
                        remaining > 0.009
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF64748B)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'الأصناف في الفاتورة:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  controller: scrollCtrl,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 12),
                  itemBuilder: (_, i) {
                    final it = items[i];
                    final qty = _toInt(it['quantity']);
                    final cost = _toDouble(it['cost_price']);
                    final lineTotal = _toDouble(it['line_total']);
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                it['item_name']?.toString() ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'الكمية: $qty × \$${cost.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '\$${lineTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F766E),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              if (remaining > 0.009) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showPaySupplierDialog(inv);
                  },
                  icon: const Icon(Icons.payments_rounded),
                  label: Text(
                    'تسديد دفعة للمورد (المتبقي \$${remaining.toStringAsFixed(2)})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPaySupplierDialog(dynamic inv) async {
    final total = _toDouble(inv['total_amount']);
    final paid = _toDouble(inv['paid_amount']);
    final remaining = (total - paid) < 0 ? 0.0 : (total - paid);
    final payCtrl = TextEditingController(text: remaining.toStringAsFixed(2));

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'تسديد دفعة — ${inv['supplier_name']}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: payCtrl,
          autofocus: true,
          onTap: () => _selectAllOnTap(payCtrl),
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'المبلغ المدفوع (\$)',
            helperText: 'المتبقي على الفاتورة: \$${remaining.toStringAsFixed(2)}',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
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
              final add = double.tryParse(payCtrl.text.trim()) ?? 0.0;
              if (add <= 0) return;
              final newPaid = (paid + add) > total ? total : (paid + add);
              await DatabaseHelper.instance.updateSupplierInvoicePaid(
                inv['id'] as int,
                newPaid,
              );
              HapticFeedback.mediumImpact();
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadAllData();
              widget.onRefresh();
            },
            child: const Text('تأكيد السداد'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteInvoice(dynamic inv) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('حذف فاتورة المورد'),
        content: Text(
          'هل تريد حذف فاتورة "${inv['supplier_name']}" رقم #${inv['invoice_number']}؟',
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

    await DatabaseHelper.instance.deleteSupplierInvoice(inv['id'] as int);
    HapticFeedback.mediumImpact();
    await _loadAllData();
    widget.onRefresh();
  }

  Widget _miniMetric(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  // ===================== تبويب المستودع والبضاعة =====================
  Widget _buildWarehouseTab() {
    int totalUnits = 0;
    double totalStockCost = 0.0;
    int lowStockCount = 0;

    for (final p in _products) {
      final qty = _toInt(p['stock_qty']);
      final cost = _toDouble(p['cost_price']);
      totalUnits += qty;
      totalStockCost += qty * cost;
      if (qty <= 2) lowStockCount++;
    }

    final filtered = _products.where((p) {
      if (_selectedCategory != 'الكل' &&
          (p['category'] ?? '').toString() != _selectedCategory) {
        return false;
      }
      if (_warehouseSearch.isNotEmpty) {
        final q = _warehouseSearch.toLowerCase();
        final name = (p['name'] ?? '').toString().toLowerCase();
        final barcode = (p['barcode'] ?? '').toString().toLowerCase();
        if (!name.contains(q) && !barcode.contains(q)) return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        // بطاقة ملخص المستودع
        Container(
          margin: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF134E4A)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    const Text('الأصناف / القطع',
                        style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                    const SizedBox(height: 2),
                    Text(
                      '${_products.length} / $totalUnits',
                      style: const TextStyle(
                        color: Color(0xFF2DD4BF),
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 32, color: Colors.white24),
              Expanded(
                child: Column(
                  children: [
                    const Text('قيمة المخزون',
                        style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                    const SizedBox(height: 2),
                    Text(
                      '\$${totalStockCost.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 32, color: Colors.white24),
              Expanded(
                child: Column(
                  children: [
                    const Text('نواقص (≤2)',
                        style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                    const SizedBox(height: 2),
                    Text(
                      '$lowStockCount',
                      style: TextStyle(
                        color: lowStockCount > 0
                            ? const Color(0xFFF87171)
                            : const Color(0xFF34D399),
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // أزرار الإجراءات السريعة: إدراج بضاعة + جرد المستودع السريع
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _showProductSheet(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: const Icon(Icons.add_box_rounded, size: 19),
                  label: const Text(
                    'إدراج بضاعة',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _openInventoryScreen,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: const Color(0xFF2DD4BF),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: const Icon(Icons.fact_check_rounded, size: 19),
                  label: const Text(
                    'جرد المستودع',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // البحث
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: TextField(
            onChanged: (v) => setState(() => _warehouseSearch = v.trim()),
            decoration: InputDecoration(
              hintText: 'ابحث باسم القطعة أو الباركود...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),

        // التصنيفات
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            children: _categories.map((cat) {
              final sel = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: sel ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                  selected: sel,
                  selectedColor: const Color(0xFF0F766E),
                  backgroundColor: Colors.white,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                ),
              );
            }).toList(),
          ),
        ),

        // قائمة الأصناف
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'لا توجد أصناف في المستودع حالياً',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 110),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final p = filtered[i];
                    final qty = _toInt(p['stock_qty']);
                    final cost = _toDouble(p['cost_price']);
                    final sale = _toDouble(p['sale_price']);
                    final isLow = qty <= 2;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isLow
                              ? const Color(0xFFFCA5A5)
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: isLow
                                  ? const Color(0xFFFEE2E2)
                                  : const Color(0xFFCCFBF1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                '$qty',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: isLow
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFF0F766E),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p['name']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${p['category']}  •  شراء: \$${cost.toStringAsFixed(2)}  •  مبيع: \$${sale.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined,
                                color: Color(0xFF0F766E), size: 20),
                            onPressed: () => _showProductSheet(existing: p),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded,
                                color: Color(0xFFDC2626), size: 20),
                            onPressed: () => _deleteProduct(p),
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

  // ===================== تبويب فواتير الموردين =====================
  Widget _buildInvoicesTab() {
    double totalPurchases = 0.0;
    double totalSupplierDebt = 0.0;

    for (final inv in _invoices) {
      final total = _toDouble(inv['total_amount']);
      final paid = _toDouble(inv['paid_amount']);
      totalPurchases += total;
      if (total > paid) totalSupplierDebt += (total - paid);
    }

    final filtered = _invoices.where((inv) {
      if (_invoiceSearch.isEmpty) return true;
      final q = _invoiceSearch.toLowerCase();
      final name = (inv['supplier_name'] ?? '').toString().toLowerCase();
      final numStr = (inv['invoice_number'] ?? '').toString().toLowerCase();
      return name.contains(q) || numStr.contains(q);
    }).toList();

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF134E4A)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    const Text('إجمالي المشتريات',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(
                      '\$${totalPurchases.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 34, color: Colors.white24),
              Expanded(
                child: Column(
                  children: [
                    const Text('ذمم الموردين المتبقية',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(
                      '\$${totalSupplierDebt.toStringAsFixed(2)}',
                      style: TextStyle(
                        color: totalSupplierDebt > 0
                            ? const Color(0xFFF87171)
                            : const Color(0xFF34D399),
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _invoiceSearch = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم المورد أو رقم الفاتورة...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _openNewInvoiceScreen,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.receipt_long_rounded, size: 19),
                label: const Text(
                  'فاتورة جديدة',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'لا توجد فواتير موردين مسجلة بعد',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 110),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final inv = filtered[i];
                    final total = _toDouble(inv['total_amount']);
                    final paid = _toDouble(inv['paid_amount']);
                    final rem = (total - paid) < 0 ? 0.0 : (total - paid);
                    final isPaid = rem <= 0.009;

                    return InkWell(
                      onTap: () => _showInvoiceDetailsSheet(inv),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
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
                              backgroundColor: isPaid
                                  ? const Color(0xFFD1FAE5)
                                  : const Color(0xFFFEE2E2),
                              child: Icon(
                                isPaid
                                    ? Icons.check_circle_rounded
                                    : Icons.pending_actions_rounded,
                                color: isPaid
                                    ? const Color(0xFF059669)
                                    : const Color(0xFFDC2626),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    inv['supplier_name']?.toString() ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    'فاتورة #${inv['invoice_number']}  •  ${inv['created_at']}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF64748B),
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
                                  isPaid
                                      ? 'مسددة بالكامل'
                                      : 'متبقي \$${rem.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isPaid
                                        ? const Color(0xFF059669)
                                        : const Color(0xFFDC2626),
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(14, 6, 14, 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: TabBar(
            controller: _tabController,
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            indicator: BoxDecoration(
              color: const Color(0xFF0F766E),
              borderRadius: BorderRadius.circular(12),
            ),
            labelColor: Colors.white,
            unselectedLabelColor: const Color(0xFF475569),
            labelStyle: const TextStyle(fontWeight: FontWeight.bold),
            tabs: const [
              Tab(text: 'المستودع والبضاعة'),
              Tab(text: 'فواتير الموردين'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildWarehouseTab(),
              _buildInvoicesTab(),
            ],
          ),
        ),
      ],
    );
  }
}