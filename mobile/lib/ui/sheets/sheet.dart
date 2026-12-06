// Frame of SH-FINISH / SH-SETTINGS on the system modal popup route (screens.md «HIG vs» item 5, tokens §6):
// grabber, nav row, scrolling body; swipe down on grabber/nav, or on the body at its top, = cancel;
// expandable = medium ↔ large.

import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Opens [builder] as a bottom sheet over the scrim; one sheet at a time is up to the caller.
Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) => showCupertinoModalPopup<T>(
      context: context,
      barrierColor: AppColors.scrim,
      semanticsDismissible: true,
      builder: builder,
    );

class SheetFrame extends StatefulWidget {
  const SheetFrame({
    super.key,
    required this.nav,
    required this.body,
    this.footer,
    this.expandable = false,
    this.color = AppColors.surfaceElevated,
    this.label,
  });

  /// Row under the grabber («Отмена» … «Сохранить»).
  final Widget nav;
  final Widget body;

  /// Pinned under the scrolling body (primary action stays visible at any text size).
  final Widget? footer;

  /// false: height fits the content (medium); true: 50% ↔ large by grabber tap or swipe up.
  final bool expandable;
  final CupertinoDynamicColor color;

  /// Route name for VoiceOver.
  final String? label;

  @override
  State<SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<SheetFrame> {
  bool _large = false;
  double _drag = 0;

  void _close() => Navigator.of(context).pop();

  void _end(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final down = _drag > 80 || v > 700, up = _drag < -50 || v < -700;
    if (down && !(widget.expandable && _large)) return _close();
    setState(() {
      if (down) {
        _large = false;
      } else if (up && widget.expandable) {
        _large = true;
      }
      _drag = 0;
    });
  }

  /// HIG sheets: pulling the body down at its top drags the sheet like the grabber does. The body clamps,
  /// so that pull arrives as overscroll; a fling inside a scrolled body does not close the sheet.
  bool _onBodyScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
      setState(() => _drag -= n.overscroll);
    } else if (n is ScrollUpdateNotification && n.dragDetails != null && _drag > 0) {
      setState(() => _drag = (_drag + n.dragDetails!.delta.dy).clamp(0, double.infinity));
    } else if (n is ScrollEndNotification && _drag > 0) {
      _end(n.dragDetails ?? DragEndDetails(primaryVelocity: 0));
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final maxH = mq.size.height - mq.padding.top - 10;
    final still = MediaQuery.disableAnimationsOf(context);
    final grabber = Semantics(
      button: true,
      label: widget.expandable ? (_large ? 'Свернуть' : 'Развернуть') : 'Закрыть',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.expandable ? () => setState(() => _large = !_large) : _close,
        child: SizedBox(
          width: AppTouch.min,
          height: AppTouch.min,
          child: Center(
            child: Container(
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.controlBorder.resolveFrom(context),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: widget.label != null,
      explicitChildNodes: true,
      label: widget.label,
      child: Transform.translate(
        offset: Offset(0, _drag.clamp(0, double.infinity)),
        child: AnimatedContainer(
          duration: still ? Duration.zero : const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          height: widget.expandable ? (_large ? maxH : mq.size.height * 0.5) : null,
          constraints: BoxConstraints(maxHeight: maxH),
          decoration: BoxDecoration(
            color: widget.color.resolveFrom(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (d) => setState(() => _drag += d.delta.dy),
                onVerticalDragEnd: _end,
                child: Column(children: [grabber, widget.nav]),
              ),
              Flexible(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onBodyScroll,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                    padding: EdgeInsets.fromLTRB(
                      0,
                      0,
                      0,
                      widget.footer == null ? mq.padding.bottom + AppSpace.s5 : AppSpace.s4,
                    ),
                    child: widget.body,
                  ),
                ),
              ),
              if (widget.footer != null)
                Padding(
                  padding: EdgeInsets.only(bottom: mq.padding.bottom + AppSpace.s5),
                  child: widget.footer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plain text button of the nav row, ≥44pt.
class NavButton extends StatelessWidget {
  const NavButton(this.label, {super.key, required this.onPressed, this.bold = false});
  final String label;
  final VoidCallback? onPressed;
  final bool bold;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 2, // iOS bar buttons stop growing at large Dynamic Type sizes
    child: CupertinoButton(
      onPressed: onPressed,
      minimumSize: const Size(AppTouch.min, AppTouch.min),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
      pressedOpacity: 0.6,
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: AppText.body.copyWith(
          color: AppColors.accent
              .resolveFrom(context)
              .withValues(alpha: onPressed == null ? AppColors.disabledOpacity : 1),
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    ),
  );
}
