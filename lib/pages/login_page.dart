import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/theme_provider.dart';
import '../utils/auth_service.dart';
import '../services/app_toast.dart';
import '../components/auth/auth_ui_components.dart';
import '../components/dialogs/mobile_waitlist_dialog.dart';
import '../components/shared/app_logo.dart';


class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  String _completePhoneNumber = "";
  String? _verificationId;
  int? _resendToken;
  bool _codeSent = false;
  bool _isLoading = false;

  bool _isLoginMode = true;
  bool _agreedToToS = false;
  bool _agreedToPrivacy = false;

  Timer? _timer;
  Timer? _verificationWatchdogTimer;
  int _start = 60;
  bool _canResend = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_onTextChanged);
    _usernameController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    setState(() {});
  }

  bool get _isSignUpValid {
    if (_nameController.text.trim().isEmpty) return false;
    if (_usernameController.text.trim().isEmpty) return false;
    
    String cleanName = _usernameController.text.trim().toLowerCase();
    if (cleanName.startsWith('@')) {
      cleanName = cleanName.substring(1);
    }
    final regex = RegExp(r'^[a-z0-9.\-_]{3,20}$');
    if (!regex.hasMatch(cleanName)) return false;

    if (!_agreedToToS || !_agreedToPrivacy) return false;
    
    return true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _verificationWatchdogTimer?.cancel();
    _nameController.removeListener(_onTextChanged);
    _usernameController.removeListener(_onTextChanged);
    _nameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startTimer() {
    setState(() {
      _start = 60;
      _canResend = false;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_start == 0) {
        setState(() {
          _canResend = true;
          timer.cancel();
        });
      } else {
        setState(() {
          _start--;
        });
      }
    });
  }

  Future<void> _verifyPhone({bool isResend = false}) async {
    // 1. Validation for Sign Up mode
    if (!_isLoginMode && !isResend) {
      if (_nameController.text.trim().isEmpty) {
        AppToast.warning("Please tell us what to call you.");
        return;
      }

      if (_usernameController.text.trim().isEmpty) {
        AppToast.warning("Please pick a username.");
        return;
      }

      String cleanName = _usernameController.text.trim().toLowerCase();
      if (cleanName.startsWith('@')) {
        cleanName = cleanName.substring(1);
      }

      final regex = RegExp(r'^[a-z0-9.\-_]{3,20}$');
      if (!regex.hasMatch(cleanName)) {
        AppToast.warning(
          "Username must be 3-20 characters: letters, numbers, periods, dashes, or underscores.",
        );
        return;
      }

      if (!_agreedToToS || !_agreedToPrivacy) {
        AppToast.warning(
          "You must agree to the Terms and Privacy Policy to sign up.",
        );
        return;
      }
    }

    // 2. Phone validation and Pre-flight DB checks
    if (!isResend) {
      if (_completePhoneNumber.isEmpty) {
        AppToast.warning("Please enter a valid phone number.");
        return;
      }

      setState(() {
        _isLoading = true;
      });

      try {
        final bool accountExists = await AuthService.checkPhoneExists(
          _completePhoneNumber,
        );

        if (!mounted) return;

        if (_isLoginMode && !accountExists) {
          // They tried to log in, but no account exists. Bump to Sign Up.
          setState(() {
            _isLoading = false;
            _isLoginMode = false;
          });

          AppToast.warning(
            "No account found! Please sign up first.",
            duration: const Duration(seconds: 4),
          );
          return;
        } else if (!_isLoginMode && accountExists) {
          // They tried to sign up, but an account already exists. Bump to Log In.
          setState(() {
            _isLoading = false;
            _isLoginMode = true;
            _nameController.clear();
            _usernameController.clear();
          });

          AppToast.info(
            "Account already exists! Please log in.",
            duration: const Duration(seconds: 4),
          );
          return;
        } else if (!_isLoginMode && !accountExists) {
          // Perfect sign up attempt! Let's do a fast pre-flight check on the username
          final bool usernameExists = await AuthService.checkUsernameExists(
            _usernameController.text,
          );

          if (!mounted) return;

          if (usernameExists) {
            setState(() {
              _isLoading = false;
            });
            AppToast.error("That username is already taken!");
            return;
          }
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
        });
        debugPrint("Error during pre-flight check: $e");
        AppToast.error("Network error. Please try again.");
        return;
      }
    }

    setState(() {
      _isLoading = true;
    });

    _verificationWatchdogTimer?.cancel();
    _verificationWatchdogTimer = Timer(const Duration(seconds: 35), () {
      if (mounted && _isLoading && !_codeSent) {
        setState(() {
          _isLoading = false;
        });
        AppToast.warning(
          "Verification timed out. Check your connection and try again.",
          duration: const Duration(seconds: 4),
        );
      }
    });

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: _completePhoneNumber,
        forceResendingToken: isResend ? _resendToken : null,

        verificationCompleted: (PhoneAuthCredential credential) async {
          _verificationWatchdogTimer?.cancel();
          final currentName = mounted ? _nameController.text.trim() : '';
          final currentUsername =
              mounted ? _usernameController.text.trim() : '';

          try {
            await AuthService.runWithProfileProvisioning(() async {
              final userCredential = await FirebaseAuth.instance
                  .signInWithCredential(credential);
              final user = userCredential.user;
              if (user != null) {
                try {
                  await AuthService.ensureUserDocExists(
                    user: user,
                    enteredName: currentName,
                    enteredUsername: currentUsername,
                    agreedToToS: _agreedToToS,
                    agreedToPrivacy: _agreedToPrivacy,
                  );
                } catch (_) {
                  try {
                    await FirebaseAuth.instance.signOut();
                  } catch (_) {}
                  rethrow;
                }
                await AuthService.saveDeviceToken(user);
              }
            });
          } catch (e) {
            debugPrint("Auto-verify error: $e");
            if (mounted) {
              setState(() => _isLoading = false);
            }
            AppToast.error(
              "Could not finish sign-in. Please try entering the code.",
            );
          }
        },

        verificationFailed: (FirebaseAuthException e) {
          _verificationWatchdogTimer?.cancel();
          if (!mounted) {
            return;
          }

          setState(() {
            _isLoading = false;
          });
          String msg = "Error ${e.code}: ${e.message}";
          if (e.code == 'invalid-phone-number') {
            msg = "That phone number doesn't look right.";
          } else if (e.code == 'too-many-requests') {
            msg = "Whoa! Too many tries. Wait a bit.";
          }

          AppToast.error(msg, duration: const Duration(seconds: 5));
        },

        codeSent: (String verificationId, int? resendToken) {
          _verificationWatchdogTimer?.cancel();
          if (mounted) {
            setState(() {
              _verificationId = verificationId;
              _resendToken = resendToken;
              _codeSent = true;
              _isLoading = false;
            });
            _startTimer();
          }
        },

        codeAutoRetrievalTimeout: (String verificationId) {
          if (mounted) {
            setState(() {
              _verificationId = verificationId;
              _canResend = true;
            });
          }
        },
      );
    } catch (e) {
      _verificationWatchdogTimer?.cancel();
      debugPrint("verifyPhoneNumber error: $e");
      if (mounted) {
        setState(() => _isLoading = false);
      }
      AppToast.error("Could not start verification. Please try again.");
    }
  }

  Future<void> _signInWithOTP() async {
    if (_otpController.text.isEmpty) {
      return;
    }

    final verificationId = _verificationId;
    if (verificationId == null || verificationId.isEmpty) {
      AppToast.error("Verification expired. Please resend the code.");
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final currentName = _nameController.text.trim();
    final currentUsername = _usernameController.text.trim();

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: _otpController.text.trim(),
      );

      await AuthService.runWithProfileProvisioning(() async {
        final userCredential = await FirebaseAuth.instance.signInWithCredential(
          credential,
        );
        final user = userCredential.user;

        if (user != null) {
          try {
            await AuthService.ensureUserDocExists(
              user: user,
              enteredName: currentName,
              enteredUsername: currentUsername,
              agreedToToS: _agreedToToS,
              agreedToPrivacy: _agreedToPrivacy,
            );
          } catch (_) {
            try {
              await FirebaseAuth.instance.signOut();
            } catch (_) {}
            rethrow;
          }
          await AuthService.saveDeviceToken(user);
        }
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
      });
      final msg = e.code == 'session-expired'
          ? "Code expired. Please request a new one."
          : "Invalid Code. Try again.";
      AppToast.error(msg);
    } catch (e) {
      debugPrint("Profile creation / post-auth error: $e");
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
      });
      AppToast.error("Could not finish account setup. Please try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final size = MediaQuery.sizeOf(context);
    final isCompactHeight = size.height < 600;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: themeProvider.appGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: isCompactHeight ? 16.0 : 32.0,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppLogo(
                            size: isCompactHeight ? 56 : 80,
                            color: themeProvider.onGradientColor,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "tfti.app",
                            style: TextStyle(
                              fontSize: isCompactHeight ? 26 : 32,
                              fontWeight: FontWeight.bold,
                              color: themeProvider.onGradientColor,
                              letterSpacing: 2,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 6,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: isCompactHeight ? 20 : 36),

                    Card(
                      elevation: isDark ? 2 : 8,
                      color: Theme.of(context).cardColor,
                      surfaceTintColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: isDark
                            ? BorderSide(color: Colors.grey.shade800)
                            : BorderSide.none,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                        children: [
                          Text(
                            _codeSent
                                ? "Verify It's You"
                                : (_isLoginMode
                                      ? "Welcome Back"
                                      : "Join the Squad"),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _codeSent
                                ? "We sent a code to ${_phoneController.text}"
                                : (_isLoginMode
                                      ? "Enter your number to login."
                                      : "Create an account to get started."),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 30),

                          if (!_codeSent) ...[
                            // --- SIGN UP ONLY FIELDS ---
                            if (!_isLoginMode) ...[
                              AuthTextField(
                                controller: _nameController,
                                label: "Pick a display name",
                                icon: Icons.person_outline,
                                maxLength: 50,
                              ),
                              const SizedBox(height: 16),
                              AuthTextField(
                                controller: _usernameController,
                                label: "Pick a username",
                                icon: Icons.alternate_email,
                                prefixText: "@ ",
                                maxLength: 20,
                              ),
                              const SizedBox(height: 16),
                            ],

                            // --- PHONE FIELD (BOTH MODES) ---
                            AuthPhoneField(
                              controller: _phoneController,
                              onChanged: (completeNumber) {
                                _completePhoneNumber = completeNumber;
                              },
                            ),

                            // --- SIGN UP ONLY CHECKBOXES ---
                            if (!_isLoginMode) ...[
                              const SizedBox(height: 16),
                              AuthCheckbox(
                                text: "I agree to the Terms of Service",
                                value: _agreedToToS,
                                onChanged: (val) {
                                  setState(() {
                                    _agreedToToS = val ?? false;
                                  });
                                },
                                onTextTap: () {
                                  launchUrl(
                                    Uri.parse("https://tfti-app.web.app/terms"),
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                              ),
                              const SizedBox(height: 8),
                              AuthCheckbox(
                                text: "I agree to the Privacy Policy",
                                value: _agreedToPrivacy,
                                onChanged: (val) {
                                  setState(() {
                                    _agreedToPrivacy = val ?? false;
                                  });
                                },
                                onTextTap: () {
                                  launchUrl(
                                    Uri.parse("https://tfti-app.web.app/privacy"),
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                              ),
                            ],

                            const SizedBox(height: 24),

                            // --- DYNAMIC BUTTON ---
                            AuthButton(
                              text: _isLoginMode
                                  ? "Get Login Code"
                                  : "Sign Up & Get Login Code",
                              isLoading: _isLoading,
                              onPressed:
                                  (!_isLoginMode && !_isSignUpValid)
                                  ? null
                                  : () => _verifyPhone(isResend: false),
                            ),

                            // Google reCAPTCHA Compliance Disclosure
                            const RecaptchaDisclosure(),

                            const SizedBox(height: 16),

                            // --- TOGGLE MODE FOOTER ---
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  _isLoginMode
                                      ? "Don't have an account?"
                                      : "Already have an account?",
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600,
                                    fontSize: 14,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _isLoginMode = !_isLoginMode;
                                    });
                                  },
                                  child: Text(
                                    _isLoginMode ? "Sign Up" : "Log In",
                                    style: TextStyle(
                                      color: primaryColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            // --- OTP VERIFICATION UI ---
                            AuthTextField(
                              controller: _otpController,
                              label: "6-Digit Code",
                              icon: Icons.lock_outline,
                              isNumber: true,
                            ),
                            const SizedBox(height: 24),
                            AuthButton(
                              text: "Verify & Enter",
                              isLoading: _isLoading,
                              onPressed: _signInWithOTP,
                            ),
                            const SizedBox(height: 16),
                            if (_canResend)
                              TextButton.icon(
                                onPressed: () => _verifyPhone(isResend: true),
                                icon: const Icon(Icons.refresh),
                                label: const Text("Resend Code"),
                              )
                            else
                              Text(
                                "Resend code in $_start s",
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600,
                                ),
                              ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _codeSent = false;
                                  _isLoading = false;
                                  _timer?.cancel();
                                });
                              },
                              child: const Text("Change Phone Number"),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (kIsWeb) ...[
                    SizedBox(height: isCompactHeight ? 16 : 24),
                    _buildMobileComingSoonSection(context, isDark, primaryColor),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }

  Widget _buildMobileComingSoonSection(
    BuildContext context,
    bool isDark,
    Color primaryColor,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: _buildStorePill(
                context: context,
                icon: Icons.apple,
                platformName: "iOS",
                badgeText: "Coming Soon",
                isDark: isDark,
                primaryColor: primaryColor,
                onTap: () => MobileWaitlistDialog.show(
                  context,
                  initialPlatform: 'ios',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStorePill(
                context: context,
                icon: Icons.android,
                platformName: "Android",
                badgeText: "Coming Soon",
                isDark: isDark,
                primaryColor: primaryColor,
                onTap: () => MobileWaitlistDialog.show(
                  context,
                  initialPlatform: 'android',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStorePill({
    required BuildContext context,
    required IconData icon,
    required String platformName,
    required String badgeText,
    required bool isDark,
    required Color primaryColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: "Join the $platformName waitlist",
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: themeProvider.chipUnselectedBackgroundColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: themeProvider.chipBorderColor,
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 24,
                  color: themeProvider.chipUnselectedTextColor,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        platformName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: themeProvider.chipUnselectedTextColor,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: themeProvider.pillBackgroundColor,
                          letterSpacing: 0.2,
                          height: 1.1,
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
}
