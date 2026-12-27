import 'dart:async';
import 'package:bigg_boss_task_clash/main.dart';
import 'package:bigg_boss_task_clash/models/fighter_profile.dart';
import 'package:bigg_boss_task_clash/net/lan_multiplayer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('v3.0 Home screen shows 8 characters, difficulty, manual & Wi-Fi with zero overflow', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const TaskClashApp());
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('v3.0'), findsOneWidget);
    expect(find.text('EASY'), findsOneWidget);
    expect(find.text('PRO'), findsOneWidget);
    expect(find.text('LEGEND'), findsOneWidget);
    expect(find.text('MANUAL'), findsOneWidget);
    expect(find.text('WI-FI'), findsOneWidget);
    expect(find.text('SCOUTOP'), findsOneWidget);
    expect(find.text('YUNG DSA'), findsOneWidget);
    expect(find.text('QAZI'), findsOneWidget);
    expect(find.text('MC STAN'), findsOneWidget);

    // Select LEGEND difficulty and Yung DSA
    await tester.tap(find.text('LEGEND'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('YUNG DSA'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.textContaining('CIPHER RUSH'), findsWidgets);
    expect(find.textContaining('PUNE STORM'), findsWidgets);

    // Open Manual and inspect both tabs
    await tester.tap(find.text('MANUAL'));
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('PLAYER MANUAL'), findsOneWidget);
    await tester.tap(find.text('FIGHTERS & POWERS'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.textContaining('PWR:'), findsWidgets);
  });

  testWidgets('v3.0 2.5D tablet game launches cleanly with full-screen HUD and emotes', (tester) async {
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

    await tester.tap(find.text('EMOTE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('SYSTUMM!'), findsOneWidget);
    await tester.tap(find.textContaining('SYSTUMM!'));
    await tester.pump(const Duration(milliseconds: 120));
  });

  test('All 8 fighters have dual unique powers, researched dialogues, and voice profiles', () {
    expect(FighterProfile.roster.length, 8);
    final ids = FighterProfile.roster.map((p) => p.id).toSet();
    final powers = FighterProfile.roster.map((p) => p.specialPower).toSet();
    final ults = FighterProfile.roster.map((p) => p.ultimatePower).toSet();
    expect(ids.length, 8);
    expect(powers.length, 8);
    expect(ults.length, 8);
    for (final p in FighterProfile.roster) {
      expect(p.ultCooldown, greaterThan(p.powerCooldown));
      expect(p.powerCooldown, greaterThan(p.shoveCooldown));
      expect(p.introLine.isNotEmpty, true);
      expect(p.powerLine.isNotEmpty, true);
      expect(p.ultLine.isNotEmpty, true);
      expect(p.koLine.isNotEmpty, true);
      expect(p.winLine.isNotEmpty, true);
      expect(p.voicePitch, inInclusiveRange(0.6, 1.8));
      expect(p.voiceRate, inInclusiveRange(0.6, 1.6));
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

    client.send({'t': 'em', 'slot': 1, 'id': 'ptown'});
    host.send({'t': 'st', 'b': 2, 'r': 1});

    final fromClient = await hostGot.future.timeout(const Duration(seconds: 3));
    final fromHost = await clientGot.future.timeout(const Duration(seconds: 3));

    expect(fromClient['id'], 'ptown');
    expect(fromHost['b'], 2);

    client.close();
    host.close();
  });
}
