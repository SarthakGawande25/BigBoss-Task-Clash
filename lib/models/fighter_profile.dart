import 'package:flutter/material.dart';

enum AvatarStyle {
  scoutHeadset,
  stanDreads,
  dsaCap,
  qaziAviators,
  munawarSpecs,
  elvishShades,
  hinaCrown,
  abduHeadband,
}

enum SpecialPower {
  clutchEmp,      // ScoutOP: radial EMP blast + slows/stuns rivals
  bassDrop,       // MC Stan: massive double shockwave with high ring-out force
  cipherRush,     // Yung Dsa: blazing armor dash-burst that blasts anyone in path
  magnetCharm,    // Qazi: vortex pull-in then explosive outward fling
  roastWave,      // Munawar: piercing directional cone shockwave + slow
  systummSlam,    // Elvish: heavy tremor slam + brief knockback shield
  starlightSpin,  // Hina: whirling 360° aura deflecting dashes & pushing rivals
  turboBounce,    // Abdu: hyper-speed ricochet surge with ultra-fast recovery
}

class FighterProfile {
  final String id;
  final String name;
  final String shortTag;
  final String role;
  final String powerName;
  final String powerShort;
  final String powerDesc;
  final SpecialPower specialPower;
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
  final double powerRadius;
  final double powerForce;
  final double powerCooldown;

  // Display bars (1..5)
  final int speedRating;
  final int powerRating;
  final int weightRating;
  final int specialRating;

  const FighterProfile({
    required this.id,
    required this.name,
    required this.shortTag,
    required this.role,
    required this.powerName,
    required this.powerShort,
    required this.powerDesc,
    required this.specialPower,
    required this.avatarStyle,
    required this.accent,
    required this.skinTone,
    required this.hairColor,
    required this.maxSpeed,
    required this.mass,
    required this.dashSpeed,
    required this.shovePower,
    required this.shoveCooldown,
    required this.powerRadius,
    required this.powerForce,
    required this.powerCooldown,
    required this.speedRating,
    required this.powerRating,
    required this.weightRating,
    required this.specialRating,
  });

