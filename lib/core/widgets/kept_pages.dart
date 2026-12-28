import 'package:flutter/cupertino.dart';

/// Shows one page at a time. Each page is built on its first visit and then
/// kept, so its search, filters and scroll position survive switching.
class KeptPages extends StatefulWidget {
  const KeptPages({super.key, required this.index, required this.builders});

  final int index;
  final List<WidgetBuilder> builders;

  @override
  State<KeptPages> createState() => _KeptPagesState();
}

class _KeptPagesState extends State<KeptPages> {
  final _visited = <int>{};

  @override
  Widget build(BuildContext context) {
    _visited.add(widget.index);
    return IndexedStack(
      index: widget.index,
      sizing: StackFit.expand,
      children: [
        for (var i = 0; i < widget.builders.length; i++)
          _visited.contains(i)
              ? _KeptPage(
                  active: i == widget.index,
                  child: Builder(builder: widget.builders[i]),
                )
              : const SizedBox.shrink(),
      ],
    );
  }
}

class _KeptPage extends StatefulWidget {
  const _KeptPage({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_KeptPage> createState() => _KeptPageState();
}

class _KeptPageState extends State<_KeptPage> {
  // Pages share one route, so each needs its own primary scroll position.
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TickerMode(
    enabled: widget.active,
    child: ExcludeFocus(
      excluding: !widget.active,
      child: PrimaryScrollController(controller: _scroll, child: widget.child),
    ),
  );
}
