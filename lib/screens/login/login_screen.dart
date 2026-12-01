import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/api/api_error.dart';
import 'package:pass_kuai/model/auth.dart';
import 'package:pass_kuai/provider/apple_login_service_provider.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/service/login_exception.dart';
import 'package:pass_kuai/theme/app_colors.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  SocialProvider? _busy;

  Future<void> _signIn(SocialProvider provider) async {
    if (_busy != null) return;
    setState(() => _busy = provider);
    final auth = ref.read(authProvider.notifier);
    try {
      await switch (provider) {
        SocialProvider.kakao => auth.loginWithKakao(),
        SocialProvider.google => auth.loginWithGoogle(),
        SocialProvider.apple => auth.loginWithApple(),
      };
    } catch (e) {
      _showMessage(e is LoginException ? e.message : friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _busy == null;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.30),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    '快',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 48,
                      fontWeight: AppWeights.title,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              const Text(
                'PASS KUAI',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 26,
                  fontWeight: AppWeights.title,
                  letterSpacing: 5,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '로그인하고 중국어 학습을 시작하세요',
                style: TextStyle(
                  color: AppColors.sub,
                  fontSize: 14,
                  fontWeight: AppWeights.label,
                ),
              ),
              const Spacer(flex: 4),
              _SocialSignInButton(
                label: '카카오로 계속하기',
                background: const Color(0xFFFEE500),
                foreground: const Color(0xD9000000),
                leading: const Icon(Icons.chat_bubble, size: 20),
                loading: _busy == SocialProvider.kakao,
                onPressed: enabled ? () => _signIn(SocialProvider.kakao) : null,
              ),
              if (ref.watch(appleLoginServiceProvider).isSupported) ...[
                const SizedBox(height: 10),
                _SocialSignInButton(
                  label: 'Apple로 계속하기',
                  background: Colors.white,
                  foreground: Colors.black,
                  borderColor: const Color(0xFFD0D0D0),
                  leading: const Icon(Icons.apple, size: 24),
                  loading: _busy == SocialProvider.apple,
                  onPressed: enabled
                      ? () => _signIn(SocialProvider.apple)
                      : null,
                ),
              ],
              const SizedBox(height: 10),
              _SocialSignInButton(
                label: 'Google로 계속하기',
                background: Colors.white,
                foreground: const Color(0xFF1F1F1F),
                borderColor: const Color(0xFFD0D0D0),
                leading: const _GoogleMark(),
                loading: _busy == SocialProvider.google,
                onPressed: enabled
                    ? () => _signIn(SocialProvider.google)
                    : null,
              ),
              const SizedBox(height: 20),
              const Text(
                '계속 진행하면 서비스 약관 및\n개인정보 처리방침에 동의하게 됩니다.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.sub,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}

class _SocialSignInButton extends StatelessWidget {
  const _SocialSignInButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.leading,
    required this.onPressed,
    this.borderColor,
    this.loading = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final Widget leading;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: background,
        disabledForegroundColor: foreground,
        overlayColor: foreground,
        side: borderColor == null
            ? null
            : BorderSide(color: borderColor!, width: 0.7),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 20),
      ),
      child: Row(
        children: [
          SizedBox(width: 24, height: 24, child: Center(child: leading)),
          Expanded(
            child: loading
                ? Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: foreground,
                      ),
                    ),
                  )
                : Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 17,
                      fontWeight: AppWeights.label,
                    ),
                  ),
          ),
          const SizedBox(width: 24),
        ],
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'G',
      style: TextStyle(
        color: Color(0xFF4285F4),
        fontSize: 20,
        fontWeight: AppWeights.title,
        height: 1.0,
      ),
    );
  }
}
