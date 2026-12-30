import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nrgj/android_launch.dart';
import 'package:nrgj/catalog.dart';
import 'package:nrgj/main.dart';
import 'package:nrgj/planner.dart';
import 'package:nrgj/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final notice = find.text('뒤로 가기를 한 번 더 누르면 종료돼요.');
  late Journal journal;
  late int exits;

  Future<void> launch(WidgetTester t) async {
    loadCatalog();
    SharedPreferences.setMockInitialValues({});
    journal = Journal(await SharedPreferences.getInstance(), Planner())
      ..needsOrigin = false;
    exits = 0;
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') exits++;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(TravelApp.android(load: () async => journal));
    await t.pump();
  }

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await t.pump();
  }

  testWidgets('intro lasts two seconds and does not remain on the back stack', (
    t,
  ) async {
    await launch(t);
    expect(find.byType(TripIntro), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1999));
    expect(find.byType(Home), findsNothing);
    await t.pump(const Duration(milliseconds: 1));
    await t.pump();
    expect(find.byType(Home), findsOneWidget);
    expect(find.byType(TripIntro), findsNothing);
    await back(t);
    expect(exits, 0);
    expect(notice, findsOneWidget);
    expect(t.getCenter(notice).dx, closeTo(195, 1));
    expect(t.getCenter(notice).dy, greaterThan(600));
    await t.pump(const Duration(milliseconds: 1900));
    await back(t);
    expect(exits, 1);
    expect(notice, findsNothing);
  });

  testWidgets('expiry and backgrounding each clear the first back press', (
    t,
  ) async {
    await launch(t);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    await back(t);
    await t.pump(const Duration(seconds: 2));
    expect(notice, findsNothing);
    await back(t);
    expect(exits, 0);
    expect(notice, findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(notice, findsNothing);
    await back(t);
    expect(exits, 0);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('back on options returns to the app, never exits', (t) async {
    await launch(t);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    await back(t);
    await t.tap(find.text('조건 변경'));
    await t.pumpAndSettle();
    expect(find.byType(Home), findsNothing);
    await back(t);
    await t.pumpAndSettle();
    expect(find.byType(Home), findsOneWidget);
    expect(notice, findsNothing);
    await back(t);
    expect(exits, 0);
    expect(notice, findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a slow load does not restart the timer or mount Home early', (
    t,
  ) async {
    final initial = Completer<Journal>();
    await t.pumpWidget(TravelApp.android(load: () => initial.future));
    await t.pump(const Duration(seconds: 3));
    expect(find.byType(TripIntro), findsOneWidget);
    loadCatalog();
    SharedPreferences.setMockInitialValues({});
    initial.complete(
      Journal(await SharedPreferences.getInstance(), Planner())
        ..needsOrigin = false,
    );
    await t.pumpAndSettle();
    expect(find.byType(Home), findsOneWidget);
  });
}
