import 'package:material_ui/material_ui.dart';
import 'package:local_auth/local_auth.dart';

class BiometricLockWrapper extends StatefulWidget {
  final Widget child;

  const BiometricLockWrapper({
    super.key,
    required this.child,
  });

  static void lockNow(BuildContext context) {
    final state = context.findAncestorStateOfType<_BiometricLockWrapperState>();
    state?._lockAndAuthenticate();
  }

  @override
  State<BiometricLockWrapper> createState() => _BiometricLockWrapperState();
}

class _BiometricLockWrapperState extends State<BiometricLockWrapper>
    with WidgetsBindingObserver {
  final LocalAuthentication _auth = LocalAuthentication();
  bool _isLocked = true;
  bool _hasUnlockedOnce = false;
  bool _isAuthenticating = false;
  bool _canUseBiometrics = false;
  String _statusMessage = 'التطبيق محمي ببصمة أو رمز الهاتف';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted && _isLocked) {
          _authenticate(preferBiometric: true);
        }
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isAuthenticating) return;

    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (mounted && !_isLocked) {
        setState(() {
          _isLocked = true;
          _statusMessage = 'التطبيق محمي ببصمة أو رمز الهاتف';
        });
      }
    } else if (state == AppLifecycleState.resumed) {
      if (mounted && _isLocked) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted && _isLocked && !_isAuthenticating) {
            _authenticate(preferBiometric: true);
          }
        });
      }
    }
  }

  void _lockAndAuthenticate() {
    if (!mounted) return;
    setState(() {
      _isLocked = true;
      _statusMessage = 'يرجى التحقق من الهوية لفتح التطبيق';
    });
    _authenticate(preferBiometric: true);
  }

  Future<void> _authenticate({required bool preferBiometric}) async {
    if (_isAuthenticating) return;
    setState(() {
      _isAuthenticating = true;
      _statusMessage = 'يرجى التحقق من الهوية لفتح التطبيق';
    });

    try {
      final isSupported = await _auth.isDeviceSupported();
      if (!isSupported) {
        if (mounted) {
          setState(() {
            _isLocked = false;
            _hasUnlockedOnce = true;
          });
        }
        return;
      }

      final canCheck = await _auth.canCheckBiometrics;
      final availableBiometrics =
          canCheck ? await _auth.getAvailableBiometrics() : <BiometricType>[];
      final hasBiometrics = availableBiometrics.isNotEmpty;

      if (mounted) {
        setState(() => _canUseBiometrics = hasBiometrics);
      }

      final didAuthenticate = await _auth.authenticate(
        localizedReason: preferBiometric && hasBiometrics
            ? 'ضع إصبعك على مستشعر البصمة لفتح عالم الصيانة'
            : 'استخدم البصمة أو رمز الهاتف لفتح عالم الصيانة',
        biometricOnly: preferBiometric && hasBiometrics,
      );

      if (!mounted) return;
      setState(() {
        _isLocked = !didAuthenticate;
        if (didAuthenticate) {
          _hasUnlockedOnce = true;
        } else {
          _statusMessage = 'تم إلغاء التحقق، اضغط بالأسفل للمحاولة مجدداً';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'تعذر فتح نافذة البصمة، يمكنك استخدام رمز الهاتف';
      });
    } finally {
      if (mounted) {
        setState(() => _isAuthenticating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (_hasUnlockedOnce) widget.child,
        if (_isLocked)
          Positioned.fill(
            child: Material(
              color: const Color(0xFF0A1F28),
              child: SafeArea(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => _authenticate(preferBiometric: true),
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF2DD4BF).withValues(alpha: 0.14),
                          border: Border.all(
                            color:
                                const Color(0xFF2DD4BF).withValues(alpha: 0.5),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          color: Color(0xFF2DD4BF),
                          size: 48,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'عالم الصيانة مقفل',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _statusMessage,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    FilledButton.icon(
                      onPressed: () => _authenticate(preferBiometric: true),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF14B8A6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: const Text(
                        'فتح بالبصمة',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () => _authenticate(preferBiometric: false),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white70,
                      ),
                      icon: const Icon(Icons.lock_open_rounded, size: 18),
                      label: Text(
                        _canUseBiometrics
                            ? 'استخدام رمز الهاتف بدلاً من البصمة'
                            : 'فتح برمز الهاتف',
                        style: const TextStyle(fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}