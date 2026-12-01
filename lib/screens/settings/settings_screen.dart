import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pass_kuai/api/api_error.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/model/agreement.dart';
import 'package:pass_kuai/model/auth.dart';
import 'package:pass_kuai/provider/agreements_provider.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/router/router.dart';
import 'package:pass_kuai/service/login_exception.dart';
import 'package:pass_kuai/theme/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _loggingOut = false;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openUrl(String? url) async {
    final uri = url == null ? null : Uri.tryParse(url.trim());
    if (uri == null || !uri.isScheme('https') && !uri.isScheme('http')) {
      _showMessage('약관 페이지를 아직 준비 중이에요.');
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) _showMessage('페이지를 열지 못했어요.');
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('로그아웃할까요?'),
        content: const Text('저장한 단어와 문장은 다시 로그인하면 그대로 볼 수 있어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('로그아웃'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _loggingOut = true);
    await ref.read(authProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).valueOrNull;
    final provider = SocialProvider.fromName(user?.provider ?? '');
    final agreements = ref.watch(agreementsProvider).valueOrNull ?? const [];

    String? urlOf(String type) {
      for (final RequiredAgreement a in agreements) {
        if (a.type == type) return a.url;
      }
      return null;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const SectionTitle('내 계정'),
          const SizedBox(height: 10),
          AppCard(
            padding: EdgeInsets.zero,
            child: _SettingsRow(
              icon: Icons.person_outline_rounded,
              label: '로그인 방식',
              value: provider == null ? '-' : '${provider.label} 로그인',
            ),
          ),
          const SizedBox(height: 24),
          const SectionTitle('약관'),
          const SizedBox(height: 10),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.description_outlined,
                  label: '서비스 이용약관',
                  onTap: () => _openUrl(urlOf('terms')),
                ),
                const Divider(height: 1, color: AppColors.line),
                _SettingsRow(
                  icon: Icons.shield_outlined,
                  label: '개인정보 처리방침',
                  onTap: () => _openUrl(urlOf('privacy')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.logout_rounded,
                  label: '로그아웃',
                  onTap: _loggingOut ? null : _confirmLogout,
                ),
                const Divider(height: 1, color: AppColors.line),
                _SettingsRow(
                  icon: Icons.person_remove_outlined,
                  label: '계정 삭제',
                  danger: true,
                  onTap: _loggingOut
                      ? null
                      : () => context.pushNamed(RouteNames.deleteAccount),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.label,
    this.value,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.error : AppColors.ink;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: danger ? AppColors.error : AppColors.sub,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              if (value != null)
                Text(
                  value!,
                  style: const TextStyle(fontSize: 15, color: AppColors.sub),
                ),
              if (onTap != null && value == null)
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: AppColors.faint,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  DeleteReason? _reason;
  bool _confirmed = false;
  bool _submitting = false;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final done = await ref
          .read(authProvider.notifier)
          .deleteAccount(reason: _reason);
      if (!done && mounted) {
        _showMessage('본인 확인을 위해 로그인을 끝까지 진행해 주세요.');
      }
    } catch (e) {
      if (!mounted) return;
      _showMessage(e is LoginException ? e.message : friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = SocialProvider.fromName(
      ref.watch(authProvider).valueOrNull?.provider ?? '',
    );

    return Scaffold(
      appBar: AppBar(title: const Text('계정 삭제')),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  AppCard(
                    color: AppColors.errorSoft,
                    outlined: false,
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '삭제하기 전에 확인해 주세요',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: AppWeights.title,
                            color: AppColors.error,
                          ),
                        ),
                        SizedBox(height: 10),
                        _Bullet('삭제를 요청하면 바로 로그아웃되고 30일 뒤에 계정이 완전히 삭제돼요.'),
                        _Bullet('저장한 단어·문장과 복습 기록이 모두 사라지고 되돌릴 수 없어요.'),
                        _Bullet('연결된 소셜 계정과의 연결도 해제돼요.'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const SectionTitle('떠나시는 이유', trailing: '선택'),
                  const SizedBox(height: 10),
                  AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (final reason in DeleteReason.values)
                          _ChoiceRow(
                            label: reason.label,
                            selected: _reason == reason,
                            onTap: () => setState(
                              () => _reason = _reason == reason ? null : reason,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ChoiceRow(
                    label: '위 내용을 확인했고 계정을 삭제할게요',
                    selected: _confirmed,
                    checkbox: true,
                    onTap: () => setState(() => _confirmed = !_confirmed),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (provider != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        '본인 확인을 위해 ${provider.label} 로그인을 한 번 더 진행해요.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.sub,
                        ),
                      ),
                    ),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.error,
                      ),
                      onPressed: _confirmed && !_submitting ? _submit : null,
                      child: _submitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : const Text('계정 삭제하기'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '·  ',
            style: TextStyle(color: AppColors.ink, height: 1.5),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.ink,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.checkbox = false,
  });

  final String label;
  final bool selected;
  final bool checkbox;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    if (checkbox) {
      icon = selected
          ? Icons.check_box_rounded
          : Icons.check_box_outline_blank_rounded;
    } else {
      icon = selected
          ? Icons.radio_button_checked_rounded
          : Icons.radio_button_unchecked_rounded;
    }
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? AppColors.primary : AppColors.faint,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 15, color: AppColors.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
