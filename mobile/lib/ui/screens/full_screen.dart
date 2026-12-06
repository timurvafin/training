// Shared layout of the full-screen states (prototype `.full`) and the filled primary button.

import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Centered column with a large title; scrolls instead of overflowing at large Dynamic Type.
/// With a [footer] the column starts at the top and the footer is pinned above the bottom safe area
/// (thumb zone, like «Отправить» of SH-FINISH).
class FullScreen extends StatelessWidget {
  const FullScreen({super.key, required this.children, this.footer});
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final body = LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: (box.maxHeight - 2 * AppSpace.s8).clamp(0, double.infinity)),
          child: Align(
            alignment: footer == null ? Alignment.center : Alignment.topCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.s4), c],
              ],
            ),
          ),
        ),
      ),
    );
    final f = footer;
    return CupertinoPageScaffold(
      backgroundColor: AppColors.background.resolveFrom(context),
      child: SafeArea(
        child: f == null
            ? body
            : Column(children: [
                Expanded(child: body),
                Padding(padding: const EdgeInsets.fromLTRB(AppSpace.s6, 0, AppSpace.s6, AppSpace.s5), child: f),
              ]),
      ),
    );
  }
}

/// `largeTitle` bold, as the prototype's `h1`.
class FullTitle extends StatelessWidget {
  const FullTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(
          text,
          style: AppText.largeTitle.copyWith(fontWeight: FontWeight.w700, color: AppColors.label.resolveFrom(context)),
        ),
      );
}

/// Secondary body text under the title.
class FullText extends StatelessWidget {
  const FullText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppText.body.copyWith(color: AppColors.secondaryLabel.resolveFrom(context)));
}

/// 48pt status icon at the top of an error-like screen.
class FullIcon extends StatelessWidget {
  const FullIcon(this.icon, this.color, {super.key});
  final IconData icon;
  final CupertinoDynamicColor color;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Icon(icon, size: 48, color: color.resolveFrom(context)),
      );
}

/// The only prominent button of a screen/sheet: accent fill, 52pt, disabled = 30% opacity and inert.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.icon, required this.onPressed});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final on = AppColors.onAccent.resolveFrom(context);
    return Opacity(
      opacity: onPressed == null ? AppColors.disabledOpacity : 1,
      child: CupertinoButton.filled(
        onPressed: onPressed,
        color: AppColors.accent.resolveFrom(context),
        disabledColor: AppColors.accent.resolveFrom(context),
        foregroundColor: on,
        pressedOpacity: 0.6,
        minimumSize: const Size(double.infinity, AppTouch.primary),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s3),
        borderRadius: BorderRadius.circular(AppRadius.medium),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: AppTouch.iconSm, color: on), const SizedBox(width: AppSpace.s2)],
            Flexible(
              child: Text(label,
                  textAlign: TextAlign.center, style: AppText.headline.copyWith(color: on)),
            ),
          ],
        ),
      ),
    );
  }
}
