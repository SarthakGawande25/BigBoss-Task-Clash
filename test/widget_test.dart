import 'package:bigg_boss_task_clash/main.dart';
import 'package:bigg_boss_task_clash/models/fighter_profile.dart';
import 'package:bigg_boss_task_clash/models/game_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Home screen renders cleanly on compact landscape phone', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const TaskClashApp());
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('BIGG BOSS: TASK CLASH'), findsOneWidget);
    expect(find.text('1v1'), findsOneWidget);
    expect(find.text('2v2'), findsOneWidget);
    expect(find.text('2P SPLIT'), findsOneWidget);
    expect(find.text('START TASK'), findsOneWidget);

    // Switch to 2v2 and 2P Split and verify P1/P2 selector slots appear
    await tester.tap(find.text('2v2'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('2P SPLIT'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('P1 BLUE'), findsOneWidget);
    expect(find.text('P2 RED'), findsOneWidget);
  });

  testWidgets('Home screen renders cleanly on tablet landscape', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const TaskClashApp());
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('BIGG BOSS: TASK CLASH'), findsOneWidget);
    expect(find.text('START TASK'), findsOneWidget);
  });

  testWidgets('Launching 2v2 split game ticks cleanly with no errors', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const TaskClashApp());
    await tester.pump(const Duration(milliseconds: 150));

    await tester.tap(find.text('2v2'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('2P SPLIT'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('START TASK'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('BLUE'), findsOneWidget);
    expect(find.text('RED'), findsOneWidget);
    expect(find.text('R1'), findsOneWidget);
  });

  test('Fighter roster has unique IDs and valid physics parameters', () {
    final ids = FighterProfile.roster.map((p) => p.id).toSet();
    expect(ids.length, FighterProfile.roster.length);
    for (final p in FighterProfile.roster) {
      expect(p.mass, greaterThan(0));
      expect(p.maxSpeed, greaterThan(0));
      expect(p.shoveCooldown, greaterThan(0));
      expect(p.micCooldown, greaterThan(p.shoveCooldown));
      expect(p.micRadius, greaterThan(0));
    }
    expect(TeamSide.blue.opposite, TeamSide.red);
  });
}
