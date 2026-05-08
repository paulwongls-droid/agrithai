import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import '../l10n/app_text.dart';
import '../services/auth_service.dart';
import '../services/pending_deep_link.dart';
import '../widgets/app_form_widgets.dart';
import '../widgets/language_menu_button.dart';
import '../utils/thai_phone.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _authService = AuthService();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  String? _verificationId;
  String _selectedCountryCode = '+66';
  bool _otpSent = false;
  bool _isSendingOtp = false;
  bool _isVerifyingOtp = false;

  static const List<String> _countryCodes = <String>[
    '+66',
    '+673',
    '+855',
    '+62',
    '+856',
    '+60',
    '+95',
    '+63',
    '+65',
    '+670',
    '+84',
    '+1',
    '+44',
    '+61',
    '+81',
    '+82',
    '+86',
    '+91',
  ];

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final String formatted =
        formatPhoneToE164(
          input: _phoneController.text,
          countryCode: _selectedCountryCode,
        ) ??
        '';
    if (formatted.isEmpty) {
      if (_selectedCountryCode == '+66') {
        _showSnack(
          AppText.t(
            context,
            'กรุณากรอกเบอร์มือถือไทย 9 หลัก (เช่น 81 234 5678) โดยไม่ต้องใส่ 0 นำหน้า',
            'Please enter a valid Thai mobile number (e.g. 81 234 5678) without a leading 0.',
          ),
        );
      } else {
        _showSnack(
          AppText.t(
            context,
            'กรุณากรอกเบอร์มือถือให้ถูกต้องตามประเทศที่เลือก',
            'Please enter a valid mobile number for the selected country.',
          ),
        );
      }
      return;
    }

    setState(() {
      _isSendingOtp = true;
      _verificationId = null;
      _otpSent = false;
      _otpController.clear();
    });

    var firebaseReportedFailure = false;
    final String? verificationId = await _authService.sendOtp(
      phoneNumber: formatted,
      onCodeSent: (String id, int? _) {
        _verificationId = id;
      },
      onVerificationFailed: (FirebaseAuthException error) {
        firebaseReportedFailure = true;
        if (mounted) {
          _showSnack(firebaseAuthMessageTh(error));
        }
      },
    );

    if (!mounted) return;
    setState(() => _isSendingOtp = false);

    // Instant verification (e.g. some Android devices): signed in without SMS step.
    if (FirebaseAuth.instance.currentUser != null) {
      await _navigateAfterPhoneAuth();
      return;
    }

    if (verificationId == null) {
      if (!firebaseReportedFailure) {
        _showSnack(
          AppText.t(
            context,
            'ไม่สามารถส่งรหัส OTP ได้ กรุณาลองใหม่',
            'Unable to send OTP. Please try again.',
          ),
        );
      }
      return;
    }

    setState(() => _otpSent = true);
    _showSnack(
      AppText.t(
        context,
        'ส่งรหัส OTP แล้ว กรุณากรอกรหัส 6 หลัก',
        'OTP sent. Please enter the 6-digit code.',
      ),
    );
  }

  Future<void> _loginWithOtp() async {
    final String? verificationId = _verificationId;
    final String code = _otpController.text.trim();
    if (verificationId == null) {
      _showSnack(
        AppText.t(context, 'กรุณาขอรหัส OTP ก่อน', 'Please request OTP first.'),
      );
      return;
    }
    if (code.length != 6) {
      _showSnack(
        AppText.t(
          context,
          'กรุณากรอกรหัส OTP 6 หลัก',
          'Please enter a 6-digit OTP code.',
        ),
      );
      return;
    }

    setState(() => _isVerifyingOtp = true);
    try {
      final cred = await _authService.verifyOtp(
        verificationId: verificationId,
        smsCode: code,
      );
      if (cred == null) {
        if (!mounted) return;
        setState(() => _isVerifyingOtp = false);
        _showSnack(
          AppText.t(
            context,
            'เข้าสู่ระบบไม่สำเร็จ กรุณาลองใหม่',
            'Login failed. Please try again.',
          ),
        );
        return;
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isVerifyingOtp = false);
      _showSnack(firebaseAuthMessageTh(e));
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _isVerifyingOtp = false);
      _showSnack(
        AppText.t(
          context,
          'เข้าสู่ระบบไม่สำเร็จ กรุณาลองใหม่',
          'Login failed. Please try again.',
        ),
      );
      return;
    }

    if (!mounted) return;
    setState(() => _isVerifyingOtp = false);

    await _navigateAfterPhoneAuth();
  }

  Future<void> _navigateAfterPhoneAuth() async {
    final profile = await _authService.getCurrentUser();
    if (!mounted) return;

    if (profile == null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      );
      PendingDeepLink.openListingIfPendingAfterFrame();
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Align(
                alignment: Alignment.topRight,
                child: LanguageMenuButton(),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final double available = constraints.maxWidth;
                  // Wider mark + ~5% inset each side inside scroll padding for comfortable margins.
                  final double logoWidth = (available * 0.90).clamp(232.0, 380.0);
                  return Center(
                    child: Image.asset(
                      'assets/images/agrithai_logo.png',
                      width: logoWidth,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.eco_rounded,
                        size: logoWidth * 0.45,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                'AgriThai',
                textAlign: TextAlign.center,
                style:
                    theme.textTheme.headlineSmall?.copyWith(
                      color: AppColors.primaryGreen,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ) ??
                    const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryGreen,
                    ),
              ),
              const SizedBox(height: 16),
              Text(
                AppText.t(
                  context,
                  'ซื้อ ขาย และเช่าทุกสิ่งที่ฟาร์มของคุณต้องการในที่เดียวที่ปลอดภัย ค้นหาผู้ซื้อและผู้ขายตามตำบล เปรียบเทียบราคาสินค้าอ้างอิงรายวัน และซื้อขายกับผู้ซื้อและผู้ขายที่ได้รับการรับรองที่คุณไว้วางใจได้ในราคาที่เป็นธรรม เข้าร่วม AgriThai เข้าร่วมกับเกษตรกรไทยหลายพันคนที่กำลังเปลี่ยนความสำเร็จสู่ระบบดิจิทัลวันนี้',
                  'Buy, sell and rent everything your farm needs in one secure place. Locate sellers and buyers by Tambon, compare daily price references, and trade with verified buyers and sellers you can trust at a fair price. Join AgriThai, join thousands of Thai farmers digitizing their success today.',
                ),
                textAlign: TextAlign.start,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.45,
                  color: AppColors.black87,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                AppText.t(context, 'เข้าสู่ระบบ', 'Login'),
                style: AppTextStyles.sectionTitle.copyWith(
                  color: AppColors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppText.t(
                  context,
                  'กรอกเบอร์มือถือที่รับ SMS ได้',
                  'Enter a mobile number that can receive SMS.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.black54,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryTint06,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.primaryGreen.withValues(alpha: 0.35),
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedCountryCode,
                        dropdownColor: Colors.white,
                        iconEnabledColor: AppColors.primaryGreen,
                        style:
                            theme.textTheme.titleMedium?.copyWith(
                              color: AppColors.primaryGreen,
                              fontWeight: FontWeight.w700,
                            ) ??
                            const TextStyle(
                              color: AppColors.primaryGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                        items: _countryCodes
                            .map(
                              (code) => DropdownMenuItem<String>(
                                value: code,
                                child: Text(code),
                              ),
                            )
                            .toList(),
                        onChanged: (_isSendingOtp || _isVerifyingOtp)
                            ? null
                            : (value) {
                                if (value == null) return;
                                setState(() => _selectedCountryCode = value);
                              },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _phoneController,
                      enabled: !_isSendingOtp && !_isVerifyingOtp,
                      keyboardType: TextInputType.phone,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9\s]')),
                      ],
                      decoration: InputDecoration(
                        labelText: AppText.t(
                          context,
                          'เบอร์มือถือ',
                          'Mobile number',
                        ),
                        hintText: _selectedCountryCode == '+66'
                            ? '81 234 5678'
                            : AppText.t(
                                context,
                                'ตัวอย่าง: 987 654 321',
                                'Example: 987 654 321',
                              ),
                        helperText: _selectedCountryCode == '+66'
                            ? AppText.t(
                                context,
                                'ไม่ต้องใส่ +66 หรือ 0 นำหน้า',
                                'Do not include +66 or leading 0.',
                              )
                            : AppText.t(
                                context,
                                'เลือกประเทศทางซ้าย แล้วกรอกเบอร์โดยไม่ต้องใส่ +',
                                'Select country code on the left, then enter number without +.',
                              ),
                        border: AppFormWidgets.defaultInputBorder,
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: (_isSendingOtp || _isVerifyingOtp) ? null : _sendOtp,
                child: _isSendingOtp
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : Text(AppText.t(context, 'ส่งรหัส OTP', 'Send OTP')),
              ),
              if (_otpSent) ...<Widget>[
                const SizedBox(height: 24),
                TextField(
                  controller: _otpController,
                  enabled: !_isVerifyingOtp,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    letterSpacing: 8,
                    fontWeight: FontWeight.w600,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    labelText: AppText.t(
                      context,
                      'รหัส OTP (6 หลัก)',
                      'OTP Code (6 digits)',
                    ),
                    counterText: '',
                    border: AppFormWidgets.defaultInputBorder,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: AppColors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: (_isVerifyingOtp || _isSendingOtp)
                      ? null
                      : _loginWithOtp,
                  child: _isVerifyingOtp
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : Text(AppText.t(context, 'เข้าสู่ระบบ', 'Login')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
