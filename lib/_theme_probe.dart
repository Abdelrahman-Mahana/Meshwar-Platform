// Temporary probe: renders each shared primitive on the dark theme so the
// rendered surface colour of every primitive can be measured instead of eyed.
// Not part of the app; built with -t lib/_theme_probe.dart.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/mashwar_animations.dart';
import 'core/widgets/mashwar_badge.dart';
import 'core/widgets/mashwar_button.dart';
import 'core/widgets/mashwar_chip.dart';
import 'core/widgets/mashwar_skeleton.dart';
import 'core/widgets/mashwar_text_field.dart';
import 'state/settings_provider.dart';

const double cellHeight = 140;

void main() {
  runApp(
    ChangeNotifierProvider<SettingsProvider>(
      create: (_) => SettingsProvider(),
      child: const _ProbeApp(),
    ),
  );
}

class _ProbeApp extends StatelessWidget {
  const _ProbeApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: const _ProbePage(),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.child, this.pad = 16});
  final Widget child;
  final double pad;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: cellHeight,
      width: double.infinity,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: pad),
        child: child,
      ),
    );
  }
}

class _ProbePage extends StatelessWidget {
  const _ProbePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Cell(child: MashwarSectionCard(child: SizedBox(height: 60))),
          _Cell(child: MashwarHoverCard(child: SizedBox(height: 60))),
          _Cell(
            child: MashwarTextField(
              label: 'Field',
              hint: 'Type here',
              controller: null,
            ),
          ),
          _Cell(
            child: Align(
              alignment: Alignment.centerLeft,
              child: MashwarChip(label: 'Chip', isSelected: true),
            ),
          ),
          _Cell(
            child: Align(
              alignment: Alignment.centerLeft,
              child: MashwarBadge(type: BadgeType.verified),
            ),
          ),
          _Cell(
            child: Align(
              alignment: Alignment.centerLeft,
              child: MashwarButton(text: 'Primary', onPressed: () {}),
            ),
          ),
          _Cell(child: MashwarCardSkeleton()),
          _Cell(child: Card(child: SizedBox(height: 60))),
          _Cell(child: ListTile(title: Text('List tile'), subtitle: Text('row'))),
        ],
      ),
    );
  }
}
