import 'package:material_ui/material_ui.dart';
import 'screens/main_shell_screen.dart';
import 'widgets/biometric_lock_wrapper.dart';

void main() {
  runApp(const RepairShopApp());
}

class RepairShopApp extends StatelessWidget {
  const RepairShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'alisoft',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0F766E),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        );
      },
      home: const BiometricLockWrapper(
        child: MainShellScreen(),
      ),
    );
  }
}