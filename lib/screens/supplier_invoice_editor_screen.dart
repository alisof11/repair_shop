import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../database_helper.dart';

class SupplierInvoiceEditorScreen extends StatefulWidget {
  final String initialInvoiceNumber;
  final List<dynamic> existingProducts;
  final List<String> previousSuppliers;

  const SupplierInvoiceEditorScreen({
    super.key,
    required this.initialInvoiceNumber,
    required this.existingProducts,
    required this.previousSuppliers,
  });

  @override
  State<SupplierInvoiceEditorScreen> createState() =>
      _SupplierInvoiceEditorScreenState();
}

class _SupplierInvoiceEditorScreenState
    extends State<SupplierInvoiceEditorScreen> {
  late String _invoiceNumber;
  late String _dateStr;
  late String _timeStr;

  String _supplierName = 'مورد عام';
  String _supplierPhone = '';
  String _paymentMode = 'نقدي'; // نقدي | بالدين | جزئي
  double _partialPaid = 0.0;
  String _currency = '\$';
  String _note = '';
  bool _addToWarehouse = true;

  double _discount = 0.0;
  final TextEditingController _itemInputCtrl = TextEditingController();
  final TextEditingController _discountCtrl = TextEditingController();

  final List<dynamic> _items = [];
  List<dynamic> _suggestions = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _invoiceNumber = widget.initialInvoiceNumber;
    _dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showInvoiceSetupDialog();
    });
  }

  @override
  void dispose() {
    _itemInputCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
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

  double get _subTotal {
    double sum = 0;
    for (final it in _items) {
      sum += _toInt(it['quantity']) * _toDouble(it['cost_price']);
    }
    return sum;
  }

  double get _netTotal {
    final net = _subTotal - _discount;
    return net < 0 ? 0.0 : net;
  }

  double get _effectivePaidAmount {
    if (_paymentMode == 'نقدي') return _netTotal;
    if (_paymentMode == 'بالدين') return 0.0;
    return _partialPaid > _netTotal ? _netTotal : _partialPaid;
  }

  Future<void> _showInvoiceSetupDialog() async {
    final supCtrl = TextEditingController(
      text: _supplierName == 'مورد عام' ? '' : _supplierName,
    );
    final phoneCtrl = TextEditingController(text: _supplierPhone);
    final noteCtrl = TextEditingController(text: _note);
    final partialCtrl = TextEditingController(
      text: _partialPaid > 0 ? _partialPaid.toString() : '',
    );

    String localMode = _paymentMode;
    String localCurrency = _currency;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  color: const Color(0xFF0F766E),
                  padding:
                      const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  child: const Row(
                    children: [
                      Expanded(
                        child: Text(
                          'رقم الفاتورة',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'التاريخ',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'التوقيت',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: _infoPill(_invoiceNumber)),
                          const SizedBox(width: 6),
                          Expanded(child: _infoPill(_dateStr)),
                          const SizedBox(width: 6),
                          Expanded(child: _infoPill(_timeStr)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            onPressed: () {
                              setLocal(() {
                                supCtrl.clear();
                                phoneCtrl.clear();
                              });
                            },
                            icon: const Icon(Icons.cleaning_services_outlined,
                                size: 20),
                            tooltip: 'مسح',
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextField(
                              controller: supCtrl,
                              onTap: () => _selectAllOnTap(supCtrl),
                              textAlign: TextAlign.center,
                              decoration: InputDecoration(
                                hintText: 'اسم المورد (افتراضي: مورد عام)',
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          if (widget.previousSuppliers.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFF0F766E),
                              ),
                              onPressed: () async {
                                final picked = await showDialog<String>(
                                  context: ctx,
                                  builder: (dCtx) => SimpleDialog(
                                    title: const Text('اختر مورداً سابقاً'),
                                    children: widget.previousSuppliers
                                        .map((s) => SimpleDialogOption(
                                              onPressed: () =>
                                                  Navigator.pop(dCtx, s),
                                              child: Text(s),
                                            ))
                                        .toList(),
                                  ),
                                );
                                if (picked != null) {
                                  setLocal(() => supCtrl.text = picked);
                                }
                              },
                              icon: const Icon(Icons.list_alt_rounded,
                                  color: Colors.white, size: 20),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 6,
                              children: ['نقدي', 'بالدين', 'جزئي'].map((m) {
                                final sel = localMode == m;
                                return ChoiceChip(
                                  label: Text(m,
                                      style: const TextStyle(fontSize: 12)),
                                  selected: sel,
                                  selectedColor: const Color(0xFFCCFBF1),
                                  onSelected: (_) =>
                                      setLocal(() => localMode = m),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(width: 6),
                          DropdownButton<String>(
                            value: localCurrency,
                            underline: const SizedBox(),
                            items: const [
                              DropdownMenuItem(value: '\$', child: Text('\$')),
                              DropdownMenuItem(value: '₺', child: Text('₺')),
                              DropdownMenuItem(value: 'ل.س', child: Text('ل.س')),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setLocal(() => localCurrency = v);
                              }
                            },
                          ),
                        ],
                      ),
                      if (localMode == 'جزئي') ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: partialCtrl,
                          onTap: () => _selectAllOnTap(partialCtrl),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: 'المبلغ المدفوع مقدماً ($_currency)',
                            hintText: '0',
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: noteCtrl,
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          hintText: 'ملاحظات (اختياري)',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _supplierName = supCtrl.text.trim().isEmpty
                                ? 'مورد عام'
                                : supCtrl.text.trim();
                            _supplierPhone = phoneCtrl.text.trim();
                            _paymentMode = localMode;
                            _currency = localCurrency;
                            _note = noteCtrl.text.trim();
                            _partialPaid =
                                double.tryParse(partialCtrl.text.trim()) ?? 0.0;
                          });
                          Navigator.pop(ctx);
                        },
                        child: const Text(
                          'البدء بالفاتورة',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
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

  Widget _infoPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: const Color(0xFF0F766E).withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }

  Future<void> _showQuickNewItemDialog(String initialName,
      {String barcode = ''}) async {
    final nameCtrl = TextEditingController(text: initialName);
    final buyCtrl = TextEditingController();
    final sellCtrl = TextEditingController();
    String unit = 'قطعة';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'يمكنك ترك الأسعار فارغة وتعديلها لاحقاً',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF16A34A),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  onTap: () => _selectAllOnTap(nameCtrl),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  decoration: InputDecoration(
                    hintText: 'اسم المادة',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          const Text('سعر الشراء',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F766E))),
                          const SizedBox(height: 6),
                          TextField(
                            controller: buyCtrl,
                            onTap: () => _selectAllOnTap(buyCtrl),
                            textAlign: TextAlign.center,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                              hintText: '0.0',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          const Text('سعر المبيع',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F766E))),
                          const SizedBox(height: 6),
                          TextField(
                            controller: sellCtrl,
                            onTap: () => _selectAllOnTap(sellCtrl),
                            textAlign: TextAlign.center,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                              hintText: '0.0',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: ['قطعة', 'علبة', 'دزينة', 'كرتونة'].map((u) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        label: Text(u, style: const TextStyle(fontSize: 11.5)),
                        selected: unit == u,
                        onSelected: (_) => setLocal(() => unit = u),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final buy = double.tryParse(buyCtrl.text.trim()) ?? 0.0;
                    final sell = double.tryParse(sellCtrl.text.trim()) ?? 0.0;
                    _addItemToInvoice(
                      name: name,
                      barcode: barcode,
                      costPrice: buy,
                      salePrice: sell,
                      unit: unit,
                    );
                    Navigator.pop(ctx);
                  },
                  child: const Text(
                    'حفظ وإضافة للفاتورة',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _addItemToInvoice({
    required String name,
    String barcode = '',
    required double costPrice,
    required double salePrice,
    String unit = 'قطعة',
    String category = 'قطع غيار',
  }) {
    setState(() {
      final existingIdx = _items.indexWhere(
        (e) => e['item_name'].toString().toLowerCase() == name.toLowerCase(),
      );
      if (existingIdx != -1) {
        _items[existingIdx]['quantity'] =
            _toInt(_items[existingIdx]['quantity']) + 1;
      } else {
        _items.insert(0, {
          'item_name': name,
          'barcode': barcode,
          'category': category,
          'unit': unit,
          'quantity': 1,
          'cost_price': costPrice,
          'sale_price': salePrice,
        });
      }
      _itemInputCtrl.clear();
      _suggestions = [];
    });
    HapticFeedback.lightImpact();
  }

  void _onSearchChanged(String val) {
    final q = val.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    setState(() {
      _suggestions = widget.existingProducts
          .where((p) =>
              p['name'].toString().toLowerCase().contains(q) ||
              p['barcode'].toString().toLowerCase().contains(q))
          .take(5)
          .toList();
    });
  }

  Future<void> _onSubmitItemInput() async {
    final text = _itemInputCtrl.text.trim();
    if (text.isEmpty) return;

    final match = widget.existingProducts.where((p) =>
        p['name'].toString().toLowerCase() == text.toLowerCase() ||
        p['barcode'].toString() == text);

    if (match.isNotEmpty) {
      final p = match.first;
      _addItemToInvoice(
        name: p['name'].toString(),
        barcode: p['barcode'].toString(),
        costPrice: _toDouble(p['cost_price']),
        salePrice: _toDouble(p['sale_price']),
        category: p['category'].toString(),
      );
    } else {
      await _showQuickNewItemDialog(text);
    }
  }

  Future<void> _scanAndAddItem() async {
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
            ],
          ),
        ),
      ),
    );

    if (scanned == null || !mounted) return;
    final found = await DatabaseHelper.instance.getProductByBarcode(scanned!);
    if (found != null) {
      _addItemToInvoice(
        name: found['name'].toString(),
        barcode: found['barcode'].toString(),
        costPrice: _toDouble(found['cost_price']),
        salePrice: _toDouble(found['sale_price']),
        category: found['category'].toString(),
      );
    } else {
      await _showQuickNewItemDialog('', barcode: scanned!);
    }
  }

  Future<void> _editItemPriceDialog(int index) async {
    final it = _items[index];
    final currentPrice = _toDouble(it['cost_price']);
    final priceCtrl = TextEditingController(
      text: currentPrice > 0 ? currentPrice.toString() : '',
    );
    final qtyCtrl = TextEditingController(
      text: _toInt(it['quantity']).toString(),
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('تعديل: ${it['item_name']}'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: qtyCtrl,
                onTap: () => _selectAllOnTap(qtyCtrl),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: 'الكمية',
                  hintText: '1',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: priceCtrl,
                onTap: () => _selectAllOnTap(priceCtrl),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: 'السعر الإفرادي',
                  hintText: '0.0',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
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
            onPressed: () {
              setState(() {
                final q = int.tryParse(qtyCtrl.text.trim()) ?? 1;
                final p = double.tryParse(priceCtrl.text.trim()) ?? 0.0;
                _items[index]['quantity'] = q > 0 ? q : 1;
                _items[index]['cost_price'] = p >= 0 ? p : 0.0;
              });
              Navigator.pop(ctx);
            },
            child: const Text('تحديث'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveInvoice() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أضف مادة واحدة على الأقل قبل حفظ الفاتورة'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    await DatabaseHelper.instance.insertSupplierInvoice(
      supplierName: _supplierName,
      supplierPhone: _supplierPhone,
      invoiceNumber: _invoiceNumber,
      totalAmount: _netTotal,
      paidAmount: _effectivePaidAmount,
      note: _discount > 0
          ? '${_note.isNotEmpty ? '$_note • ' : ''}خصم: $_discount $_currency'
          : _note,
      items: _items,
      addToWarehouse: _addToWarehouse,
    );

    HapticFeedback.heavyImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم حفظ الفاتورة وتحديث المستودع بنجاح'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF0F766E),
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'فاتورة مورد #$_invoiceNumber',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton.icon(
            onPressed: _showInvoiceSetupDialog,
            icon: const Icon(Icons.edit_note_rounded,
                color: Color(0xFF2DD4BF), size: 20),
            label: const Text(
              'بيانات المورد',
              style: TextStyle(color: Colors.white, fontSize: 12.5),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 4),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _saveInvoice,
              icon: const Icon(Icons.save_rounded, size: 18),
              label: const Text('حفظ الفاتورة',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: _scanAndAddItem,
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFE0F2FE),
                        foregroundColor: const Color(0xFF0369A1),
                      ),
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      tooltip: 'مسح باركود',
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _itemInputCtrl,
                        onChanged: _onSearchChanged,
                        onSubmitted: (_) => _onSubmitItemInput(),
                        decoration: InputDecoration(
                          hintText: 'أدخل اسم المادة لإضافتها للفاتورة...',
                          isDense: true,
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.add_circle_rounded,
                                color: Color(0xFF0F766E)),
                            onPressed: _onSubmitItemInput,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_suggestions.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: _suggestions.map((p) {
                        return ListTile(
                          dense: true,
                          title: Text(
                            '${p['name']}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'المتوفر: ${_toInt(p['stock_qty'])} • شراء: $_currency${_toDouble(p['cost_price']).toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          trailing: const Icon(Icons.add_rounded,
                              color: Color(0xFF0F766E)),
                          onTap: () => _addItemToInvoice(
                            name: p['name'].toString(),
                            barcode: p['barcode'].toString(),
                            costPrice: _toDouble(p['cost_price']),
                            salePrice: _toDouble(p['sale_price']),
                            category: p['category'].toString(),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            color: const Color(0xFF0F766E),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            child: const Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    'الكمية',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'الوحدة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'الإفرادي',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'الإجمالي',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _items.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.receipt_long_outlined,
                              size: 44, color: Colors.grey.shade400),
                          const SizedBox(height: 6),
                          Text(
                            'اكتب اسم المادة بالأعلى أو امسح الباركود لإضافتها',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(10),
                    itemCount: _items.length,
                    itemBuilder: (_, idx) {
                      final it = _items[idx];
                      final qty = _toInt(it['quantity']);
                      final price = _toDouble(it['cost_price']);
                      final lineTotal = qty * price;
                      final unit = (it['unit'] ?? 'قطعة').toString();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                InkWell(
                                  onTap: () {
                                    setState(
                                        () => _items[idx]['quantity'] = qty + 1);
                                    HapticFeedback.selectionClick();
                                  },
                                  child: const Icon(Icons.add_circle,
                                      color: Color(0xFF0F766E), size: 26),
                                ),
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () {
                                    if (qty > 1) {
                                      setState(() =>
                                          _items[idx]['quantity'] = qty - 1);
                                      HapticFeedback.selectionClick();
                                    }
                                  },
                                  child: const Icon(Icons.remove_circle,
                                      color: Color(0xFF0284C7), size: 26),
                                ),
                                Expanded(
                                  child: Text(
                                    '${it['item_name']}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15.5,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  constraints: const BoxConstraints(),
                                  padding: EdgeInsets.zero,
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent, size: 20),
                                  onPressed: () {
                                    setState(() => _items.removeAt(idx));
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => _editItemPriceDialog(idx),
                                    child: _cellBox('$qty'),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 7),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0F766E),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      unit,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => _editItemPriceDialog(idx),
                                    child: _cellBox(price.toStringAsFixed(2)),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _cellBox(
                                    lineTotal.toStringAsFixed(2),
                                    bold: true,
                                    color: const Color(0xFF0F766E),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    color: const Color(0xFF0F172A),
                    padding:
                        const EdgeInsets.symmetric(vertical: 7, horizontal: 14),
                    child: Text(
                      'المجموع [ ${_subTotal.toStringAsFixed(2)} $_currency ]  شراء $_paymentMode  -  $_supplierName',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _discountCtrl,
                            onTap: () => _selectAllOnTap(_discountCtrl),
                            onChanged: (v) {
                              setState(() {
                                _discount = double.tryParse(v.trim()) ?? 0.0;
                              });
                            },
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textAlign: TextAlign.center,
                            decoration: InputDecoration(
                              labelText: 'الخصم',
                              hintText: '0',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDFA),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: const Color(0xFF0F766E)
                                      .withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'الصافي:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  '${_netTotal.toStringAsFixed(2)} $_currency',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                    color: Color(0xFF0F766E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              height: 24,
                              width: 24,
                              child: Checkbox(
                                value: _addToWarehouse,
                                activeColor: const Color(0xFF0F766E),
                                onChanged: (v) => setState(
                                    () => _addToWarehouse = v ?? true),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'ترحيل للمستودع تلقائياً',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _items.clear();
                              _discount = 0;
                              _discountCtrl.clear();
                            });
                            _showInvoiceSetupDialog();
                          },
                          icon: const Icon(Icons.add, size: 17),
                          label: const Text(
                            'فاتورة جديدة',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cellBox(String text, {bool bold = false, Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontWeight: bold ? FontWeight.bold : FontWeight.w600,
          fontSize: 13,
          color: color ?? const Color(0xFF0F172A),
        ),
      ),
    );
  }
}