import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import '../database_helper.dart';

class RepairSolutionsTab extends StatefulWidget {
  const RepairSolutionsTab({super.key});

  @override
  State<RepairSolutionsTab> createState() => _RepairSolutionsTabState();
}

class _RepairSolutionsTabState extends State<RepairSolutionsTab> {
  static const Color _emeraldDark = Color(0xFF0A2E27);
  static const Color _emeraldMid = Color(0xFF114238);
  static const Color _goldAccent = Color(0xFFC5A467);
  static const Color _goldSoft = Color(0xFFE7D3A3);
  static const Color _surfaceBg = Color(0xFFF6F8F7);
  static const Color _cardBorder = Color(0xFFE4EAE7);

  static const String _imgSeparator = '|||';

  final TextEditingController _searchCtrl = TextEditingController();
  List<dynamic> _solutions = [];
  bool _loading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadSolutions();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSolutions() async {
    try {
      final rows = await DatabaseHelper.instance.getAllRepairSolutions(
        query: _searchQuery,
      );
      if (!mounted) return;
      setState(() {
        _solutions = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  List<String> _parseImages(dynamic raw) {
    final str = (raw ?? '').toString().trim();
    if (str.isEmpty) return [];
    return str
        .split(_imgSeparator)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Future<String> _copyImageToAppStorage(String sourcePath) async {
    final dbPath = await DatabaseHelper.instance.getDatabaseFilePath();
    final imagesDir = Directory(p.join(p.dirname(dbPath), 'solution_images'));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final fileName = 'sol_${DateTime.now().microsecondsSinceEpoch}$ext';
    final destPath = p.join(imagesDir.path, fileName);
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  void _openImageViewer(String imagePath) {
    final file = File(imagePath);
    if (!file.existsSync()) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 5.0,
              child: Center(
                child: Image.file(file, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSolutionForm({Map<dynamic, dynamic>? existing}) async {
    final isEdit = existing != null;
    final brandCtrl = TextEditingController(
      text: isEdit ? (existing['brand'] ?? '').toString() : '',
    );
    final modelCtrl = TextEditingController(
      text: isEdit ? (existing['device_model'] ?? '').toString() : '',
    );
    final issueCtrl = TextEditingController(
      text: isEdit ? (existing['issue'] ?? '').toString() : '',
    );
    final solutionCtrl = TextEditingController(
      text: isEdit ? (existing['solution'] ?? '').toString() : '',
    );
    final List<String> imagePaths =
        isEdit ? _parseImages(existing['image_paths']) : [];

    HapticFeedback.lightImpact();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> pickImages() async {
            try {
              final files = await FilePicker.pickFiles(
                type: FileType.image,
              );
              if (files.isEmpty) return;
              for (final f in files) {
                final path = f.path;
                if (path != null && path.isNotEmpty) {
                  final savedPath = await _copyImageToAppStorage(path);
                  imagePaths.add(savedPath);
                }
              }
              setLocal(() {});
            } catch (_) {}
          }

          return Padding(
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
                    isEdit ? 'تعديل حل عطل' : 'إضافة عطل وحل جديد',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _emeraldDark,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: brandCtrl,
                          decoration: InputDecoration(
                            labelText: 'الشركة (مثل Samsung)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: modelCtrl,
                          decoration: InputDecoration(
                            labelText: 'الموديل *',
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
                    controller: issueCtrl,
                    decoration: InputDecoration(
                      labelText: 'وصف العطل *',
                      hintText: 'مثال: لا يشحن / فصل إضاءة / نقطة Test Point',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: solutionCtrl,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'الحل المكتشف وخطوات الإصلاح *',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: pickImages,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _emeraldMid,
                      side: const BorderSide(color: _emeraldMid),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      imagePaths.isEmpty
                          ? 'إرفاق صورة (مسارات بورد / توضيح)'
                          : 'إضافة صورة أخرى (${imagePaths.length} مرفقة)',
                    ),
                  ),
                  if (imagePaths.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 82,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: imagePaths.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final imgPath = imagePaths[idx];
                          final file = File(imgPath);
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
                                    imagePaths.removeAt(idx);
                                    setLocal(() {});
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
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _emeraldDark,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      if (modelCtrl.text.trim().isEmpty ||
                          issueCtrl.text.trim().isEmpty ||
                          solutionCtrl.text.trim().isEmpty) {
                        return;
                      }
                      Navigator.pop(ctx, true);
                    },
                    icon: const Icon(Icons.save_rounded),
                    label: Text(
                      isEdit ? 'حفظ التعديلات' : 'حفظ في بنك الأعطال',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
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

    if (saved == true) {
      final data = {
        'brand': brandCtrl.text.trim(),
        'device_model': modelCtrl.text.trim(),
        'issue': issueCtrl.text.trim(),
        'solution': solutionCtrl.text.trim(),
        'image_paths': imagePaths.join(_imgSeparator),
      };

      if (isEdit && existing['id'] is int) {
        await DatabaseHelper.instance.updateRepairSolution(
          existing['id'] as int,
          data,
        );
      } else {
        await DatabaseHelper.instance.insertRepairSolution({
          ...data,
          'created_at': DateTime.now().toString().substring(0, 16),
        });
      }
      HapticFeedback.mediumImpact();
      await _loadSolutions();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      brandCtrl.dispose();
      modelCtrl.dispose();
      issueCtrl.dispose();
      solutionCtrl.dispose();
    });
  }

  Future<void> _deleteSolution(Map<dynamic, dynamic> item) async {
    final id = item['id'];
    if (id is! int) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('حذف الحل'),
        content: Text(
          'هل تريد حذف حل العطل الخاص بجهاز "${item['device_model']}"؟',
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
    await DatabaseHelper.instance.deleteRepairSolution(id);
    HapticFeedback.mediumImpact();
    await _loadSolutions();
  }

  void _showSolutionDetails(Map<dynamic, dynamic> item) {
    final brand = (item['brand'] ?? '').toString().trim();
    final model = (item['device_model'] ?? '').toString().trim();
    final issue = (item['issue'] ?? '').toString().trim();
    final solution = (item['solution'] ?? '').toString().trim();
    final created = (item['created_at'] ?? '').toString().trim();
    final images = _parseImages(item['image_paths']);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          brand.isEmpty ? model : '$brand • $model',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _emeraldDark,
                          ),
                        ),
                        if (created.isNotEmpty)
                          Text(
                            created,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey.shade500,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, color: _emeraldMid),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openSolutionForm(existing: item);
                    },
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFDC2626),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _deleteSolution(item);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFDC2626).withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'العطل:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFB91C1C),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      issue,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _surfaceBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الحل وخطوات الإصلاح:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: _emeraldMid,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      solution,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
              ),
              if (images.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'الصور المرفقة (اضغط للتكبير):',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: _emeraldDark,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 110,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: images.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, idx) {
                      final file = File(images[idx]);
                      return GestureDetector(
                        onTap: () => _openImageViewer(images[idx]),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: file.existsSync()
                              ? Image.file(
                                  file,
                                  width: 110,
                                  height: 110,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  width: 110,
                                  height: 110,
                                  color: Colors.grey.shade200,
                                  child: const Icon(Icons.broken_image),
                                ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _surfaceBg,
      child: Column(
        children: [
          // الترويسة الزمردية المحمية بـ SafeArea
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_emeraldDark, _emeraldMid],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x240A2E27),
                  blurRadius: 14,
                  offset: Offset(0, 5),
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
                              Icons.lightbulb_outline_rounded,
                              color: _goldSoft,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'بنك الأعطال والحلول',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 17.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${_solutions.length} حل وملاحظة محفوظة',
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
                    Material(
                      color: _goldAccent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        onTap: () => _openSolutionForm(),
                        borderRadius: BorderRadius.circular(12),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                color: _emeraldDark,
                                size: 18,
                              ),
                              SizedBox(width: 3),
                              Text(
                                'حل جديد',
                                style: TextStyle(
                                  color: _emeraldDark,
                                  fontSize: 12.5,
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
              ),
            ),
          ),

          // شريط البحث الفوري
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) {
                setState(() => _searchQuery = v.trim());
                _loadSolutions();
              },
              decoration: InputDecoration(
                hintText: 'ابحث بالموديل، الشركة، العطل، أو الحل...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                          _loadSolutions();
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _cardBorder),
                ),
              ),
            ),
          ),

          // قائمة الحلول
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _solutions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_stories_outlined,
                                size: 54,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _searchQuery.isEmpty
                                    ? 'بنك الأعطال فارغ حالياً.\nاحفظ هنا حلولك المكتشفة وصور المسارات للرجوع إليها بثوانٍ.'
                                    : 'لا توجد نتائج مطابقة للبحث.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 13.5,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: _emeraldDark,
                        onRefresh: _loadSolutions,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                          itemCount: _solutions.length,
                          itemBuilder: (_, index) {
                            final item = _solutions[index] as Map;
                            final brand = (item['brand'] ?? '').toString().trim();
                            final model =
                                (item['device_model'] ?? '').toString().trim();
                            final issue = (item['issue'] ?? '').toString().trim();
                            final solution =
                                (item['solution'] ?? '').toString().trim();
                            final images = _parseImages(item['image_paths']);

                            return InkWell(
                              onTap: () => _showSolutionDetails(item),
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: _cardBorder),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _emeraldDark.withValues(alpha: 0.03),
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
                                          child: Row(
                                            children: [
                                              if (brand.isNotEmpty) ...[
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: _emeraldMid
                                                        .withValues(alpha: 0.10),
                                                    borderRadius:
                                                        BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    brand,
                                                    style: const TextStyle(
                                                      color: _emeraldMid,
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                              ],
                                              Flexible(
                                                child: Text(
                                                  model,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                    color: _emeraldDark,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (images.isNotEmpty)
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.photo_library_outlined,
                                                size: 15,
                                                color: _goldAccent,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                '${images.length}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: _goldAccent,
                                                ),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      issue,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFB91C1C),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      solution,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: Color(0xFF475569),
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}