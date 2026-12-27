import 'dart:async';
import 'package:bigg_boss_task_clash/main.dart';
import 'package:bigg_boss_task_clash/models/fighter_profile.dart';
import 'package:bigg_boss_task_clash/net/lan_multiplayer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('v2.0 Home screen shows 8 real-life characters without overflow on phone', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const TaskClashApp());
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('BIGG BOSS: TASK CLASH'), findsOneWidget);
    expect(find.text('v2.0'), findsOneWidget);
    expect(find.text('SCOUTOP'), findsOneWidget);
    expect(find.text('MC STAN'), findsOneWidget);
    expect(find.text('YUNG DSA'), findsOneWidget);
    expect(find.text('QAZI'), findsOneWidget);
    expect(find.text('MUNAWAR'), findsOneWidget);
    expect(find.text('ELVISH'), findsOneWidget);
    expect(find.text('HINA'), findsOneWidget);
    expect(find.text('ABDU'), findsOneWidget);
    expect(find.text('WI-FI PLAY'), findsOneWidget);

    // Selecting MC Stan updates power callout
    await tester.tap(find.text('MC STAN'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('BASS DROP'), findsWidgets);

    // Open Wi-Fi lobby cleanly
    await tester.tap(find.text('WI-FI PLAY'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('HOST ROOM (P1 BLUE)'), findsOneWidget);
    expect(find.text('JOIN ROOM (P2 RED)'), findsOneWidget);
  });

  testWidgets('v2.0 Home screen and 2v2 split game run cleanly on tablet', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.getSize(find.byType(SafeArea)), const Size(1280, 800));
    expect(find.text('BLUE'), findsOneWidget);
    expect(find.text('RED'), findsOneWidget);
    expect(find.text('EMOTE'), findsOneWidget);

    // Tap EMOTE bar to verify quick reaction panel opens
    await tester.tap(find.text('EMOTE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('SYSTUMM!'), findsOneWidget);
    await tester.tap(find.textContaining('SYSTUMM!'));
    await tester.pump(const Duration(milliseconds: 120));
  });

  test('All 8 contestants have unique IDs, distinct powers, and valid stats', () {
    expect(FighterProfile.roster.length, 8);
    final ids = FighterProfile.roster.map((p) => p.id).toSet();
    final powers = FighterProfile.roster.map((p) => p.specialPower).toSet();
    expect(ids.length, 8);
    expect(powers.length, 8);
    for (final p in FighterProfile.roster) {
      expect(p.mass, greaterThan(0));
      expect(p.maxSpeed, greaterThan(0));
      expect(p.powerCooldown, greaterThan(p.shoveCooldown));
      expect(p.powerRadius, greaterThan(0));
    }
  });

  test('LAN multiplayer host/client loopback sends inputs and emotes', () async {
    final hostGot = Completer<Map<String, dynamic>>();
    final clientGot = Completer<Map<String, dynamic>>();

    final host = LanSession(
      isHost: true,
      onMessage: (msg) {
        if (msg['t'] == 'em' && !hostGot.isCompleted) hostGot.complete(msg);
      },
    );
    await host.startHost(
      hostName: 'SCOUTOP',
      mode: '1v1',
      hostProfileId: 'scoutop',
      port: 0,
      enableBeacon: false,
    );

    final client = LanSession(
      isHost: false,
      onMessage: (msg) {
        if (msg['t'] == 'st' && !clientGot.isCompleted) clientGot.complete(msg);
      },
    );
    await client.connectToHost('127.0.0.1', port: host.boundPort);

    client.send({'t': 'em', 'slot': 1, 'id': 'systumm'});
    host.send({'t': 'st', 'b': 1, 'r': 0});

    final fromClient = await hostGot.future.timeout(const Duration(seconds: 3));
    final fromHost = await clientGot.future.timeout(const Duration(seconds: 3));

    expect(fromClient['id'], 'systumm');
    expect(fromHost['b'], 1);

    client.close();
    host.close();
  });
}
