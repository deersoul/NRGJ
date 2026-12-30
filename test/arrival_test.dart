import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/planner.dart';
import 'package:nrgj/store.dart';
import 'package:nrgj/trip_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const complete = '도착 완료 · 다음 장소 뽑기';
  late Journal journal;
  late Trip trip;
  setUp(() async {
    loadCatalog();
    SharedPreferences.setMockInitialValues({});
    journal = Journal(
      await SharedPreferences.getInstance(),
      Planner(Random(15)),
    );
    trip = journal.planner.draw(
      Options()
        ..live = true
        ..budget = 500000,
      {},
    )!;
  });
  Future<void> show(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(home: TripPage(journal, trip, archive: false, active: false)),
    );
  }

  testWidgets('live mode can save, restore and reroll before arrival', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await show(t);
    expect(find.text('여행 시작'), findsNothing);
    expect(find.text(complete), findsOneWidget);
    await t.tap(find.byTooltip('코스 저장'));
    await t.pumpAndSettle();
    final restored = Journal(journal.prefs, Planner());
    expect(restored.saved.single.signature, trip.signature);
    expect(restored.saved.single.options.live, isTrue);
    expect(restored.active, isNull);
    await t.tap(find.text('다시 뽑기'));
    await t.pumpAndSettle();
    expect(find.text('여행 시작'), findsNothing);
    await t.tap(find.text(complete));
    await t.pump(const Duration(seconds: 1));
    expect(journal.active!.checked, 1);
    expect(
      journal.active!.stops.first.spot.id,
      isNot(trip.stops.first.spot.id),
    );
    expect(find.text('여행 시작'), findsNothing);
  });
  testWidgets('a fresh Journal resumes the last reroll before check-in', (
    t,
  ) async {
    expect(await journal.saveFirst(trip), isTrue);
    final restored = Journal(journal.prefs, Planner(Random(14)));
    expect(restored.active!.signature, trip.signature);
    expect(restored.visited, isEmpty);
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: TripPage(
          restored,
          restored.active!,
          archive: false,
          active: true,
        ),
      ),
    );
    expect(find.text('여행 시작'), findsNothing);
    await t.tap(find.text('다시 뽑기'));
    await t.pumpAndSettle();
    final reopened = Journal(journal.prefs, Planner());
    expect(reopened.active!.signature, isNot(trip.signature));
    expect(reopened.active!.signature, restored.active!.signature);
    expect(reopened.active!.checked, 0);
    expect(reopened.saved, isEmpty);
    expect(await reopened.saveFirst(trip), isFalse);
    reopened.closeTrip();
    final ended = Journal(journal.prefs, Planner());
    expect(ended.active, isNull);
    expect(ended.history, isEmpty);
  });

  testWidgets('double tapping does not check in at the next destination', (
    t,
  ) async {
    await show(t);
    await t.tap(find.text(complete));
    await t.pump();
    expect(trip.stops.length, 2);
    await t.tap(find.text(complete));
    await t.pump();
    expect(trip.checked, 1);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text(complete));
    await t.pump(const Duration(seconds: 1));
    expect(trip.checked, 2);
    expect(Journal(journal.prefs, Planner()).active!.checked, 2);
  });
  testWidgets('a preview cannot replace another active trip', (t) async {
    final other = journal.planner.draw(Options(), {})!;
    journal.active = other;
    await show(t);
    await t.tap(find.text(complete));
    await t.pumpAndSettle();
    expect(trip.checked, 0);
    expect(journal.active, same(other));
    expect(find.text('진행 중인 여행을 먼저 마쳐 주세요.'), findsOneWidget);
  });
  testWidgets('optional cost correction can exhaust the remaining budget', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await show(t);
    expect(find.text('여행 시작'), findsNothing);
    expect(journal.active, isNull);
    await t.tap(find.text('시간·비용 수정'));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(Arrival),
        matching: find.textContaining('장소 비용 :'),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), '555555');
    await t.tap(find.text('확인'));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(of: find.byType(Arrival), matching: find.text(complete)),
    );
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    expect(trip.checked, 1);
    expect(journal.active, same(trip));
    expect(trip.stops.single.placeCost, 555555);
    expect(find.text('여행 마치기'), findsOneWidget);
    expect(find.text(complete), findsNothing);
  });
  testWidgets('full route still starts explicitly', (t) async {
    trip = journal.planner.draw(Options(), {})!;
    await show(t);
    expect(find.text(complete), findsNothing);
    await t.tap(find.text('여행 시작'));
    await t.pumpAndSettle();
    expect(find.text('도착 확인'), findsOneWidget);
    expect(journal.active!.checked, 0);
  });
}
