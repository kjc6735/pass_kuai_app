import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/api/api_error.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/model/agreement.dart';
import 'package:pass_kuai/provider/agreement_repository_provider.dart';
import 'package:pass_kuai/provider/agreements_provider.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/theme/app_colors.dart';

class AgreementScreen extends ConsumerStatefulWidget {
  const AgreementScreen({super.key});

  @override
  ConsumerState<AgreementScreen> createState() => _AgreementScreenState();
}

class _AgreementScreenState extends ConsumerState<AgreementScreen> {
  final _checked = <String>{};
  bool _submitting = false;

  bool _allChecked(List<RequiredAgreement> items) =>
      items.isNotEmpty && items.every((e) => _checked.contains(e.type));

  void _toggleAll(List<RequiredAgreement> items) {
    setState(() {
      if (_allChecked(items)) {
        _checked.clear();
      } else {
        _checked.addAll(items.map((e) => e.type));
      }
    });
  }

  void _toggle(RequiredAgreement item) {
    setState(() {
      if (!_checked.remove(item.type)) _checked.add(item.type);
    });
  }

  Future<void> _submit(List<RequiredAgreement> items) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await ref.read(agreementRepositoryProvider).agree(items);
      await ref.read(authProvider.notifier).reloadUser();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final agreements = ref.watch(agreementsProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: agreements.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (e, _) => MessageView(
            icon: Icons.wifi_off_rounded,
            title: '약관을 불러오지 못했어요',
            body: friendlyErrorMessage(e),
            action: SoftButton(
              label: '다시 시도',
              onPressed: () => ref.invalidate(agreementsProvider),
            ),
          ),
          data: (items) => _buildBody(items),
        ),
      ),
    );
  }

  Widget _buildBody(List<RequiredAgreement> items) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          const PageHeader(subtitle: '시작하기 전에', title: '약관에 동의해 주세요'),
          const SizedBox(height: 24),
          AppCard(
            padding: EdgeInsets.zero,
            child: _CheckRow(
              label: '모두 동의해요',
              bold: true,
              checked: _allChecked(items),
              onTap: () => _toggleAll(items),
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final item in items)
                  _CheckRow(
                    label: '[필수] ${item.title}',
                    checked: _checked.contains(item.type),
                    onTap: () => _toggle(item),
                  ),
              ],
            ),
          ),
          const Spacer(),
          SizedBox(
            height: 56,
            child: PrimaryButton(
              label: '동의하고 시작하기',
              loading: _submitting,
              onPressed: _allChecked(items) ? () => _submit(items) : null,
            ),
          ),
          TextButton(
            onPressed: _submitting
                ? null
                : () => ref.read(authProvider.notifier).logout(),
            child: const Text(
              '다른 계정으로 로그인',
              style: TextStyle(color: AppColors.sub, fontSize: 14),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.checked,
    required this.onTap,
    this.bold = false,
  });

  final String label;
  final bool checked;
  final bool bold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(
            children: [
              Icon(
                checked
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 24,
                color: checked ? AppColors.primary : AppColors.faint,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: bold ? 17 : 15,
                    fontWeight: bold ? AppWeights.title : FontWeight.w500,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
