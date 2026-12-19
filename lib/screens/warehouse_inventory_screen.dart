import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../database_helper.dart';

class WarehouseInventoryScreen extends StatefulWidget {
  const WarehouseInventoryScreen({super.key});

  @override
  State<WarehouseInventoryScreen> createState() =>
      _WarehouseInventoryScreenState();
}

class _WarehouseInventoryScreenState extends State<WarehouseInventoryScreen> {
  List<dynamic> _products = [];
  final Map<int, int> _actualCounts = {};
  bool _loading = true;
  bool _saving = false;
  bool _exporting = false;

  String _searchQuery = '';
  String _filter = 'الكل'; // الكل | فروقات | عجز | زيادة
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '0') ?? 0;
  }

  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '0') ?? 0.0;
  }

  Future<void> _loadProducts() async {
    setState(() => _loading = true);
    final rows = await DatabaseHelper.instance.getAllProducts();
    if (!mounted) return;
    _actualCounts.clear();
    for (final p in rows) {
      final id = p['id'] as int;
      _actualCounts[id] = _toInt(p['stock_qty']);
    }
    setState(() {
      _products = rows;
      _loading = false;
    });
  }

  // ===================== توليد ملف PDF لتقرير الجرد =====================
  Future<Uint8List> _buildInventoryPdf() async {
    final settings = await DatabaseHelper.instance.getSettings();
    final shopName = (settings['shop_name'] ?? 'ورشة الصيانة').toString().trim();
    final shopAddress = (settings['shop_address'] ?? '').toString().trim();

    final regularFont = await PdfGoogleFonts.cairoRegular();
    final boldFont = await PdfGoogleFonts.cairoBold();

    int modifiedCount = 0;
    int shortageUnits = 0;
    double shortageValue = 0.0;
    int surplusUnits = 0;
    double surplusValue = 0.0;

    final List<List<String>> tableRows = [];

    for (final p in _products) {
      final id = p['id'] as int;
      final sys = _toInt(p['stock_qty']);
      final act = _actualCounts[id] ?? sys;
      final diff = act - sys;
      final cost = _toDouble(p['cost_price']);
      final diffVal = diff * cost;

      if (diff != 0) {
        modifiedCount++;
        if (diff < 0) {
          shortageUnits += diff.abs();
          shortageValue += diff.abs() * cost;
        } else {
          surplusUnits += diff;
          surplusValue += diff * cost;
        }
      }

      String diffLabel = '0';
      if (diff > 0) diffLabel = '+$diff';
      if (diff < 0) diffLabel = '$diff';

      tableRows.add([
        diff == 0 ? '-' : '\$${diffVal.toStringAsFixed(2)}',
        diffLabel,
        '$act',
        '$sys',
        (p['name'] ?? '').toString(),
      ]);
    }

    final now = DateTime.now();
    final dateStr =
        '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')} - ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: regularFont,
          bold: boldFont,
        ),
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          // الترويسة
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
                      shopName.isEmpty ? 'ورشة الصيانة' : shopName,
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
                      'تقرير جرد المستودع',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#2DD4BF'),
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'التاريخ: $dateStr',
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

          // ملخص الجرد
          pw.Row(
            children: [
              _pdfSummaryBox(
                title: 'إجمالي الأصناف',
                value: '${_products.length}',
                sub: 'معدّل: $modifiedCount',
                color: PdfColor.fromHex('#0F766E'),
              ),
              pw.SizedBox(width: 8),
              _pdfSummaryBox(
                title: 'إجمالي العجز',
                value: '-$shortageUnits قطعة',
                sub: '\$${shortageValue.toStringAsFixed(2)}',
                color: PdfColor.fromHex('#DC2626'),
              ),
              pw.SizedBox(width: 8),
              _pdfSummaryBox(
                title: 'إجمالي الزيادة',
                value: '+$surplusUnits قطعة',
                sub: '\$${surplusValue.toStringAsFixed(2)}',
                color: PdfColor.fromHex('#059669'),
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // جدول الأصناف
          pw.TableHelper.fromTextArray(
            headers: const [
              'قيمة الفرق',
              'الفرق',
              'الفعلي',
              'المسجل',
              'اسم الصنف / القطعة',
            ],
            data: tableRows,
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#0F766E'),
            ),
            cellStyle: const pw.TextStyle(fontSize: 9.5),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {
              4: pw.Alignment.centerRight,
            },
            oddRowDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F8FAFC'),
            ),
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

  pw.Widget _pdfSummaryBox({
    required String title,
    required String value,
    required String sub,
    required PdfColor color,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: color, width: 1),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 9.5,
                color: PdfColor.fromHex('#475569'),
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: color,
              ),
            ),
            pw.Text(
              sub,
              style: pw.TextStyle(
                fontSize: 9.5,
                color: PdfColor.fromHex('#64748B'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _printReport() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _buildInventoryPdf();
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'تقرير_جرد_المستودع.pdf',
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

  Future<void> _shareReport() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await _buildInventoryPdf();
      final now = DateTime.now();
      final stamp =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'warehouse_inventory_$stamp.pdf',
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

  // ===================== مسح الباركود للوصول السريع =====================
  Future<void> _scanAndCount() async {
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
                  'وجّه الكاميرا نحو باركود الصنف للجرد',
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

    if (scanned == null || !mounted) return;

    final matched = _products.where(
      (p) => (p['barcode'] ?? '').toString().trim() == scanned!.trim(),
    );

    if (matched.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('لم يتم العثور على صنف بالباركود: $scanned'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }

    await _showEditActualQtyDialog(matched.first);
  }

  Future<void> _showEditActualQtyDialog(dynamic product) async {
    final id = product['id'] as int;
    final systemQty = _toInt(product['stock_qty']);
    final currentActual = _actualCounts[id] ?? systemQty;
    final ctrl = TextEditingController(text: currentActual.toString());

    final newQty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          product['name']?.toString() ?? 'تعديل الكمية الفعلية',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الكمية المسجلة في النظام: $systemQty',
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              onTap: () {
                ctrl.selection = TextSelection(
                  baseOffset: 0,
                  extentOffset: ctrl.text.length,
                );
              },
              decoration: InputDecoration(
                labelText: 'الكمية الفعلية بعد الجرد',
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
            onPressed: () {
              final val = int.tryParse(ctrl.text.trim());
              if (val != null && val >= 0) {
                Navigator.pop(ctx, val);
              }
            },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );

    if (newQty != null && mounted) {
      HapticFeedback.selectionClick();
      setState(() => _actualCounts[id] = newQty);
    }
  }

  // ===================== اعتماد وحفظ نتائج الجرد =====================
  Future<void> _applyInventoryChanges() async {
    final modified = _products.where((p) {
      final id = p['id'] as int;
      final sys = _toInt(p['stock_qty']);
      final act = _actualCounts[id] ?? sys;
      return act != sys;
    }).toList();

    if (modified.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد تعديلات لاعتمادها، جميع الكميات مطابقة'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.fact_check_rounded, color: Color(0xFF0F766E)),
            SizedBox(width: 8),
            Text(
              'اعتماد جرد المستودع',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'سيتم تحديث كميات ${modified.length} صنف في المستودع بناءً على الجرد الفعلي.\nهل تريد المتابعة؟',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('اعتماد وتحديث'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _saving = true);
    try {
      for (final p in modified) {
        final id = p['id'] as int;
        final newQty = _actualCounts[id] ?? _toInt(p['stock_qty']);
        await DatabaseHelper.instance.updateProduct(id, {'stock_qty': newQty});
      }
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم اعتماد الجرد وتحديث ${modified.length} صنف بنجاح'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF059669),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('حدث خطأ أثناء حفظ الجرد: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    int modifiedCount = 0;
    int shortageUnits = 0;
    double shortageValue = 0.0;
    int surplusUnits = 0;
    double surplusValue = 0.0;

    for (final p in _products) {
      final id = p['id'] as int;
      final sys = _toInt(p['stock_qty']);
      final act = _actualCounts[id] ?? sys;
      final diff = act - sys;
      final cost = _toDouble(p['cost_price']);
      if (diff != 0) {
        modifiedCount++;
        if (diff < 0) {
          shortageUnits += diff.abs();
          shortageValue += diff.abs() * cost;
        } else {
          surplusUnits += diff;
          surplusValue += diff * cost;
        }
      }
    }

    final filtered = _products.where((p) {
      final id = p['id'] as int;
      final sys = _toInt(p['stock_qty']);
      final act = _actualCounts[id] ?? sys;
      final diff = act - sys;

      if (_filter == 'فروقات' && diff == 0) return false;
      if (_filter == 'عجز' && diff >= 0) return false;
      if (_filter == 'زيادة' && diff <= 0) return false;

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final name = (p['name'] ?? '').toString().toLowerCase();
        final barcode = (p['barcode'] ?? '').toString().toLowerCase();
        if (!name.contains(q) && !barcode.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: const Text(
          'جرد المستودع السريع',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17.5),
        ),
        actions: [
          IconButton(
            onPressed: _exporting ? null : _printReport,
            icon: const Icon(Icons.print_rounded),
            tooltip: 'طباعة تقرير الجرد PDF',
          ),
          IconButton(
            onPressed: _exporting ? null : _shareReport,
            icon: const Icon(Icons.share_rounded),
            tooltip: 'مشاركة تقرير الجرد PDF',
          ),
          IconButton(
            onPressed: _scanAndCount,
            icon: const Icon(Icons.qr_code_scanner_rounded),
            tooltip: 'مسح باركود للجرد',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_exporting)
                  const LinearProgressIndicator(
                    color: Color(0xFF2DD4BF),
                    backgroundColor: Color(0xFF0F172A),
                  ),
                // بطاقة ملخص الجرد
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 12, 14, 10),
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
                      _summaryItem(
                        label: 'أصناف معدّلة',
                        value: '$modifiedCount',
                        sub: 'من ${_products.length}',
                        color: const Color(0xFF2DD4BF),
                      ),
                      Container(
                        width: 1,
                        height: 38,
                        color: Colors.white24,
                      ),
                      _summaryItem(
                        label: 'العجز',
                        value: '-$shortageUnits',
                        sub: '\$${shortageValue.toStringAsFixed(2)}',
                        color: const Color(0xFFF87171),
                      ),
                      Container(
                        width: 1,
                        height: 38,
                        color: Colors.white24,
                      ),
                      _summaryItem(
                        label: 'الزيادة',
                        value: '+$surplusUnits',
                        sub: '\$${surplusValue.toStringAsFixed(2)}',
                        color: const Color(0xFF34D399),
                      ),
                    ],
                  ),
                ),

                // شريط البحث + زر المسح
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) =>
                              setState(() => _searchQuery = v.trim()),
                          decoration: InputDecoration(
                            hintText: 'ابحث باسم الصنف أو الباركود...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: _scanAndCount,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFCCFBF1),
                          foregroundColor: const Color(0xFF0F766E),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_scanner_rounded,
                            size: 20),
                        label: const Text('مسح'),
                      ),
                    ],
                  ),
                ),

                // فلاتر الفروقات
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 6),
                    children: ['الكل', 'فروقات', 'عجز', 'زيادة'].map((f) {
                      final selected = _filter == f;
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(
                            f,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF334155),
                            ),
                          ),
                          selected: selected,
                          selectedColor: const Color(0xFF0F766E),
                          backgroundColor: Colors.white,
                          onSelected: (_) => setState(() => _filter = f),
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
                            'لا توجد أصناف مطابقة للفلتر الحالي',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        )
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final p = filtered[i];
                            final id = p['id'] as int;
                            final sys = _toInt(p['stock_qty']);
                            final act = _actualCounts[id] ?? sys;
                            final diff = act - sys;
                            final cost = _toDouble(p['cost_price']);
                            final diffVal = diff * cost;

                            Color badgeColor = const Color(0xFF64748B);
                            String badgeText = 'مطابق';
                            if (diff < 0) {
                              badgeColor = const Color(0xFFDC2626);
                              badgeText =
                                  'عجز $diff (\$${diffVal.abs().toStringAsFixed(2)})';
                            } else if (diff > 0) {
                              badgeColor = const Color(0xFF059669);
                              badgeText =
                                  'زيادة +$diff (\$${diffVal.toStringAsFixed(2)})';
                            }

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: diff == 0
                                      ? Colors.grey.shade200
                                      : badgeColor.withValues(alpha: 0.45),
                                  width: diff == 0 ? 1 : 1.4,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          p['name']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: badgeColor.withValues(
                                              alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          badgeText,
                                          style: TextStyle(
                                            color: badgeColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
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
                                        'المسجل: $sys  •  التكلفة: \$${cost.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          IconButton.filledTonal(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: act > 0
                                                ? () {
                                                    HapticFeedback
                                                        .selectionClick();
                                                    setState(() =>
                                                        _actualCounts[id] =
                                                            act - 1);
                                                  }
                                                : null,
                                            icon: const Icon(
                                                Icons.remove_rounded,
                                                size: 18),
                                          ),
                                          InkWell(
                                            onTap: () =>
                                                _showEditActualQtyDialog(p),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Container(
                                              constraints: const BoxConstraints(
                                                  minWidth: 44),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 6),
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 4),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF1F5F9),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '$act',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: Color(0xFF0F172A),
                                                ),
                                              ),
                                            ),
                                          ),
                                          IconButton.filledTonal(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () {
                                              HapticFeedback.selectionClick();
                                              setState(() =>
                                                  _actualCounts[id] = act + 1);
                                            },
                                            icon: const Icon(Icons.add_rounded,
                                                size: 18),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
      bottomSheet: _loading
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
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
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _applyInventoryChanges,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.fact_check_rounded),
                    label: Text(
                      _saving
                          ? 'جاري تحديث المستودع...'
                          : 'اعتماد الجرد وتحديث المستودع ($modifiedCount)',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _summaryItem({
    required String label,
    required String value,
    required String sub,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            sub,
            style: const TextStyle(color: Colors.white60, fontSize: 11),
          ),
        ],
      ),
    );
  }
}