import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import '../database_helper.dart';

void showAddRepairSheet(BuildContext context, VoidCallback onSaved) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => _AddRepairSheetContent(onSaved: onSaved),
  );
}

class _AddRepairSheetContent extends StatefulWidget {
  final VoidCallback onSaved;

  const _AddRepairSheetContent({required this.onSaved});

  @override
  State<_AddRepairSheetContent> createState() => _AddRepairSheetContentState();
}

class _AddRepairSheetContentState extends State<_AddRepairSheetContent> {
  static const String _imgSeparator = '|||';

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _issueCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _paidCtrl = TextEditingController();

  String _selectedBrand = 'Samsung';
  String _selectedCondition = 'يعمل';
  final Set<String> _selectedAccessories = {};
  final List<String> _imagePaths = [];
  String? _errorMsg;

  final Map<String, List<String>> _brandModels = const {
    'Samsung': [
      'A03', 'A04', 'A04s', 'A05', 'A05s', 'A06',
      'A12', 'A13', 'A14', 'A15', 'A16',
      'A22', 'A23', 'A24', 'A25',
      'A32', 'A33', 'A34', 'A35',
      'A51', 'A52', 'A52s', 'A53', 'A54', 'A55',
      'A71', 'A72', 'A73',
      'M12', 'M13', 'M14', 'M32', 'M33', 'M52',
      'S20 FE', 'S21', 'S21 Ultra', 'S22', 'S22 Ultra',
      'S23', 'S23 Ultra', 'S24', 'S24 Ultra',
      'Note 10', 'Note 10 Plus', 'Note 20', 'Note 20 Ultra',
    ],
    'Redmi': [
      '9A', '9C', '9T', '10', '10A', '10C', '12', '12C', '13', '13C', '14C',
      'A1', 'A2', 'A3',
      'Note 8', 'Note 8 Pro', 'Note 9', 'Note 9 Pro', 'Note 9S',
      'Note 10', 'Note 10 Pro', 'Note 10S',
      'Note 11', 'Note 11 Pro', 'Note 11S',
      'Note 12', 'Note 12 Pro', 'Note 12S',
      'Note 13', 'Note 13 Pro', 'Note 13 Pro+',
      'Note 14', 'Note 14 Pro',
    ],
    'Xiaomi': [
      'Mi 10T', 'Mi 11 Lite', '11T', '11T Pro',
      '12', '12 Lite', '12T', '12T Pro',
      '13', '13 Lite', '13T', '13T Pro',
      '14', '14T', '14 Ultra',
    ],
    'Poco': [
      'C40', 'C55', 'C65', 'C75',
      'M3', 'M4 Pro', 'M5', 'M5s', 'M6 Pro',
      'X3 NFC', 'X3 Pro', 'X4 Pro', 'X5', 'X5 Pro', 'X6', 'X6 Pro',
      'F3', 'F4', 'F5', 'F5 Pro', 'F6', 'F6 Pro',
    ],
    'iPhone': [
      '7', '7 Plus', '8', '8 Plus', 'X', 'XR', 'XS', 'XS Max',
      '11', '11 Pro', '11 Pro Max',
      '12', '12 Mini', '12 Pro', '12 Pro Max',
      '13', '13 Mini', '13 Pro', '13 Pro Max',
      '14', '14 Plus', '14 Pro', '14 Pro Max',
      '15', '15 Plus', '15 Pro', '15 Pro Max',
      '16', '16 Pro', '16 Pro Max',
    ],
    'Tecno': [
      'Spark 8C', 'Spark 9', 'Spark 10', 'Spark 10C', 'Spark 10 Pro',
      'Spark 20', 'Spark 20C', 'Spark 20 Pro', 'Spark Go 1', 'Spark Go 2024',
      'Pop 7', 'Pop 8', 'Pop 9',
      'Camon 19', 'Camon 20', 'Camon 20 Pro', 'Camon 30', 'Camon 30 Pro',
      'Pova 4', 'Pova 5', 'Pova 6',
    ],
    'Infinix': [
      'Smart 6', 'Smart 7', 'Smart 8', 'Smart 9',
      'Hot 11', 'Hot 12', 'Hot 20', 'Hot 30', 'Hot 30i', 'Hot 40', 'Hot 40i', 'Hot 40 Pro', 'Hot 50',
      'Note 12', 'Note 30', 'Note 30 Pro', 'Note 40', 'Note 40 Pro',
      'Zero 30', 'GT 20 Pro',
    ],
    'Huawei': [
      'Y6p', 'Y7a', 'Y7p', 'Y7 Prime', 'Y9 Prime', 'Y9a', 'Y9s',
      'Nova 7i', 'Nova 8i', 'Nova 9', 'Nova 9 SE', 'Nova 10', 'Nova 11', 'Nova 11i', 'Nova 12i',
      'P30 Lite', 'P30 Pro', 'P40 Lite', 'Mate 20 Pro',
    ],
    'Honor': [
      'X5 Plus', 'X6', 'X6a', 'X6b', 'X7', 'X7a', 'X7b', 'X8', 'X8a', 'X8b', 'X9a', 'X9b',
      '70', '90', '90 Lite', '200 Lite', '200 Pro',
    ],
    'Oppo': [
      'A16', 'A17', 'A18', 'A38', 'A54', 'A57', 'A58', 'A60', 'A76', 'A77', 'A78', 'A96', 'A98',
      'Reno 7', 'Reno 8', 'Reno 10', 'Reno 11', 'Reno 11 F', 'Reno 12',
    ],
    'Realme': [
      'C21Y', 'C25Y', 'C30', 'C33', 'C35', 'C51', 'C53', 'C55', 'C61', 'C63', 'C67',
      'Note 50', '9i', '10', '11', '11 Pro', '12', '12 Pro',
    ],
    'Vivo': [
      'Y02', 'Y03', 'Y16', 'Y17s', 'Y21', 'Y22', 'Y27', 'Y28', 'Y35', 'Y36',
      'V25', 'V27', 'V29', 'V30',
    ],
    'Nokia': ['C10', 'C20', 'C21', 'C21 Plus', 'C31', 'C32', 'G10', 'G20', 'G21', 'G22'],
    'أخرى': [],
  };

