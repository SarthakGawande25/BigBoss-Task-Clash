import 'package:flutter/material.dart';

enum GameMode { oneVsOne, twoVsTwo }

enum ControlScheme { soloVsAi, splitTwoPlayer, lanMultiplayer }

enum NetworkRole { none, host, client }

enum DifficultyLevel { easy, pro, legendary }

extension DifficultyLevelX on DifficultyLevel {
  String get label {
    switch (this) {
      case DifficultyLevel.easy:
        return 'EASY';
      case DifficultyLevel.pro:
        return 'PRO';
      case DifficultyLevel.legendary:
        return 'LEGEND';
    }
  }

  String get sub {
    switch (this) {
      case DifficultyLevel.easy:
        return 'CHILL';
      case DifficultyLevel.pro:
        return 'HOUSEMATE';
      case DifficultyLevel.legendary:
        return 'FINALE AI';
    }
  }

  Color get color {
    switch (this) {
      case DifficultyLevel.easy:
        return const Color(0xFF39FF9E);
      case DifficultyLevel.pro:
        return const Color(0xFFFFC13B);
      case DifficultyLevel.legendary:
        return const Color(0xFFFF4263);
    }
  }
}

enum TeamSide { blue, red }

extension TeamSideX on TeamSide {
  String get label => this == TeamSide.blue ? 'BLUE' : 'RED';
  String get fullLabel => this == TeamSide.blue ? 'BLUE TEAM' : 'RED TEAM';

  Color get primary =>
      this == TeamSide.blue ? const Color(0xFF1CC8FF) : const Color(0xFFFF4263);

  Color get dark =>
      this == TeamSide.blue ? const Color(0xFF0A4E82) : const Color(0xFF8E1130);

  Color get glow =>
      this == TeamSide.blue ? const Color(0xFF5AE2FF) : const Color(0xFFFF7A91);

  TeamSide get opposite =>
      this == TeamSide.blue ? TeamSide.red : TeamSide.blue;
}

class QuickEmote {
  final String id;
  final String label;
  final String badge;
  final Color color;

  const QuickEmote({
    required this.id,
    required this.label,
    required this.badge,
    required this.color,
  });

  static const List<QuickEmote> list = [
    QuickEmote(id: 'systumm', label: 'SYSTUMM!', badge: '⚡', color: Color(0xFFFFD84D)),
    QuickEmote(id: 'ptown', label: 'P-TOWN!', badge: '💎', color: Color(0xFFFF68D0)),
    QuickEmote(id: 'jaghar', label: 'JA GHAR PE!', badge: '🔥', color: Color(0xFFFF8F36)),
    QuickEmote(id: 'trophy', label: 'I AM TROPHY!', badge: '🏆', color: Color(0xFF42E8FF)),
    QuickEmote(id: 'chalak', label: 'CHALAK BRO!', badge: '😎', color: Color(0xFF57FFAE)),
  ];

  static QuickEmote byId(String id) =>
      list.firstWhere((e) => e.id == id, orElse: () => list.first);
}

class MatchConfig {
  final GameMode mode;
  final ControlScheme controlScheme;
  final NetworkRole networkRole;
  final DifficultyLevel difficulty;
  final TeamSide p1Team;
  final String p1ProfileId;
  final String p2ProfileId;
  final String p1Name;
  final String p2Name;
  final bool hapticsEnabled;
  final bool sfxEnabled;
  final bool voiceEnabled;
  final int targetKos;

  const MatchConfig({
    this.mode = GameMode.oneVsOne,
    this.controlScheme = ControlScheme.soloVsAi,
    this.networkRole = NetworkRole.none,
    this.difficulty = DifficultyLevel.pro,
    this.p1Team = TeamSide.blue,
    this.p1ProfileId = 'scoutop',
    this.p2ProfileId = 'yungdsa',
    this.p1Name = 'PLAYER 1',
    this.p2Name = 'PLAYER 2',
    this.hapticsEnabled = true,
    this.sfxEnabled = true,
    this.voiceEnabled = true,
    this.targetKos = 3,
  });

  MatchConfig copyWith({
    GameMode? mode,
    ControlScheme? controlScheme,
    NetworkRole? networkRole,
    DifficultyLevel? difficulty,
    TeamSide? p1Team,
    String? p1ProfileId,
    String? p2ProfileId,
    String? p1Name,
    String? p2Name,
    bool? hapticsEnabled,
    bool? sfxEnabled,
    bool? voiceEnabled,
    int? targetKos,
  }) {
    return MatchConfig(
      mode: mode ?? this.mode,
      controlScheme: controlScheme ?? this.controlScheme,
      networkRole: networkRole ?? this.networkRole,
      difficulty: difficulty ?? this.difficulty,
      p1Team: p1Team ?? this.p1Team,
      p1ProfileId: p1ProfileId ?? this.p1ProfileId,
      p2ProfileId: p2ProfileId ?? this.p2ProfileId,
      p1Name: p1Name ?? this.p1Name,
      p2Name: p2Name ?? this.p2Name,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      voiceEnabled: voiceEnabled ?? this.voiceEnabled,
      targetKos: targetKos ?? this.targetKos,
    );
  }
}

class MatchStats {
  int blueScore = 0;
  int redScore = 0;
  int roundNumber = 1;
  int blueKos = 0;
  int redKos = 0;
  int shovesLanded = 0;
  int powersUsed = 0;
  int ultimatesUsed = 0;
  int emotesSent = 0;
  TeamSide? winner;

  void reset() {
    blueScore = 0;
    redScore = 0;
    roundNumber = 1;
    blueKos = 0;
    redKos = 0;
    shovesLanded = 0;
    powersUsed = 0;
    ultimatesUsed = 0;
    emotesSent = 0;
    winner = null;
  }
}
