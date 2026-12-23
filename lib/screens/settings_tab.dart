import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import '../database_helper.dart';
import '../services/google_drive_service.dart';
import '../services/update_service.dart';

class SettingsTab extends StatefulWidget {
  final VoidCallback onSettingsChanged;

  const SettingsTab({
    super.key,
    required this.onSettingsChanged,
  });

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final _shopNameCtrl = TextEditingController();
  final _shopTaglineCtrl = TextEditingController();
  final _shopAddressCtrl = TextEditingController();
  final _printInstructionsCtrl = TextEditingController();
  final _sypRateCtrl = TextEditingController();
  final _appPinCtrl = TextEditingController();
  final _inProgressAlertDaysCtrl = TextEditingController();
  final _readyAlertDaysCtrl = TextEditingController();

  final LocalAuthentication _localAuth = LocalAuthentication();

  bool _loading = true;
  bool _saving = false;
  bool _backingUp = false;
  bool _restoring = false;

  // حالة جوجل درايف
  bool _driveConnecting = false;
  bool _driveBackingUp = false;
  bool _driveRestoring = false;
  String? _driveEmail;
  String _lastDriveBackupAt = 'لم يتم النسخ على درايف بعد';

  // حالة التحديثات
  bool _checkingUpdate = false;
  String _appVersion = '...';

