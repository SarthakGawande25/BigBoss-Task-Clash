import 'package:flutter/material.dart';

enum AvatarStyle {
  captainCrown,
  dramaShades,
  tankHeadband,
  sprinterVisor,
  strategistSpecs,
  showstopperStar,
}

class FighterProfile {
  final String id;
  final String name;
  final String shortTag;
  final String role;
  final AvatarStyle avatarStyle;
  final Color accent;
  final Color skinTone;
  final Color hairColor;

  // Physics & ability stats
  final double maxSpeed;
  final double mass;
  final double dashSpeed;
  final double shovePower;
  final double shoveCooldown;
  final double micRadius;
  final double micPower;
  final double micCooldown;

  // Display bars (1..5)
  final int speedRating;
  final int powerRating;
  final int weightRating;
  final int micRating;

  const FighterProfile({
    required this.id,
    required this.name,
    required this.shortTag,
    required this.role,
    required this.avatarStyle,
    required this.accent,
    required this.skinTone,
    required this.hairColor,
    required this.maxSpeed,
    required this.mass,
    required this.dashSpeed,
    required this.shovePower,
    required this.shoveCooldown,
    required this.micRadius,
    required this.micPower,
    required this.micCooldown,
    required this.speedRating,
    required this.powerRating,
    required this.weightRating,
    required this.micRating,
  });

  static const List<FighterProfile> roster = [
    FighterProfile(
      id: 'captain',
      name: 'CAPTAIN',
      shortTag: 'CAP',
      role: 'Balanced Task Leader',
      avatarStyle: AvatarStyle.captainCrown,
      accent: Color(0xFFFFC947),
      skinTone: Color(0xFFE0A373),
      hairColor: Color(0xFF1F162A),
      maxSpeed: 230,
      mass: 1.05,
      dashSpeed: 540,
      shovePower: 340,
      shoveCooldown: 1.75,
      micRadius: 118,
      micPower: 430,
      micCooldown: 4.5,
      speedRating: 4,
      powerRating: 4,
      weightRating: 3,
      micRating: 3,
    ),
    FighterProfile(
      id: 'drama',
      name: 'DRAMA QUEEN',
      shortTag: 'DRM',
      role: 'Huge Mic Drop Blast',
      avatarStyle: AvatarStyle.dramaShades,
      accent: Color(0xFFFF68D0),
      skinTone: Color(0xFFE6AC80),
      hairColor: Color(0xFF2D1228),
      maxSpeed: 222,
      mass: 0.96,
      dashSpeed: 515,
      shovePower: 310,
      shoveCooldown: 1.85,
      micRadius: 146,
      micPower: 495,
      micCooldown: 4.2,
      speedRating: 3,
      powerRating: 3,
      weightRating: 2,
      micRating: 5,
    ),
    FighterProfile(
      id: 'tank',
      name: 'THE TANK',
      shortTag: 'TNK',
      role: 'Heavy Bouncer Mass',
      avatarStyle: AvatarStyle.tankHeadband,
      accent: Color(0xFFFF8F3F),
      skinTone: Color(0xFFC8875B),
      hairColor: Color(0xFF141118),
      maxSpeed: 196,
      mass: 1.38,
      dashSpeed: 495,
      shovePower: 410,
      shoveCooldown: 2.0,
      micRadius: 116,
      micPower: 455,
      micCooldown: 4.9,
      speedRating: 2,
      powerRating: 5,
      weightRating: 5,
      micRating: 3,
    ),
    FighterProfile(
      id: 'sprinter',
      name: 'SPEEDSTER',
      shortTag: 'SPD',
      role: 'Fast Edge Darts',
      avatarStyle: AvatarStyle.sprinterVisor,
      accent: Color(0xFF39FFBE),
      skinTone: Color(0xFFD99A6C),
      hairColor: Color(0xFF221A24),
      maxSpeed: 262,
      mass: 0.86,
      dashSpeed: 605,
      shovePower: 300,
      shoveCooldown: 1.4,
      micRadius: 108,
      micPower: 400,
      micCooldown: 4.4,
      speedRating: 5,
      powerRating: 3,
      weightRating: 2,
      micRating: 3,
    ),
    FighterProfile(
      id: 'strategist',
      name: 'MASTERMIND',
      shortTag: 'MND',
      role: 'Rapid Cooldowns',
      avatarStyle: AvatarStyle.strategistSpecs,
      accent: Color(0xFFA78BFF),
      skinTone: Color(0xFFDFAD83),
      hairColor: Color(0xFF1A1526),
      maxSpeed: 228,
      mass: 0.98,
      dashSpeed: 530,
      shovePower: 325,
      shoveCooldown: 1.45,
      micRadius: 128,
      micPower: 435,
      micCooldown: 3.6,
      speedRating: 4,
      powerRating: 3,
      weightRating: 3,
      micRating: 4,
    ),
    FighterProfile(
      id: 'showstopper',
      name: 'SHOWSTOPPER',
      shortTag: 'SHW',
      role: 'Knockout Shove Force',
      avatarStyle: AvatarStyle.showstopperStar,
      accent: Color(0xFFFFEA59),
      skinTone: Color(0xFFD19368),
      hairColor: Color(0xFF24161D),
      maxSpeed: 218,
      mass: 1.16,
      dashSpeed: 565,
      shovePower: 425,
      shoveCooldown: 1.85,
      micRadius: 122,
      micPower: 465,
      micCooldown: 4.6,
      speedRating: 3,
      powerRating: 5,
      weightRating: 4,
      micRating: 4,
    ),
  ];

  static FighterProfile byId(String id) {
    return roster.firstWhere((p) => p.id == id, orElse: () => roster.first);
  }
}
