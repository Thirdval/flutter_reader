/// README claim: a placement never moves the list past its origin. In a
/// list shorter than the viewport, or for an item within its alignment
/// of the origin, a jump or an anchor rests the list at the origin, and
/// such an anchor means "the end": later height changes push in, never
/// out of the scroll range (Tendvine sweep P:S3-33, a jump into a room
/// shorter than the screen left the newest message behind the composer).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_reader/flutter_reader.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

void _expectInRange(WidgetTester tester, String when) {
  final p = _position(tester);
  expect(
    p.pixels,
    inInclusiveRange(p.minScrollExtent, p.maxScrollExtent),
    reason: when,
  );
}

/// The bottom edge of [id] in the 600 px window.
double _bottomOf(WidgetTester tester, String id) =>
    rows(tester).firstWhere((row) => row.$1 == id).$2 +
    rows(tester).firstWhere((row) => row.$1 == id).$3;

void main() {
  for (final reverse in [true, false]) {
    final mode = reverse ? 'reversed' : 'forward';
    for (final target in ['item_0', 'item_1', 'item_2']) {
      testWidgets('$mode, shorter than the viewport, anchored on $target', (
        tester,
      ) async {
        // Every row is taller than its 50 px estimate, so the first
        // layout corrects the rows before the target.
        final heights = <int, double>{0: 70, 1: 70, 2: 70};
        final inset = ValueNotifier<double>(4);
        final controller = controllerOf(items(3));
        final scroll = ScrollController();
        final placed = <String>[];
        // The composer's dock: under the newest item in both directions.
        final dock = SliverToBoxAdapter(
          child: ValueListenableBuilder<double>(
            valueListenable: inset,
            builder: (_, height, _) => SizedBox(height: height),
          ),
        );
        // A header above the oldest item.
        const top = SliverToBoxAdapter(child: SizedBox(height: 40));
        Widget build() => host(
          controller,
          scroll,
          reverse: reverse,
          anchor: ReaderAnchor(id: target, alignment: 0.7),
          onAnchorPlaced: placed.add,
          heightOf: (item) => heights[item.n]!,
          leadingSlivers: [reverse ? dock : top],
          trailingSlivers: [reverse ? top : dock],
        );

        // The newest item (item_2) sits whole above the dock.
        void expectNewestAboveDock(String when) {
          expect(
            _bottomOf(tester, 'item_2'),
            lessThanOrEqualTo(600 - inset.value),
            reason: when,
          );
        }

        await tester.pumpWidget(build());
        await tester.pump();
        _expectInRange(tester, 'placed');
        expect(_position(tester).pixels, 0, reason: 'rests at the origin');
        expect(placed, [target], reason: 'the host highlight fires');
        expectNewestAboveDock('placed');

        // The dock's inset arrives after the first frame.
        inset.value = 60;
        await tester.pump();
        _expectInRange(tester, 'inset');
        expect(_position(tester).pixels, 0, reason: 'inset');
        expectNewestAboveDock('inset');

        // Reactions grow the newest and the oldest item.
        heights[2] = 110;
        heights[0] = 100;
        await tester.pumpWidget(build());
        await tester.pump();
        _expectInRange(tester, 'grown');
        expect(_position(tester).pixels, 0, reason: 'grown');
        expectNewestAboveDock('grown');
        await tester.pumpAndSettle();
        expect(_position(tester).pixels, 0, reason: 'grown, at rest');

        // The middle item grows past the viewport: the list scrolls now,
        // and a drag toward the oldest item stays where it was let go.
        heights[1] = 400;
        await tester.pumpWidget(build());
        await tester.pump();
        _expectInRange(tester, 'overflowing');
        expect(_position(tester).pixels, 0, reason: 'overflowing');
        // In reverse the origin is the newest end; forward, the oldest.
        if (reverse) expectNewestAboveDock('overflowing');
        await tester.drag(
          find.byType(Scrollable),
          Offset(0, reverse ? 50 : -50),
        );
        await tester.pumpAndSettle();
        _expectInRange(tester, 'dragged');
        expect(_position(tester).pixels, closeTo(50, 1), reason: 'dragged');
        expect(placed, [target], reason: 'placed once');
        inset.dispose();
        controller.dispose();
        scroll.dispose();
      });
    }
  }

  testWidgets('an anchor within its alignment of the end means the end', (
    tester,
  ) async {
    final heights = <int, double>{};
    final controller = controllerOf(items(100));
    final scroll = ScrollController();
    final placed = <String>[];
    Widget build() => host(
      controller,
      scroll,
      reverse: true,
      anchor: const ReaderAnchor(id: 'item_98', alignment: 0.7),
      onAnchorPlaced: placed.add,
      heightOf: (item) => heights[item.n] ?? 50,
    );
    await tester.pumpWidget(build());
    await tester.pump();
    expect(pixels(tester), 0);
    expect(placed, ['item_98']);
    expect(bottomOfScreen(tester), ('item_99', 550.0));
    // Reactions grow the newest message: it stays flush with the end
    // rather than the anchor holding and pushing it off the screen.
    heights[99] = 90;
    await tester.pumpWidget(build());
    await tester.pump();
    expect(pixels(tester), 0);
    expect(bottomOfScreen(tester), ('item_99', 510.0));
    // A new message pushes in.
    controller.setItems([...controller.items, const Item(100)]);
    await tester.pump();
    await tester.pump();
    expect(pixels(tester), 0);
    expect(bottomOfScreen(tester), ('item_100', 550.0));
    controller.dispose();
    scroll.dispose();
  });

  testWidgets('a jump in a list that fits stays in range', (tester) async {
    for (final reverse in [false, true]) {
      // 500 px of rows in a 600 px window: the last row's leading edge at
      // the top would need 450 px of a 0 px range.
      final controller = controllerOf(items(10));
      final scroll = ScrollController();
      await tester.pumpWidget(host(controller, scroll, reverse: reverse));
      await tester.pump();
      for (final id in ['item_9', 'item_0', 'item_5']) {
        controller.jumpToId(id);
        await tester.pump();
        _expectInRange(tester, '$id, reverse $reverse');
        expect(pixels(tester), 0, reason: '$id, reverse $reverse');
      }
      controller.dispose();
      scroll.dispose();
    }
  });
}
