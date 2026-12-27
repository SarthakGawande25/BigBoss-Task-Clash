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
  clutchEmp,      // ScoutOP P1: radial EMP blast + slows rivals
  sniperSnap,     // ScoutOP ULT: piercing high-velocity lock-on dash blast
  bassDrop,       // MC Stan P1: huge double sub-bass shockwave
  dripNova,       // MC Stan ULT: giant diamond nova + heavy shake
  cipherRush,     // Yung Dsa P1: blazing fire dash + brief armor
  puneStorm,      // Yung Dsa ULT: triple shock burst + speed overdrive
  magnetCharm,    // Qazi P1: vortex pull-in then explosive fling
  trophyFlare,    // Qazi ULT: sweeping golden pull-slam aura
  roastWave,      // Munawar P1: directional forward sonic cone + slow
  shayariFreeze,  // Munawar ULT: wide silence wave freezing rivals
  systummSlam,    // Elvish P1: heavy tremor slam + armor shield
  ironBhai,       // Elvish ULT: unstoppable titan charge + shock slam
  starlightSpin,  // Hina P1: whirling aura deflecting dashes
  divaFlash,      // Hina ULT: blinding starlight burst + huge fling
  turboBounce,    // Abdu P1: hyper-speed ricochet surge
  rocketBarrage,  // Abdu ULT: super fast bounce + cooldown reset
}

class FighterProfile {
  final String id;
  final String name;
  final String shortTag;
  final String seasonBadge;
  final String role;
  final String passiveTrait;

  // Primary Power (PWR button)
  final String powerName;
  final String powerShort;
  final String powerDesc;
  final SpecialPower specialPower;
  final double powerRadius;
  final double powerForce;
  final double powerCooldown;

  // Secondary Ultimate Power (ULT button)
  final String ultName;
  final String ultShort;
  final String ultDesc;
  final SpecialPower ultimatePower;
  final double ultRadius;
  final double ultForce;
  final double ultCooldown;

  // Authentic researched dialogues & TTS voice profile
  final String introLine;
  final String powerLine;
  final String ultLine;
  final String koLine;
  final String winLine;
  final double voicePitch;
  final double voiceRate;

  // Visual style
  final AvatarStyle avatarStyle;
  final Color accent;
  final Color skinTone;
  final Color hairColor;

  // Core physics stats
  final double maxSpeed;
  final double mass;
  final double dashSpeed;
  final double shovePower;
  final double shoveCooldown;

  // Display bars (1..5)
  final int speedRating;
  final int powerRating;
  final int weightRating;
  final int specialRating;