  static const List<FighterProfile> roster = [
    FighterProfile(
      id: 'scoutop',
      name: 'SCOUTOP',
      shortTag: 'SCT',
      role: 'Pro Gamer Tactician',
      powerName: 'CLUTCH EMP',
      powerShort: 'EMP',
      powerDesc: 'Stuns & slows rivals in a sharp shock burst',
      specialPower: SpecialPower.clutchEmp,
      avatarStyle: AvatarStyle.scoutHeadset,
      accent: Color(0xFF39FF9E),
      skinTone: Color(0xFFDDA173),
      hairColor: Color(0xFF1A1520),
      maxSpeed: 238,
      mass: 1.00,
      dashSpeed: 575,
      shovePower: 365,
      shoveCooldown: 1.55,
      powerRadius: 126,
      powerForce: 390,
      powerCooldown: 4.3,
      speedRating: 4,
      powerRating: 4,
      weightRating: 3,
      specialRating: 5,
    ),
    FighterProfile(
      id: 'mcstan',
      name: 'MC STAN',
      shortTag: 'STN',
      role: 'Drip & Bass King',
      powerName: 'BASS DROP',
      powerShort: 'BASS',
      powerDesc: 'Huge double sub-bass wave for massive KOs',
      specialPower: SpecialPower.bassDrop,
      avatarStyle: AvatarStyle.stanDreads,
      accent: Color(0xFFFF68D0),
      skinTone: Color(0xFFD39468),
      hairColor: Color(0xFF140E1A),
      maxSpeed: 218,
      mass: 0.98,
      dashSpeed: 520,
      shovePower: 325,
      shoveCooldown: 1.85,
      powerRadius: 158,
      powerForce: 545,
      powerCooldown: 4.8,
      speedRating: 3,
      powerRating: 3,
      weightRating: 3,
      specialRating: 5,
    ),
    FighterProfile(
      id: 'yungdsa',
      name: 'YUNG DSA',
      shortTag: 'DSA',
      role: 'Hip-Hop Speedster',
      powerName: 'CIPHER RUSH',
      powerShort: 'RUSH',
      powerDesc: 'Blazing fire dash with brief knockback armor',
      specialPower: SpecialPower.cipherRush,
      avatarStyle: AvatarStyle.dsaCap,
      accent: Color(0xFFFF8F36),
      skinTone: Color(0xFFD99A6E),
      hairColor: Color(0xFF1E1418),
      maxSpeed: 256,
      mass: 0.94,
      dashSpeed: 615,
      shovePower: 355,
      shoveCooldown: 1.45,
      powerRadius: 112,
      powerForce: 455,
      powerCooldown: 4.0,
      speedRating: 5,
      powerRating: 4,
      weightRating: 2,
      specialRating: 4,
    ),
    FighterProfile(
      id: 'qazi',
      name: 'QAZI',
      shortTag: 'QAZ',
      role: 'Smooth Mind-Gamer',
      powerName: 'MAGNET CHARM',
      powerShort: 'PULL',
      powerDesc: 'Pulls rivals in, then flings them toward the edge',
      specialPower: SpecialPower.magnetCharm,
      avatarStyle: AvatarStyle.qaziAviators,
      accent: Color(0xFF42E8FF),
      skinTone: Color(0xFFE0A579),
      hairColor: Color(0xFF1D1524),
      maxSpeed: 230,
      mass: 1.02,
      dashSpeed: 540,
      shovePower: 340,
      shoveCooldown: 1.70,
      powerRadius: 152,
      powerForce: 515,
      powerCooldown: 4.6,
      speedRating: 4,
      powerRating: 3,
      weightRating: 3,
      specialRating: 5,
    ),
    FighterProfile(
      id: 'munawar',
      name: 'MUNAWAR',
      shortTag: 'MNW',
      role: 'Shayari Strategist',
      powerName: 'ROAST WAVE',
      powerShort: 'ROAST',
      powerDesc: 'Piercing sonic cone forward that slows targets',
      specialPower: SpecialPower.roastWave,
      avatarStyle: AvatarStyle.munawarSpecs,
      accent: Color(0xFFA78BFF),
      skinTone: Color(0xFFDCAE84),
      hairColor: Color(0xFF181322),
      maxSpeed: 228,
      mass: 1.00,
      dashSpeed: 530,
      shovePower: 335,
      shoveCooldown: 1.50,
      powerRadius: 175,
      powerForce: 520,
      powerCooldown: 3.6,
      speedRating: 4,
      powerRating: 3,
      weightRating: 3,
      specialRating: 4,
    ),
    FighterProfile(
      id: 'elvish',
      name: 'ELVISH',
      shortTag: 'ELV',
      role: 'Systumm Heavyweight',
      powerName: 'SYSTUMM SLAM',
      powerShort: 'SLAM',
      powerDesc: 'Heavy tremor blast + armor shield immunity',
      specialPower: SpecialPower.systummSlam,
      avatarStyle: AvatarStyle.elvishShades,
      accent: Color(0xFFFFD84D),
      skinTone: Color(0xFFD59668),
      hairColor: Color(0xFF19131C),
      maxSpeed: 202,
      mass: 1.40,
      dashSpeed: 505,
      shovePower: 430,
      shoveCooldown: 1.95,
      powerRadius: 132,
      powerForce: 505,
      powerCooldown: 4.9,
      speedRating: 2,
      powerRating: 5,
      weightRating: 5,
      specialRating: 4,
    ),
    FighterProfile(
      id: 'hina',
      name: 'HINA',
      shortTag: 'HIN',
      role: 'Stage Showstopper',
      powerName: 'STAR SPIN',
      powerShort: 'SPIN',
      powerDesc: 'Whirling aura that deflects dashes & throws rivals',
      specialPower: SpecialPower.starlightSpin,
      avatarStyle: AvatarStyle.hinaCrown,
      accent: Color(0xFFFF88E8),
      skinTone: Color(0xFFE9B186),
      hairColor: Color(0xFF2B1228),
      maxSpeed: 236,
      mass: 0.96,
      dashSpeed: 555,
      shovePower: 345,
      shoveCooldown: 1.65,
      powerRadius: 124,
      powerForce: 465,
      powerCooldown: 4.1,
      speedRating: 4,
      powerRating: 4,
      weightRating: 2,
      specialRating: 4,
    ),
    FighterProfile(
      id: 'abdu',
      name: 'ABDU',
      shortTag: 'ABD',
      role: 'Pocket Rocket',
      powerName: 'TURBO BOUNCE',
      powerShort: 'TURBO',
      powerDesc: 'Hyper ricochet surge with fastest cooldowns',
      specialPower: SpecialPower.turboBounce,
      avatarStyle: AvatarStyle.abduHeadband,
      accent: Color(0xFFFFEB59),
      skinTone: Color(0xFFE3A87C),
      hairColor: Color(0xFF26181A),
      maxSpeed: 266,
      mass: 0.88,
      dashSpeed: 625,
      shovePower: 380,
      shoveCooldown: 1.30,
      powerRadius: 108,
      powerForce: 440,
      powerCooldown: 3.4,
      speedRating: 5,
      powerRating: 4,
      weightRating: 2,
      specialRating: 4,
    ),
  ];

  static FighterProfile byId(String id) {
    return roster.firstWhere((p) => p.id == id, orElse: () => roster.first);
  }
}
