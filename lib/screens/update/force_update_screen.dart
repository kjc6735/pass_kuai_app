import 'package:flutter/material.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/model/app_version.dart';
import 'package:pass_kuai/theme/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';

class ForceUpdateScreen extends StatefulWidget {
  const ForceUpdateScreen({super.key, required this.release});

  final StoreRelease release;

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  bool _failed = false;

  Future<void> _openStore() async {
    final uri = Uri.tryParse(widget.release.storeUrl ?? '');
    final opened =
        uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final hasStore = widget.release.storeUrl != null;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: MessageView(
          icon: Icons.system_update_rounded,
          title: '새 버전이 나왔어요',
          body: hasStore && !_failed
              ? '계속 쓰려면 앱을 업데이트해 주세요.'
              : '계속 쓰려면 스토어에서 Pass Kuai를 찾아 업데이트해 주세요.',
          action: hasStore
              ? SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(label: '업데이트하기', onPressed: _openStore),
                )
              : null,
        ),
      ),
    );
  }
}
