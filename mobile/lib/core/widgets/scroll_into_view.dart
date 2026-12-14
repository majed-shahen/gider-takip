import 'package:flutter/material.dart';

/// Scrolls the nearest list so [child] is visible once [active] becomes
/// true (a deep link from Bildirimler, task 45: an approval card, a budget
/// limit, "Her ay otomatik").
class ScrollIntoView extends StatefulWidget {
  const ScrollIntoView({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<ScrollIntoView> createState() => _ScrollIntoViewState();
}

class _ScrollIntoViewState extends State<ScrollIntoView> {
  @override
  void initState() {
    super.initState();
    if (widget.active) _scroll();
  }

  @override
  void didUpdateWidget(ScrollIntoView old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _scroll();
  }

  void _scroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 300),
        alignment: 0.1,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