  final List<String> _accessoriesList = const [
    'شريحة SIM',
    'كرت ذاكرة',
    'كفر / جراب',
    'شاحن',
    'بطارية',
    'قلم',
  ];

  final List<String> _conditionsList = const [
    'يعمل',
    'طافي (لا يعمل)',
    'شاشة مكسورة',
    'ساقط بالماء',
    'مقفل برمز',
  ];

  final List<String> _quickIssues = const [
    'تبديل شاشة',
    'بطارية',
    'منفذ شحن',
    'سوفتوير',
    'مايك / سماعة',
    'فاصل باور',
  ];

  double get _costVal => double.tryParse(_costCtrl.text.trim()) ?? 0.0;
  double get _priceVal => double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
  double get _paidVal => double.tryParse(_paidCtrl.text.trim()) ?? 0.0;

  double get _remainingDebt {
    final diff = _priceVal - _paidVal;
    return diff > 0 ? diff : 0.0;
  }

  double get _expectedProfit => _priceVal > 0 ? (_priceVal - _costVal) : 0.0;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _modelCtrl.dispose();
    _issueCtrl.dispose();
    _notesCtrl.dispose();
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _paidCtrl.dispose();
    super.dispose();
  }

  Future<String> _copyImageToAppStorage(String sourcePath) async {
    final dbPath = await DatabaseHelper.instance.getDatabaseFilePath();
    final imagesDir = Directory(p.join(p.dirname(dbPath), 'repair_images'));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final fileName = 'rep_${DateTime.now().microsecondsSinceEpoch}$ext';
    final destPath = p.join(imagesDir.path, fileName);
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  Future<void> _pickImages() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.image,
      );
      if (result.isEmpty) return;

      for (final f in result) {
        final path = f.path;
        if (path != null && path.isNotEmpty) {
          final savedPath = await _copyImageToAppStorage(path);
          _imagePaths.add(savedPath);
        }
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  void _openModelPicker() {
    HapticFeedback.selectionClick();
    final models = _brandModels[_selectedBrand] ?? [];
    final searchCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final filtered = query.isEmpty
                ? models
                : models.where((m) => m.toLowerCase().contains(query)).toList();

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 12,
                top: 14,
                left: 16,
                right: 16,
              ),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.65,
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    Text(
                      'اختر موديل $_selectedBrand',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: searchCtrl,
                      autofocus: false,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن الموديل أو اكتبه هنا...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  searchCtrl.clear();
                                  setSheetState(() {});
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    if (searchCtrl.text.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            setState(() {
                              _modelCtrl.text = searchCtrl.text.trim();
                              _errorMsg = null;
                            });
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.check),
                          label: Text('استخدام "${searchCtrl.text.trim()}"'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'لا يوجد موديل مطابق، يمكنك الضغط على الزر أعلاه لاعتماد ما كتبته.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final m = filtered[i];
                                return ListTile(
                                  leading: const Icon(
                                    Icons.smartphone_rounded,
                                    color: Color(0xFF0F766E),
                                  ),
                                  title: Text(
                                    '$_selectedBrand $m',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    setState(() {
                                      _modelCtrl.text = m;
                                      _errorMsg = null;
                                    });
                                    Navigator.pop(ctx);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _saveTicket() async {
    if (_nameCtrl.text.trim().isEmpty) {
      HapticFeedback.vibrate();
      setState(() => _errorMsg = 'يرجى إدخال اسم الزبون أولاً');
      return;
    }
    if (_modelCtrl.text.trim().isEmpty) {
      HapticFeedback.vibrate();
      setState(() => _errorMsg = 'يرجى اختيار أو كتابة موديل الجهاز');
      return;
    }

    setState(() => _errorMsg = null);

    final fullDeviceName = _selectedBrand == 'أخرى'
        ? _modelCtrl.text.trim()
        : '$_selectedBrand ${_modelCtrl.text.trim()}';

    final cost = _costVal < 0 ? 0.0 : _costVal;
    final price = _priceVal < 0 ? 0.0 : _priceVal;
    final safePaid = (price > 0 && _paidVal > price)
        ? price
        : (_paidVal < 0 ? 0.0 : _paidVal);

    try {
      await DatabaseHelper.instance.insertRepair({
        'customer_name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'brand': _selectedBrand,
        'device_model': fullDeviceName,
        'accessories': _selectedAccessories.join('، '),
        'device_condition': _selectedCondition,
        'issue': _issueCtrl.text.trim(),
        'notes': _notesCtrl.text.trim(),
        'image_paths': _imagePaths.join(_imgSeparator),
        'cost': cost,
        'price': price,
        'paid_amount': safePaid,
        'status': 'قيد الفحص',
        'created_at': DateTime.now().toString().substring(0, 16),
      });

      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context);
      widget.onSaved();
    } catch (e) {
      HapticFeedback.vibrate();
      setState(() => _errorMsg = 'حدث خطأ أثناء الحفظ: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final paymentStatus = DatabaseHelper.getPaymentStatus(_priceVal, _paidVal);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
              const Text(
                'تذكرة استقبال جديدة',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _nameCtrl,
                      onChanged: (_) {
                        if (_errorMsg != null) setState(() => _errorMsg = null);
                      },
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
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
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
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedBrand,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'الشركة *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                      ),
                      items: _brandModels.keys.map((brand) {
                        return DropdownMenuItem(
                          value: brand,
                          child: Text(
                            brand,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedBrand = value;
                          _modelCtrl.clear();
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 5,
                    child: TextField(
                      controller: _modelCtrl,
                      readOnly: true,
                      onTap: _openModelPicker,
                      decoration: InputDecoration(
                        labelText: 'الموديل *',
                        hintText: 'اضغط لاختيار الموديل',
                        prefixIcon: const Icon(Icons.smartphone, size: 20),
                        suffixIcon: const Icon(Icons.arrow_drop_down),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              const Text(
                'حالة الجوال عند الاستلام:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: _conditionsList.map((cond) {
                  final selected = _selectedCondition == cond;
                  return ChoiceChip(
                    label: Text(cond, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    selectedColor: const Color(0xFFCCFBF1),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedCondition = cond);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),

              const Text(
                'الملحقات المستلمة (اختياري):',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: _accessoriesList.map((acc) {
                  final selected = _selectedAccessories.contains(acc);
                  return FilterChip(
                    label: Text(acc, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    selectedColor: const Color(0xFFE0F2FE),
                    onSelected: (val) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        if (val) {
                          _selectedAccessories.add(acc);
                        } else {
                          _selectedAccessories.remove(acc);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickIssues.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, index) {
                    final issue = _quickIssues[index];
                    return ActionChip(
                      label: Text(issue, style: const TextStyle(fontSize: 12)),
                      backgroundColor: const Color(0xFFCCFBF1),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        _issueCtrl.text = issue;
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _issueCtrl,
                decoration: InputDecoration(
                  labelText: 'العطل المطلوب إصلاحه',
                  prefixIcon: const Icon(Icons.build_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // حقل الملاحظات الإضافية
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'ملاحظات إضافية (اختياري)',
                  hintText: 'مثل: خدوش في الشاشة، كلمة سر الجهاز، تنبيه مهم...',
                  alignLabelWithHint: true,
                  prefixIcon: const Icon(Icons.note_alt_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // زر إدراج صورة للجهاز ومعاينة الصور المرفقة
              OutlinedButton.icon(
                onPressed: _pickImages,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F766E),
                  side: const BorderSide(color: Color(0xFF0F766E)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(
                  _imagePaths.isEmpty
                      ? 'إدراج صورة للجهاز (اختياري)'
                      : 'إضافة صورة أخرى (${_imagePaths.length} مرفقة)',
                ),
              ),
              if (_imagePaths.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 82,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _imagePaths.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final file = File(_imagePaths[idx]);
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: file.existsSync()
                                ? Image.file(
                                    file,
                                    width: 82,
                                    height: 82,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    width: 82,
                                    height: 82,
                                    color: Colors.grey.shade200,
                                    child: const Icon(Icons.broken_image),
                                  ),
                          ),
                          Positioned(
                            top: 2,
                            left: 2,
                            child: GestureDetector(
                              onTap: () {
                                setState(() => _imagePaths.removeAt(idx));
                              },
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _costCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'التكلفة علينا \$',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'السعر للزبون \$',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _paidCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'المدفوع \$',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (_priceVal > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'نوع الدفع: $paymentStatus',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'صافي الربح: \$${_expectedProfit.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: _expectedProfit >= 0
                              ? const Color(0xFF0F766E)
                              : const Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_remainingDebt > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'المتبقي على الزبون (يُسجّل كدين):',
                        style: TextStyle(
                          color: Color(0xFFB91C1C),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '\$${_remainingDebt.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Color(0xFFB91C1C),
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_errorMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: Text(
                    _errorMsg!,
                    style: const TextStyle(
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              const SizedBox(height: 16),

              FilledButton.icon(
                onPressed: _saveTicket,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('حفظ التذكرة', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}