import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/router/router.dart';

class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconTileButton(
      icon: Icons.person_outline_rounded,
      tooltip: '설정',
      style: IconTileStyle.outline,
      onPressed: () => context.pushNamed(RouteNames.settings),
    );
  }
}