  const FighterProfile({
    required this.id,
    required this.name,
    required this.shortTag,
    required this.seasonBadge,
    required this.role,
    required this.passiveTrait,
    required this.powerName,
    required this.powerShort,
    required this.powerDesc,
    required this.specialPower,
    required this.powerRadius,
    required this.powerForce,
    required this.powerCooldown,
    required this.ultName,
    required this.ultShort,
    required this.ultDesc,
    required this.ultimatePower,
    required this.ultRadius,
    required this.ultForce,
    required this.ultCooldown,
    required this.introLine,
    required this.powerLine,
    required this.ultLine,
    required this.koLine,
    required this.winLine,
    required this.voicePitch,
    required this.voiceRate,
    required this.avatarStyle,
    required this.accent,
    required this.skinTone,
    required this.hairColor,
    required this.maxSpeed,
    required this.mass,
    required this.dashSpeed,
    required this.shovePower,
    required this.shoveCooldown,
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
      seasonBadge: 'BB20 FINALIST',
      role: 'Esports Tactician',
      passiveTrait: 'Fast turn & crisp dash recovery',
      powerName: 'CLUTCH EMP',
      powerShort: 'EMP',
      powerDesc: 'Stuns & slows rivals in a sharp shock burst',
      specialPower: SpecialPower.clutchEmp,
      powerRadius: 126,
      powerForce: 390,
      powerCooldown: 4.2,
      ultName: 'SNIPER SNAP',
      ultShort: 'SNAP',
      ultDesc: 'Piercing long dash-shot with EMP freeze',
      ultimatePower: SpecialPower.sniperSnap,
      ultRadius: 150,
      ultForce: 540,
      ultCooldown: 8.4,
      introLine: 'Scout Army, ready? Zone ban raha hai!',
      powerLine: 'Ek knock ho gaya!',
      ultLine: 'Rotation de! Clutch time!',
      koLine: 'Squad wiped! Easy lobby!',
      winLine: 'GGs! Record tod diya!',
      voicePitch: 1.05,
      voiceRate: 1.18,
      avatarStyle: AvatarStyle.scoutHeadset,
      accent: Color(0xFF39FF9E),
      skinTone: Color(0xFFDDA173),
      hairColor: Color(0xFF1A1520),
      maxSpeed: 240,
      mass: 1.00,
      dashSpeed: 580,
      shovePower: 370,
      shoveCooldown: 1.50,
      speedRating: 4,
      powerRating: 4,
      weightRating: 3,
      specialRating: 5,
    ),
    FighterProfile(
      id: 'yungdsa',
      name: 'YUNG DSA',
      shortTag: 'DSA',
      seasonBadge: 'BB20 WINNER',
      role: 'Pune Rapper & Solo King',
      passiveTrait: 'Blazing sprint speed & momentum',
      powerName: 'CIPHER RUSH',
      powerShort: 'RUSH',
      powerDesc: 'Blazing fire dash with knockback armor',
      specialPower: SpecialPower.cipherRush,
      powerRadius: 118,
      powerForce: 465,
      powerCooldown: 3.9,
      ultName: 'PUNE STORM',
      ultShort: 'STRM',
      ultDesc: 'Speed overdrive & fiery shock burst',
      ultimatePower: SpecialPower.puneStorm,
      ultRadius: 162,
      ultForce: 570,
      ultCooldown: 8.0,
      introLine: 'Kya bolta hai? Do plus do chaar!',
      powerLine: 'Aare, ja ghar pe!',
      ultLine: 'Aapatti chaipatti mat kar!',
      koLine: '12 number ki bus pakad!',
      winLine: 'Trophy Pune aa gayi bhai!',
      voicePitch: 0.96,
      voiceRate: 1.16,
      avatarStyle: AvatarStyle.dsaCap,
      accent: Color(0xFFFF8F36),
      skinTone: Color(0xFFD99A6E),
      hairColor: Color(0xFF1E1418),
      maxSpeed: 256,
      mass: 0.96,
      dashSpeed: 620,
      shovePower: 365,
      shoveCooldown: 1.42,
      speedRating: 5,
      powerRating: 4,
      weightRating: 2,
      specialRating: 5,
    ),
    FighterProfile(
      id: 'qazi',
      name: 'QAZI',
      shortTag: 'QAZ',
      seasonBadge: 'BB20 RUNNER-UP',
      role: 'Soulful Singer & Gamer',
      passiveTrait: 'Smooth curve steering & control',
      powerName: 'MAGNET CHARM',
      powerShort: 'PULL',
      powerDesc: 'Pulls rivals in, then flings them out',
      specialPower: SpecialPower.magnetCharm,
      powerRadius: 152,
      powerForce: 520,
      powerCooldown: 4.5,
      ultName: 'TROPHY FLARE',
      ultShort: 'FLAR',
      ultDesc: 'Huge golden vortex slam & edge launch',
      ultimatePower: SpecialPower.trophyFlare,
      ultRadius: 180,
      ultForce: 600,
      ultCooldown: 8.8,
      introLine: 'Dil se khelunga! Meri marzi!',
      powerLine: 'I am the trophy!',
      ultLine: 'Sur pakka hai, nikal!',
      koLine: 'Seedha bahar! Pure class!',
      winLine: 'People winner hoon main!',
      voicePitch: 0.92,
      voiceRate: 1.02,
      avatarStyle: AvatarStyle.qaziAviators,
      accent: Color(0xFF42E8FF),
      skinTone: Color(0xFFE0A579),
      hairColor: Color(0xFF1D1524),
      maxSpeed: 232,
      mass: 1.04,
      dashSpeed: 545,
      shovePower: 345,
      shoveCooldown: 1.68,
      speedRating: 4,
      powerRating: 3,
      weightRating: 3,
      specialRating: 5,
    ),
    FighterProfile(
      id: 'mcstan',
      name: 'MC STAN',
      shortTag: 'STN',
      seasonBadge: 'BB16 WINNER',
      role: 'Drip & Bass Icon',
      passiveTrait: 'Biggest radial shockwave reach',
      powerName: 'BASS DROP',
      powerShort: 'BASS',
      powerDesc: 'Huge double sub-bass wave for KOs',
      specialPower: SpecialPower.bassDrop,
      powerRadius: 162,
      powerForce: 550,
      powerCooldown: 4.7,
      ultName: 'DRIP NOVA',
      ultShort: 'NOVA',
      ultDesc: 'Massive arena-shaking bass explosion',
      ultimatePower: SpecialPower.dripNova,
      ultRadius: 196,
      ultForce: 640,
      ultCooldown: 9.2,
      introLine: 'P-Town baby! Kya bolti public!',
      powerLine: '80 hazaar ke joote!',
      ultLine: 'Haq se mandali! Bass drop!',
      koLine: 'Bouth hi raavas shot bro!',
      winLine: 'Basti ka hasti jeet gaya!',
      voicePitch: 0.84,
      voiceRate: 0.98,
      avatarStyle: AvatarStyle.stanDreads,
      accent: Color(0xFFFF68D0),
      skinTone: Color(0xFFD39468),
      hairColor: Color(0xFF140E1A),
      maxSpeed: 220,
      mass: 1.00,
      dashSpeed: 525,
      shovePower: 335,
      shoveCooldown: 1.80,
      speedRating: 3,
      powerRating: 3,
      weightRating: 3,
      specialRating: 5,
    ),
    FighterProfile(
      id: 'elvish',
      name: 'ELVISH',
      shortTag: 'ELV',
      seasonBadge: 'OTT2 WINNER',
      role: 'Systumm Heavyweight',
      passiveTrait: 'Heavy mass & knockback resist',
      powerName: 'SYSTUMM SLAM',
      powerShort: 'SLAM',
      powerDesc: 'Seismic slam + brief armor shield',
      specialPower: SpecialPower.systummSlam,
      powerRadius: 136,
      powerForce: 515,
      powerCooldown: 4.8,
      ultName: 'IRON BHAI',
      ultShort: 'IRON',
      ultDesc: 'Unstoppable armored charge & slam',
      ultimatePower: SpecialPower.ironBhai,
      ultRadius: 170,
      ultForce: 620,
      ultCooldown: 9.0,
      introLine: 'Systumm hila dunga bhai!',
      powerLine: 'Systumm hang!',
      ultLine: 'Bhaichara on top! Hatt!',
      koLine: 'Journey impactful honi chahiye!',
      winLine: 'Systumm jeet gaya bhai!',
      voicePitch: 0.80,
      voiceRate: 1.06,
      avatarStyle: AvatarStyle.elvishShades,
      accent: Color(0xFFFFD84D),
      skinTone: Color(0xFFD59668),
      hairColor: Color(0xFF19131C),
      maxSpeed: 204,
      mass: 1.42,
      dashSpeed: 510,
      shovePower: 435,
      shoveCooldown: 1.92,
      speedRating: 2,
      powerRating: 5,
      weightRating: 5,
      specialRating: 4,
    ),
    FighterProfile(
      id: 'munawar',
      name: 'MUNAWAR',
      shortTag: 'MNW',
      seasonBadge: 'BB17 WINNER',
      role: 'Shayari Mastermind',
      passiveTrait: 'Fastest ability cooldown cycle',
      powerName: 'ROAST WAVE',
      powerShort: 'ROAST',
      powerDesc: 'Forward sonic cone that slows targets',
      specialPower: SpecialPower.roastWave,
      powerRadius: 175,
      powerForce: 525,
      powerCooldown: 3.5,
      ultName: 'SHAYARI FREEZE',
      ultShort: 'FRZE',
      ultDesc: 'Wide stun wave halting nearby foes',
      ultimatePower: SpecialPower.shayariFreeze,
      ultRadius: 178,
      ultForce: 495,
      ultCooldown: 7.8,
      introLine: 'Arz kiya hai! Dongri ka game!',
      powerLine: 'Ek number roast!',
      ultLine: 'Shayari sunega? Freeze!',
      koLine: 'Khel khatam, tata bye bye!',
      winLine: 'Trophy Dongri ja rahi hai!',
      voicePitch: 0.94,
      voiceRate: 1.12,
      avatarStyle: AvatarStyle.munawarSpecs,
      accent: Color(0xFFA78BFF),
      skinTone: Color(0xFFDCAE84),
      hairColor: Color(0xFF181322),
      maxSpeed: 230,
      mass: 1.00,
      dashSpeed: 535,
      shovePower: 340,
      shoveCooldown: 1.48,
      speedRating: 4,
      powerRating: 3,
      weightRating: 3,
      specialRating: 4,
    ),
    FighterProfile(
      id: 'hina',
      name: 'HINA',
      shortTag: 'HIN',
      seasonBadge: 'BB11 ICON',
      role: 'Stage Showstopper',
      passiveTrait: 'Deflects enemy shoves when spinning',
      powerName: 'STAR SPIN',
      powerShort: 'SPIN',
      powerDesc: 'Whirling aura deflecting dashes',
      specialPower: SpecialPower.starlightSpin,
      powerRadius: 128,
      powerForce: 475,
      powerCooldown: 4.0,
      ultName: 'DIVA FLASH',
      ultShort: 'DIVA',
      ultDesc: 'Radiant star burst flinging everyone',
      ultimatePower: SpecialPower.divaFlash,
      ultRadius: 168,
      ultForce: 585,
      ultCooldown: 8.2,
      introLine: 'Talk to the walls! Showstopper!',
      powerLine: 'No excuses! Spin out!',
      ultLine: 'Style aur power, both!',
      koLine: 'Gracefully evicted!',
      winLine: 'Queen energy always wins!',
      voicePitch: 1.24,
      voiceRate: 1.08,
      avatarStyle: AvatarStyle.hinaCrown,
      accent: Color(0xFFFF88E8),
      skinTone: Color(0xFFE9B186),
      hairColor: Color(0xFF2B1228),
      maxSpeed: 238,
      mass: 0.96,
      dashSpeed: 560,
      shovePower: 350,
      shoveCooldown: 1.60,
      speedRating: 4,
      powerRating: 4,
      weightRating: 2,
      specialRating: 4,
    ),
    FighterProfile(
      id: 'abdu',
      name: 'ABDU',
      shortTag: 'ABD',
      seasonBadge: 'BB16 STAR',
      role: 'Pocket Rocket',
      passiveTrait: 'Fastest speed & agility in arena',
      powerName: 'TURBO BOUNCE',
      powerShort: 'TURBO',
      powerDesc: 'Hyper ricochet surge & rapid dash',
      specialPower: SpecialPower.turboBounce,
      powerRadius: 112,
      powerForce: 445,
      powerCooldown: 3.3,
      ultName: 'ROCKET BARRAGE',
      ultShort: 'RCKT',
      ultDesc: 'Mega bounce blast + resets Shove!',
      ultimatePower: SpecialPower.rocketBarrage,
      ultRadius: 150,
      ultForce: 530,
      ultCooldown: 7.4,
      introLine: 'Swag dekho bro! Chota bhaijaan!',
      powerLine: 'You very chalak bro!',
      ultLine: 'Turbo rocket! Boom bro!',
      koLine: 'Bye bye! Burgir time!',
      winLine: 'Chota bhaijaan number one!',
      voicePitch: 1.32,
      voiceRate: 1.14,
      avatarStyle: AvatarStyle.abduHeadband,
      accent: Color(0xFFFFEB59),
      skinTone: Color(0xFFE3A87C),
      hairColor: Color(0xFF26181A),
      maxSpeed: 268,
      mass: 0.90,
      dashSpeed: 630,
      shovePower: 385,
      shoveCooldown: 1.28,
      speedRating: 5,
      powerRating: 4,
      weightRating: 2,
      specialRating: 5,
    ),
  ];

  static FighterProfile byId(String id) {
    return roster.firstWhere((p) => p.id == id, orElse: () => roster.first);
  }
}
