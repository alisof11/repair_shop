import 'package:flutter/material.dart';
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
  String _statusMessage = 'التطبيق محمي ببصمة أو رمز الهاتف';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted && _isLocked) {
          _authenticate();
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
        _authenticate();
      }
    }
  }

  void _lockAndAuthenticate() {
    if (!mounted) return;
    setState(() {
      _isLocked = true;
      _statusMessage = 'يرجى التحقق من الهوية لفتح التطبيق';
    });
    _authenticate();
  }

  Future<void> _authenticate() async {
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

      try {
        await _auth.stopAuthentication();
      } catch (_) {}

      await Future.delayed(const Duration(milliseconds: 120));

      final didAuthenticate = await _auth.authenticate(
        localizedReason: 'استخدم البصمة أو رمز الهاتف لفتح عالم الصيانة',
        biometricOnly: false,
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
        _statusMessage = 'تعذر فتح نافذة التحقق: $e';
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
                      onTap: _authenticate,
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
                      onPressed: _authenticate,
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
                      icon: const Icon(Icons.lock_open_rounded),
                      label: const Text(
                        'فتح بالبصمة أو رمز الهاتف',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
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