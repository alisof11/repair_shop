import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../database_helper.dart';
import '../services/google_drive_service.dart';
import '../widgets/add_repair_sheet.dart';
import 'accounts_tab.dart';
import 'dashboard_tab.dart';
import 'debts_tab.dart';
import 'devices_tab.dart';
import 'repair_solutions_tab.dart';
import 'sales_tab.dart';
import 'settings_tab.dart';
import 'suppliers_warehouse_tab.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver {
  // 0: الرئيسية، 1: الأجهزة، 2: الحسابات، 3: الأقسام (شاشة البطاقات الكاملة)
  // 4: المبيعات، 5: الديون، 6: المستودع والموردين، 7: الإعدادات، 8: بنك الأعطال
  int _currentIndex = 0;
  List<dynamic> _repairs = [];
  bool _loading = true;

  late final PageController _pageController;

  static const Color _emeraldDark = Color(0xFF0A2E27);
  static const Color _emeraldMid = Color(0xFF13453B);
  static const Color _goldAccent = Color(0xFFC5A467);
  static const Color _goldSoft = Color(0xFFE7D3A3);
  static const Color _surfaceBg = Color(0xFFF6F8F7);
  static const Color _cardBorder = Color(0xFFE4EAE7);

  static const _allSections = [
    (0, 'الرئيسية', 'لوحة التحكم والملخص', Icons.grid_view_rounded, Color(0xFF10B981)),
    (1, 'الأجهزة', 'إدارة تذاكر الصيانة', Icons.smartphone_rounded, Color(0xFF0F766E)),
    (2, 'الحسابات', 'الأرباح والمصاريف', Icons.account_balance_wallet_rounded, Color(0xFFC5A467)),
    (4, 'المبيعات', 'الإكسسوارات والقطع', Icons.shopping_bag_rounded, Color(0xFFF59E0B)),
    (5, 'الديون', 'الذمم وسجل الدفعات', Icons.receipt_long_rounded, Color(0xFFEF4444)),
    (6, 'المستودع والموردين', 'الجرد وفواتير الشراء', Icons.inventory_2_rounded, Color(0xFFF97316)),
    (8, 'بنك الأعطال', 'الحلول والصور المكتشفة', Icons.lightbulb_outline_rounded, Color(0xFF0EA5E9)),
    (7, 'الإعدادات', 'الصرف والنسخ الاحتياطي', Icons.settings_rounded, Color(0xFF6366F1)),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController(initialPage: _currentIndex);
    GoogleDriveService.instance.signInSilently();
    _loadRepairs();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      GoogleDriveService.instance.backupDatabase(silent: true);
    }
  }

  Future<void> _loadRepairs() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query('repairs', orderBy: 'id DESC');
      if (!mounted) return;
      setState(() {
        _repairs = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _goToPage(int index) {
    HapticFeedback.lightImpact();
    SystemSound.play(SystemSoundType.click);
    setState(() => _currentIndex = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
    _loadRepairs();
  }

  Future<void> _confirmAndExit() async {
    HapticFeedback.mediumImpact();
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('خروج من التطبيق'),
        content: const Text('هل تريد حفظ نسخة احتياطية والخروج من التطبيق؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('خروج', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (shouldExit == true) {
      if (GoogleDriveService.instance.isSignedIn) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('جاري حفظ النسخة الاحتياطية على Google Drive...'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        await GoogleDriveService.instance.backupDatabase(silent: true);
      }
      SystemNavigator.pop();
    }
  }

  void _openDeviceIntake() {
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    showAddRepairSheet(context, _loadRepairs);
  }

  void _handleDashboardFilterSelected(String filter) {
    final normalized = filter.trim().toLowerCase();
    final filterIndex = int.tryParse(normalized);

    if (filterIndex != null) {
      if (filterIndex == 1 || filterIndex == 2) {
        _goToPage(1);
      } else if (filterIndex == 3) {
        _goToPage(5);
      } else {
        _goToPage(0);
      }
      return;
    }

    if (normalized == 'debts' ||
        normalized == 'debt' ||
        normalized == 'unpaid' ||
        normalized == 'ديون') {
      _goToPage(5);
    } else if (normalized == 'all' ||
        normalized == 'home' ||
        normalized == 'dashboard' ||
        normalized == 'الرئيسية') {
      _goToPage(0);
    } else {
      _goToPage(1);
    }
  }

  void _handleDashboardQuickAction(String actionKey) {
    switch (actionKey) {
      case 'summary':
      case 'accounts':
        _goToPage(2);
        break;
      case 'payment':
      case 'debts':
        _goToPage(5);
        break;
      case 'sale':
      case 'sales':
        _goToPage(4);
        break;
      case 'rates':
      case 'settings':
        _goToPage(7);
        break;
      case 'solutions':
        _goToPage(8);
        break;
      case 'add_device':
        _openDeviceIntake();
        break;
      case 'devices':
        _goToPage(1);
        break;
      case 'exit':
        _confirmAndExit();
        break;
      default:
        _goToPage(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    const double navBarHeight = 72.0;

    final pages = <Widget>[
      DashboardTab(
        repairs: _repairs,
        onRefresh: _loadRepairs,
        onFilterSelected: _handleDashboardFilterSelected,
        onQuickAction: _handleDashboardQuickAction,
      ),
      DevicesTab(
        repairs: _repairs,
        onRefresh: _loadRepairs,
      ),
      AccountsTab(
        repairs: _repairs,
        onRefresh: _loadRepairs,
      ),
      _buildFullScreenSectionsPage(),
      SalesTab(
        onRefresh: _loadRepairs,
      ),
      DebtsTab(
        repairs: _repairs,
        onRefresh: _loadRepairs,
      ),
      SuppliersWarehouseTab(
        onRefresh: _loadRepairs,
      ),
      SettingsTab(
        onSettingsChanged: _loadRepairs,
      ),
      const RepairSolutionsTab(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (_currentIndex != 0) {
          _goToPage(0);
          return;
        }

        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('للخروج الآمن: اضغط على زر الإغلاق في أعلى الشاشة الرئيسية'),
            duration: Duration(seconds: 2),
          ),
        );
      },
      child: Scaffold(
        backgroundColor: _surfaceBg,
        body: Stack(
          clipBehavior: Clip.none,
          children: [
            // 1. محتوى الشاشات مع دعم التمرير بالإصبع (Swipe)
            Positioned.fill(
              bottom: navBarHeight + bottomInset - 14,
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: _emeraldDark,
                      ),
                    )
                  : PageView(
                      controller: _pageController,
                      physics: const BouncingScrollPhysics(),
                      onPageChanged: (idx) {
                        setState(() => _currentIndex = idx);
                      },
                      children: pages,
                    ),
            ),

            // 2. الشريط السفلي الأبيض المنحني
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildCurvedBottomBar(bottomInset, navBarHeight),
            ),

            // 3. زر استقبال جهاز جديد في المنتصف
            Positioned(
              bottom: bottomInset + 22,
              left: 0,
              right: 0,
              child: Center(
                child: _buildIntakeCenterButton(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// شاشة كاملة للأقسام بنظام البطاقات
  Widget _buildFullScreenSectionsPage() {
    return Container(
      color: _surfaceBg,
      child: Column(
        children: [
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
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'جميع الأقسام',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'اختر القسم أو اسحب بالإصبع للتنقل بين الصفحات',
                          style: TextStyle(
                            color: _goldSoft,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                        border: Border.all(
                          color: _goldAccent.withValues(alpha: 0.8),
                          width: 1.4,
                        ),
                      ),
                      child: const Icon(
                        Icons.apps_rounded,
                        color: _goldSoft,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
              itemCount: _allSections.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: 142,
              ),
              itemBuilder: (_, i) {
                final item = _allSections[i];
                final pageIndex = item.$1;
                final title = item.$2;
                final subtitle = item.$3;
                final icon = item.$4;
                final accent = item.$5;

                return Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: () => _goToPage(pageIndex),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: _emeraldDark.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(icon, color: accent, size: 25),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF132A24),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurvedBottomBar(double bottomInset, double navBarHeight) {
    final totalHeight = navBarHeight + bottomInset;
    return SizedBox(
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _CurvedNavBarPainter(),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              left: 6,
              right: 6,
              top: 10,
              bottom: bottomInset,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _bottomItem(
                  index: 0,
                  label: 'الرئيسية',
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view_rounded,
                  isActive: _currentIndex == 0,
                ),
                _bottomItem(
                  index: 1,
                  label: 'الأجهزة',
                  icon: Icons.smartphone_outlined,
                  activeIcon: Icons.smartphone_rounded,
                  isActive: _currentIndex == 1,
                ),
                const SizedBox(width: 78),
                _bottomItem(
                  index: 2,
                  label: 'الحسابات',
                  icon: Icons.account_balance_wallet_outlined,
                  activeIcon: Icons.account_balance_wallet_rounded,
                  isActive: _currentIndex == 2,
                ),
                _bottomItem(
                  index: 3,
                  label: 'الأقسام',
                  icon: Icons.apps_outlined,
                  activeIcon: Icons.apps_rounded,
                  isActive: _currentIndex >= 3,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIntakeCenterButton() {
    return Tooltip(
      message: 'استقبال جهاز جديد',
      child: GestureDetector(
        onTap: _openDeviceIntake,
        child: Container(
          width: 68,
          height: 68,
          padding: const EdgeInsets.all(4.5),
          decoration: BoxDecoration(
            color: _emeraldDark,
            shape: BoxShape.circle,
            border: Border.all(
              color: _goldAccent,
              width: 2.4,
            ),
            boxShadow: [
              BoxShadow(
                color: _emeraldDark.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_emeraldMid, Color(0xFF08241E)],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: _goldAccent.withValues(alpha: 0.45),
                width: 1,
              ),
            ),
            child: const Icon(
              Icons.add_rounded,
              color: _goldSoft,
              size: 34,
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomItem({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
    required bool isActive,
  }) {
    final color = isActive ? _emeraldDark : const Color(0xFF7B8D87);
    return InkWell(
      onTap: () => _goToPage(index),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isActive ? activeIcon : icon, color: color, size: 24),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurvedNavBarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = w / 2;

    final path = Path()
      ..moveTo(0, 14)
      ..quadraticBezierTo(0, 0, 18, 0)
      ..lineTo(center - 54, 0)
      ..cubicTo(
        center - 36,
        0,
        center - 34,
        34,
        center,
        34,
      )
      ..cubicTo(
        center + 34,
        34,
        center + 36,
        0,
        center + 54,
        0,
      )
      ..lineTo(w - 18, 0)
      ..quadraticBezierTo(w, 0, w, 14)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawShadow(
      path,
      const Color(0xFF0A2E27).withValues(alpha: 0.14),
      12.0,
      false,
    );

    final fillPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFFE2E8E5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}