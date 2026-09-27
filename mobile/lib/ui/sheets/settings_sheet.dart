// SH-SETTINGS ⚙ (R-SET-UI-1…3, R-TMR-7, R-SEL-6): plan (applied by «Сохранить»), rest signal switch (at once),
// «Уведомления выключены — открыть Настройки» when denied, build line. Medium ↔ large; swipe = cancel.

import 'package:flutter/cupertino.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app/controller.dart';
import '../../platform/rest_notifier.dart';
import '../theme.dart';
import 'sheet.dart';

/// Build: `--dart-define=GIT_SHA=$(git rev-parse --short HEAD) --dart-define=BUILD_TIME="$(date '+%d.%m.%Y %H:%M')"`.
const _gitSha = String.fromEnvironment('GIT_SHA');
const _buildTime = String.fromEnvironment('BUILD_TIME');

/// Completes after the sheet closes and, on «Сохранить» with another plan, after the switch.
Future<void> showSettingsSheet(BuildContext context, AppController controller) async {
  final plan = await showAppSheet<String>(context, (_) => _SettingsSheet(controller));
  if (plan != null && plan != controller.plan.name) await controller.selectPlan(plan);
}

/// «Версия 1.0.0 (12) · 2126875 · 27.09.2026 14:02»; absent parts are skipped.
String buildLine(PackageInfo? info) => [
      if (info != null) 'Версия ${info.version} (${info.buildNumber})',
      if (_gitSha.isNotEmpty) _gitSha,
      if (_buildTime.isNotEmpty) _buildTime,
    ].join(' · ');

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet(this.controller);
  final AppController controller;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late String _plan = widget.controller.plan.name;
  final _info = PackageInfo.fromPlatform().then<PackageInfo?>((i) => i, onError: (_) => null);
  late final Future<bool> _denied = switch (widget.controller.notifier) {
    NotificationPermission p => p.denied().catchError((_) => false),
    _ => Future.value(false),
  };

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final label2 = AppColors.secondaryLabel.resolveFrom(context);
    final foot = AppText.footnote.copyWith(color: label2);
    Widget groupTitle(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s6, AppSpace.s4, AppSpace.s2),
          child: Semantics(header: true, child: Text(t.toUpperCase(), style: foot)),
        );
    Widget footnote(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s2, AppSpace.s4, 0),
          child: Text(t, style: foot),
        );
    return SheetFrame(
      label: 'Настройки',
      expandable: true,
      color: AppColors.background,
      nav: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
        child: Builder(builder: (context) {
          final title = Semantics(
            header: true,
            child: Text('Настройки',
                textAlign: TextAlign.center,
                style: AppText.headline.copyWith(color: AppColors.label.resolveFrom(context))),
          );
          final cancel = NavButton('Отмена', onPressed: () => Navigator.of(context).pop());
          final save = NavButton('Сохранить',
              bold: true, onPressed: _plan == c.plan.name ? null : () => Navigator.of(context).pop(_plan));
          // Large Dynamic Type: the title gets its own line under the buttons (prototype `.xl .sh-nav`).
          if (MediaQuery.textScalerOf(context).scale(17) > 17 * 1.3) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                // Never wrap: each button shrinks to fit its half if the two do not fit one line.
                Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: cancel)),
                Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: save)),
              ]),
              Padding(padding: const EdgeInsets.only(bottom: AppSpace.s2), child: title),
            ]);
          }
          return Row(children: [cancel, Expanded(child: title), save]);
        }),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            groupTitle('План'),
            _Group([
              for (final p in c.plans)
                _Row(
                  onTap: () => setState(() => _plan = p),
                  checked: p == _plan,
                  title: Text(p, style: AppText.body.copyWith(color: AppColors.label.resolveFrom(context))),
                  trailing: p == _plan
                      ? Icon(CupertinoIcons.checkmark_alt, size: AppTouch.iconMd, color: AppColors.accent.resolveFrom(context))
                      : null,
                ),
            ]),
            footnote('План применится после «Сохранить».'),
            groupTitle('Отдых'),
            FutureBuilder<bool>(
              future: _denied,
              builder: (context, denied) => _Group([
                _Row(
                  onTap: () => c.setMuted(!c.muted),
                  toggled: !c.muted,
                  title: Text('Сигнал окончания отдыха',
                      style: AppText.body.copyWith(color: AppColors.label.resolveFrom(context))),
                  trailing: ExcludeSemantics(
                    child: CupertinoSwitch(
                      value: !c.muted,
                      activeTrackColor: AppColors.success.resolveFrom(context),
                      onChanged: (v) => c.setMuted(!v),
                    ),
                  ),
                ),
                if (denied.data == true)
                  _Row(
                    onTap: () => (c.notifier as NotificationPermission).openSettings(),
                    title: Text('Уведомления выключены — открыть Настройки',
                        style: AppText.body.copyWith(color: AppColors.accent.resolveFrom(context))),
                    trailing: Icon(CupertinoIcons.arrow_up_right_square, size: AppTouch.iconMd, color: AppColors.accent.resolveFrom(context)),
                  ),
              ]),
            ),
            footnote('Звук и вибрация в конце отдыха; при заблокированном экране — уведомление.'),
            const SizedBox(height: AppSpace.s8),
            FutureBuilder<PackageInfo?>(
              future: _info,
              builder: (context, info) => Text(
                buildLine(info.data),
                textAlign: TextAlign.center,
                style: AppText.caption2.copyWith(color: AppColors.tertiaryLabel.resolveFrom(context)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.rows);
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final sep = AppColors.separator.resolveFrom(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: ColoredBox(
        color: AppColors.surface.resolveFrom(context),
        child: Column(children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) Padding(padding: const EdgeInsetsDirectional.only(start: AppSpace.s4), child: Container(height: 0.5, color: sep)),
            r,
          ],
        ]),
      ),
    );
  }
}

/// Grouped row ≥44pt; [checked] = radio item, [toggled] = switch.
class _Row extends StatelessWidget {
  const _Row({required this.onTap, required this.title, this.trailing, this.checked, this.toggled});
  final VoidCallback onTap;
  final Widget title;
  final Widget? trailing;
  final bool? checked, toggled;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: checked == null && toggled == null,
          inMutuallyExclusiveGroup: checked != null,
          checked: checked,
          toggled: toggled,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s2),
                child: Row(children: [
                  Expanded(child: title),
                  if (trailing != null) ...[const SizedBox(width: AppSpace.s3), trailing!],
                ]),
              ),
            ),
          ),
        ),
      );
}