  bool _appLockEnabled = false;
  bool _showConvertedCurrencies = true;
  bool _shelfAlertsEnabled = true;
  String _defaultCurrency = 'USD';
  String _lastBackupAt = 'لم يتم النسخ بعد';
  String _dbSizeLabel = 'غير متاح';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _shopNameCtrl.dispose();
    _shopTaglineCtrl.dispose();
    _shopAddressCtrl.dispose();
    _printInstructionsCtrl.dispose();
    _sypRateCtrl.dispose();
    _appPinCtrl.dispose();
    _inProgressAlertDaysCtrl.dispose();
    _readyAlertDaysCtrl.dispose();
    super.dispose();
  }

  void _selectAllOnTap(TextEditingController ctrl) {
    if (ctrl.text.isNotEmpty) {
      ctrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: ctrl.text.length,
      );
    }
  }

  String _formatNow() {
    final now = DateTime.now();
    return '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')} - ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _refreshDbInfo() async {
    try {
      final dbPath = await DatabaseHelper.instance.getDatabaseFilePath();
      final f = File(dbPath);
      if (await f.exists()) {
        final bytes = await f.length();
        final kb = bytes / 1024.0;
        final sizeText = kb >= 1024
            ? '${(kb / 1024.0).toStringAsFixed(2)} MB'
            : '${kb.toStringAsFixed(1)} KB';
        if (mounted) {
          setState(() => _dbSizeLabel = sizeText);
        }
      }
    } catch (_) {}
  }

  Future<void> _loadSettings() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final s = await DatabaseHelper.instance.getSettings();
    await _refreshDbInfo();

    final version = await UpdateService.instance.getCurrentVersion();

    // التحقق من حالة تسجيل الدخول في جوجل درايف
    var user = GoogleDriveService.instance.currentUser;
    user ??= await GoogleDriveService.instance.signInSilently();

    if (!mounted) return;

    final currency = (s['default_currency'] ?? 'USD').trim().toUpperCase();
    final lastLocal = (s['last_backup_at'] ?? '').trim();
    final lastDrive = (s['last_drive_backup_at'] ?? '').trim();

    setState(() {
      _shopNameCtrl.text = s['shop_name'] ?? '';
      _shopTaglineCtrl.text = s['shop_tagline'] ?? '';
      _shopAddressCtrl.text = s['shop_address'] ?? '';
      _printInstructionsCtrl.text = s['print_instructions'] ?? '';
      _sypRateCtrl.text = s['syp_rate'] ?? '150';
      _appPinCtrl.text = s['app_pin'] ?? '1234';
      _appLockEnabled = (s['app_lock_enabled'] ?? '0') == '1';
      _showConvertedCurrencies =
          (s['show_converted_currencies'] ?? '1') == '1';
      _shelfAlertsEnabled = (s['shelf_alerts_enabled'] ?? '1') == '1';
      _inProgressAlertDaysCtrl.text = s['in_progress_alert_days'] ?? '3';
      _readyAlertDaysCtrl.text = s['ready_alert_days'] ?? '15';
      _defaultCurrency =
          ['USD', 'SYP'].contains(currency) ? currency : 'USD';

      _lastBackupAt = lastLocal.isEmpty ? 'لم يتم النسخ بعد' : lastLocal;
      _lastDriveBackupAt =
          lastDrive.isEmpty ? 'لم يتم النسخ على درايف بعد' : lastDrive;
      _driveEmail = user?.email;
      _appVersion = version;
      _loading = false;
    });
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    HapticFeedback.lightImpact();

    try {
      final update = await UpdateService.instance.checkForUpdate();
      if (!mounted) return;

      if (update == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('أنت تستخدم أحدث إصدار حالياً ($_appVersion)'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF0F766E),
          ),
        );
        return;
      }

      final shouldDownload = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.system_update_rounded, color: Color(0xFF0284C7)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تحديث جديد متوفر (${update.version})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'الإصدار الحالي: $_appVersion\nالإصدار الجديد: ${update.version}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'الجديد في هذا الإصدار:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  update.releaseNotes,
                  style: const TextStyle(fontSize: 13, height: 1.5),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لاحقاً'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('تحميل وتثبيت'),
            ),
          ],
        ),
      );

      if (shouldDownload == true && mounted) {
        await UpdateService.instance.downloadAndInstall(context, update);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تعذر التحقق من التحديثات. تأكد من الاتصال بالإنترنت أو من وجود إصدار منشور على GitHub.',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _connectGoogleDrive() async {
    if (_driveConnecting) return;
    setState(() => _driveConnecting = true);
    HapticFeedback.lightImpact();

    final account = await GoogleDriveService.instance.signIn();
    if (!mounted) return;

    setState(() {
      _driveEmail = account?.email;
      _driveConnecting = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          account != null
              ? 'تم ربط الحساب بنجاح: ${account.email}'
              : 'لم يتم إكمال تسجيل الدخول بحساب جوجل',
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: account != null
            ? const Color(0xFF059669)
            : const Color(0xFFDC2626),
      ),
    );
  }

  Future<void> _disconnectGoogleDrive() async {
    if (_driveConnecting) return;
    setState(() => _driveConnecting = true);
    HapticFeedback.lightImpact();

    await GoogleDriveService.instance.signOut();
    if (!mounted) return;

    setState(() {
      _driveEmail = null;
      _driveConnecting = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم فصل حساب جوجل درايف'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF475569),
      ),
    );
  }

  Future<void> _backupToDriveNow() async {
    if (_driveBackingUp) return;
    setState(() => _driveBackingUp = true);
    HapticFeedback.lightImpact();

    final ok = await GoogleDriveService.instance.backupDatabase(silent: false);
    if (!mounted) return;

    if (ok) {
      final displayTime = _formatNow();
      await DatabaseHelper.instance
          .setSetting('last_drive_backup_at', displayTime);
      HapticFeedback.mediumImpact();
      if (mounted) {
        setState(() => _lastDriveBackupAt = displayTime);
      }
    }

    if (!mounted) return;
    setState(() => _driveBackingUp = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'تم رفع واستبدال النسخة الاحتياطية على Google Drive بنجاح'
              : 'فشل الرفع إلى Google Drive، تأكد من الاتصال بالإنترنت وإعدادات الحساب',
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            ok ? const Color(0xFF059669) : const Color(0xFFDC2626),
      ),
    );
  }

  Future<void> _restoreFromDrive() async {
    if (_driveRestoring) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.cloud_download_rounded, color: Color(0xFF0F766E)),
            SizedBox(width: 8),
            Text(
              'استعادة من Google Drive',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text(
          'سيتم استبدال جميع البيانات الحالية بآخر نسخة محفوظة على حسابك في Google Drive.\nهل تريد المتابعة؟',
          style: TextStyle(fontSize: 14, height: 1.5),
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة الآن'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _driveRestoring = true);
    final ok = await GoogleDriveService.instance.restoreDatabase();
    if (!mounted) return;

    if (ok) {
      HapticFeedback.heavyImpact();
      await _loadSettings();
      if (!mounted) return;
      widget.onSettingsChanged();
    }

    setState(() => _driveRestoring = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'تمت استعادة البيانات من Google Drive بنجاح!'
              : 'لم يتم العثور على نسخة احتياطية على Google Drive أو تعذر التحميل',
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            ok ? const Color(0xFF059669) : const Color(0xFFDC2626),
      ),
    );
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);

    final pinClean = _appPinCtrl.text.trim();
    final safePin = pinClean.length >= 4 ? pinClean : '1234';
    final inProgDays =
        (int.tryParse(_inProgressAlertDaysCtrl.text.trim()) ?? 3).clamp(1, 365);
    final readyDays =
        (int.tryParse(_readyAlertDaysCtrl.text.trim()) ?? 15).clamp(1, 365);

    await DatabaseHelper.instance
        .setSetting('shop_name', _shopNameCtrl.text.trim());
    await DatabaseHelper.instance
        .setSetting('shop_tagline', _shopTaglineCtrl.text.trim());
    await DatabaseHelper.instance
        .setSetting('shop_address', _shopAddressCtrl.text.trim());
    await DatabaseHelper.instance.setSetting(
        'print_instructions', _printInstructionsCtrl.text.trim());
    await DatabaseHelper.instance.setSetting(
      'syp_rate',
      (double.tryParse(_sypRateCtrl.text.trim()) ?? 150.0).toString(),
    );
    await DatabaseHelper.instance.setSetting(
      'app_lock_enabled',
      _appLockEnabled ? '1' : '0',
    );
    await DatabaseHelper.instance.setSetting('app_pin', safePin);
    await DatabaseHelper.instance
        .setSetting('default_currency', _defaultCurrency);
    await DatabaseHelper.instance.setSetting(
      'show_converted_currencies',
      _showConvertedCurrencies ? '1' : '0',
    );
    await DatabaseHelper.instance.setSetting(
      'shelf_alerts_enabled',
      _shelfAlertsEnabled ? '1' : '0',
    );
    await DatabaseHelper.instance.setSetting(
      'in_progress_alert_days',
      inProgDays.toString(),
    );
    await DatabaseHelper.instance.setSetting(
      'ready_alert_days',
      readyDays.toString(),
    );

    HapticFeedback.mediumImpact();

    if (!mounted) return;
    setState(() {
      _appPinCtrl.text = safePin;
      _inProgressAlertDaysCtrl.text = inProgDays.toString();
      _readyAlertDaysCtrl.text = readyDays.toString();
      _saving = false;
    });
    widget.onSettingsChanged();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم حفظ جميع الإعدادات بنجاح'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF0F766E),
      ),
    );
  }

  Future<void> _createAndShareBackup() async {
    if (_backingUp) return;
    setState(() => _backingUp = true);

    try {
      final dbPath = await DatabaseHelper.instance.getDatabaseFilePath();
      final dbFile = File(dbPath);

      if (!await dbFile.exists()) {
        throw Exception('ملف قاعدة البيانات غير موجود');
      }

      final now = DateTime.now();
      final stamp =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
      final displayTime = _formatNow();

      final backupFileName = 'repair_shop_backup_$stamp.db';
      final backupPath = p.join(dbFile.parent.path, backupFileName);
      await dbFile.copy(backupPath);

      await DatabaseHelper.instance.setSetting('last_backup_at', displayTime);
      await _refreshDbInfo();
      if (mounted) {
        setState(() => _lastBackupAt = displayTime);
      }

      HapticFeedback.mediumImpact();

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(backupPath)],
          subject: 'نسخة احتياطية - ${_shopNameCtrl.text.trim()}',
          text: 'نسخة احتياطية لقاعدة بيانات الورشة بتاريخ $displayTime',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل إنشاء النسخة الاحتياطية: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_restoring) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.restore_rounded, color: Color(0xFF0F766E)),
            SizedBox(width: 8),
            Text(
              'استعادة نسخة احتياطية',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text(
          'سيتم استبدال جميع البيانات الحالية بالنسخة الاحتياطية التي ستختارها (ملف .db).\nهل تريد المتابعة؟',
          style: TextStyle(fontSize: 14, height: 1.5),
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('اختيار الملف'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _restoring = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.any,
      );

      if (files.isEmpty || files.single.path == null) {
        if (mounted) setState(() => _restoring = false);
        return;
      }

      final pickedPath = files.single.path!;
      if (!pickedPath.toLowerCase().endsWith('.db')) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('يرجى اختيار ملف نسخة احتياطية صحيح بامتداد .db'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFFDC2626),
          ),
        );
        setState(() => _restoring = false);
        return;
      }

      final db = await DatabaseHelper.instance.database;
      await db.close();

      final dbPath = await DatabaseHelper.instance.getDatabaseFilePath();
      await File(pickedPath).copy(dbPath);

      HapticFeedback.heavyImpact();
      await _loadSettings();
      if (!mounted) return;
      widget.onSettingsChanged();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تمت استعادة النسخة الاحتياطية بنجاح!'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFF059669),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل استعادة النسخة: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  Future<void> _promptFactoryReset() async {
    HapticFeedback.mediumImpact();

    try {
      final isSupported = await _localAuth.isDeviceSupported();
      if (isSupported) {
        final authenticated = await _localAuth.authenticate(
          localizedReason:
              'تحقق بالبصمة أو قفل الهاتف للمتابعة إلى إعادة ضبط المصنع',
        );
        if (!authenticated || !mounted) return;
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر التحقق من قفل الهاتف (${e.code})'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر التحقق من الهوية، حاول مرة أخرى'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    if (!mounted) return;

    final finalConfirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text(
              'تأكيد نهائي قبل الحذف',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
                color: Color(0xFFDC2626),
              ),
            ),
          ],
        ),
        content: const Text(
          'هل أنت متأكد تماماً من إعادة ضبط المصنع؟\n\nسيتم مسح جميع الأجهزة، المبيعات، الديون، والمصاريف نهائياً واستعادة الإعدادات الأصلية للتطبيق.',
          style: TextStyle(fontSize: 14, height: 1.55),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            label: const Text('نعم، احذف وأعد الضبط'),
          ),
        ],
      ),
    );

    if (finalConfirm != true || !mounted) return;

    try {
      await DatabaseHelper.instance.factoryResetDatabase();
      HapticFeedback.heavyImpact();

      await _loadSettings();
      if (!mounted) return;
      widget.onSettingsChanged();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل إعادة ضبط المصنع: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF059669)),
            SizedBox(width: 8),
            Text(
              'تمت إعادة ضبط المصنع',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ],
        ),
        content: const Text(
          'تم مسح جميع السجلات بنجاح وإعادة التطبيق إلى حالته الأصلية النظيفة.',
          style: TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('تم'),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
    Color accentColor = const Color(0xFF0F766E),
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final isDriveLinked = _driveEmail != null && _driveEmail!.isNotEmpty;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
      children: [
        // 0. بطاقة تحديث التطبيق عبر GitHub Releases
        _sectionCard(
          title: 'تحديث التطبيق',
          icon: Icons.system_update_rounded,
          accentColor: const Color(0xFF0284C7),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'الإصدار الحالي المثبت:',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'v$_appVersion',
                    style: const TextStyle(
                      color: Color(0xFF0369A1),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _checkingUpdate ? null : _checkForUpdates,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _checkingUpdate
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded, size: 20),
              label: Text(
                _checkingUpdate
                    ? 'جاري التحقق من وجود تحديثات...'
                    : 'التحقق من وجود تحديثات',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),

        // 1. بطاقة النسخ الاحتياطي التلقائي عبر Google Drive
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0A1F28), Color(0xFF1E3A5F)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A1F28).withValues(alpha: 0.22),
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
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(Icons.add_to_drive_rounded,
                            color: Color(0xFF38BDF8), size: 23),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'النسخ السحابي (Google Drive)',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDriveLinked
                          ? const Color(0xFF10B981).withValues(alpha: 0.22)
                          : Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isDriveLinked ? 'متصل' : 'غير متصل',
                      style: TextStyle(
                        color: isDriveLinked
                            ? const Color(0xFF34D399)
                            : Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (!isDriveLinked) ...[
                const Text(
                  'اربط حسابك في جوجل ليتم رفع واستبدال النسخة الاحتياطية تلقائياً عند كل خروج من التطبيق.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _driveConnecting ? null : _connectGoogleDrive,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.login_rounded, size: 19),
                  label: Text(
                    _driveConnecting
                        ? 'جاري ربط الحساب...'
                        : 'تسجيل الدخول بحساب Google',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ] else ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.account_circle_rounded,
                              color: Color(0xFF38BDF8), size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _driveEmail!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: _driveConnecting
                                ? null
                                : _disconnectGoogleDrive,
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              child: Text(
                                'فصل',
                                style: TextStyle(
                                  color: Color(0xFFFCA5A5),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'آخر رفع على درايف:',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                          Flexible(
                            child: Text(
                              _lastDriveBackupAt,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF7DD3FC),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '✓ النسخ التلقائي مفعّل (يستبدل النسخة عند كل خروج)',
                        style: TextStyle(
                          color: Color(0xFF34D399),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            _driveBackingUp ? null : _backupToDriveNow,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                        label: Text(
                          _driveBackingUp ? 'جاري الرفع...' : 'رفع نسخة الآن',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            _driveRestoring ? null : _restoreFromDrive,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.35)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon:
                            const Icon(Icons.cloud_download_rounded, size: 18),
                        label: Text(
                          _driveRestoring
                              ? 'جاري الاستعادة...'
                              : 'استعادة من درايف',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        // 2. بطاقة النسخ الاحتياطي المحلي والمشاركة
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF134E4A)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.2),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(Icons.cloud_done_rounded,
                            color: Color(0xFF2DD4BF), size: 22),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'النسخ الاحتياطي المحلي (ملف .db)',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _dbSizeLabel,
                      style: const TextStyle(
                        color: Color(0xFF99F6E4),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'آخر نسخة محلية:',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                    Flexible(
                      child: Text(
                        _lastBackupAt,
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF2DD4BF),
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _backingUp ? null : _createAndShareBackup,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.backup_rounded, size: 18),
                      label: Text(
                        _backingUp ? 'جاري النسخ...' : 'نسخ ومشاركة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _restoring ? null : _restoreBackup,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.35)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.restore_rounded, size: 18),
                      label: Text(
                        _restoring ? 'جاري الاستعادة...' : 'استعادة ملف',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // بيانات الورشة والفواتير
        _sectionCard(
          title: 'بيانات الورشة والفواتير',
          icon: Icons.storefront_rounded,
          children: [
            TextField(
              controller: _shopNameCtrl,
              onTap: () => _selectAllOnTap(_shopNameCtrl),
              decoration: InputDecoration(
                labelText: 'اسم الورشة',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _shopTaglineCtrl,
              onTap: () => _selectAllOnTap(_shopTaglineCtrl),
              decoration: InputDecoration(
                labelText: 'الوصف المختصر',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _shopAddressCtrl,
              onTap: () => _selectAllOnTap(_shopAddressCtrl),
              decoration: InputDecoration(
                labelText: 'العنوان',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _printInstructionsCtrl,
              onTap: () => _selectAllOnTap(_printInstructionsCtrl),
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'ملاحظات أسفل السند المطبوع',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),

        // أسعار الصرف وتفضيلات العملة
        _sectionCard(
          title: 'سعر الصرف مقابل الدولار (\$1)',
          icon: Icons.currency_exchange_rounded,
          children: [
            TextField(
              controller: _sypRateCtrl,
              onTap: () => _selectAllOnTap(_sypRateCtrl),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'الليرة السورية (SYP)',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'العملة الافتراضية:',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ['USD', 'SYP'].map((cur) {
                final sel = _defaultCurrency == cur;
                return ChoiceChip(
                  label: Text(
                    cur,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: sel ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                  selected: sel,
                  selectedColor: const Color(0xFF0F766E),
                  backgroundColor: const Color(0xFFF8FAFC),
                  onSelected: (_) => setState(() => _defaultCurrency = cur),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: const Color(0xFF0F766E),
              title: const Text(
                'إظهار التحويل بالليرة السورية (SYP)',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              value: _showConvertedCurrencies,
              onChanged: (v) => setState(() => _showConvertedCurrencies = v),
            ),
          ],
        ),

        // تنبيهات الأجهزة المتأخرة على الرف
        _sectionCard(
          title: 'تنبيهات الأجهزة على الرف',
          icon: Icons.notifications_active_outlined,
          accentColor: const Color(0xFFD97706),
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: const Color(0xFFD97706),
              title: const Text(
                'تفعيل تنبيهات الأجهزة المتأخرة',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'إظهار شارة تنبيه على الأجهزة التي تجاوزت المدة المحددة في الورشة',
                style: TextStyle(fontSize: 11.5),
              ),
              value: _shelfAlertsEnabled,
              onChanged: (v) => setState(() => _shelfAlertsEnabled = v),
            ),
            if (_shelfAlertsEnabled) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inProgressAlertDaysCtrl,
                      onTap: () => _selectAllOnTap(_inProgressAlertDaysCtrl),
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        labelText: 'قيد الصيانة (أيام)',
                        hintText: '3',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _readyAlertDaysCtrl,
                      onTap: () => _selectAllOnTap(_readyAlertDaysCtrl),
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        labelText: 'جاهز للتسليم (أيام)',
                        hintText: '15',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),

        // الأمان وقفل التطبيق
        _sectionCard(
          title: 'الأمان وقفل التطبيق',
          icon: Icons.security_rounded,
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: const Color(0xFF0F766E),
              title: const Text(
                'تفعيل قفل التطبيق عند الفتح',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'استخدام البصمة أو قفل الهاتف أو رمز PIN',
                style: TextStyle(fontSize: 11.5),
              ),
              value: _appLockEnabled,
              onChanged: (v) => setState(() => _appLockEnabled = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _appPinCtrl,
              onTap: () => _selectAllOnTap(_appPinCtrl),
              keyboardType: TextInputType.number,
              maxLength: 8,
              decoration: InputDecoration(
                labelText: 'رمز الدخول الاحتياطي (PIN)',
                counterText: '',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),

        FilledButton.icon(
          onPressed: _saving ? null : _saveSettings,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF0F766E),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.save_rounded),
          label: Text(
            _saving ? 'جاري الحفظ...' : 'حفظ جميع الإعدادات',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 18),

        // إعادة ضبط المصنع
        _sectionCard(
          title: 'منطقة الخطر — إعادة ضبط المصنع',
          icon: Icons.restart_alt_rounded,
          accentColor: const Color(0xFFDC2626),
          children: [
            const Text(
              'يعيد التطبيق إلى حالته الأصلية تماماً (تصفير السجلات والعدادات واستعادة الإعدادات الافتراضية) بعد التحقق بالبصمة أو قفل الهاتف.',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _promptFactoryReset,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                side: const BorderSide(color: Color(0xFFDC2626), width: 1.3),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.fingerprint_rounded),
              label: const Text(
                'إعادة ضبط المصنع (محمي بقفل الهاتف)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
              ),
            ),
          ],
        ),
      ],
    );
  }
}