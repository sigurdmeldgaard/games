import 'package:material_ui/material_ui.dart';

/// All cellular elements in the 120x80 physics grid.
///
/// The enum index is stored directly in a `Uint8List` grid for fast simulation.
enum SandElement {
  empty(
    label: 'Luft',
    emoji: '⬜',
    color: Color(0xFF0E1525),
    description: 'Tomt rum',
    paintable: false,
  ),
  bedrock(
    label: 'Stål',
    emoji: '⬛',
    color: Color(0xFF334155),
    description: 'Uknuselig væg',
    paintable: false,
  ),
  gateClosed(
    label: 'Port',
    emoji: '🚧',
    color: Color(0xFFF59E0B),
    description: 'Lukket port',
    paintable: false,
  ),
  sand(
    label: 'Sand',
    emoji: '🏖️',
    color: Color(0xFFF4C95D),
    description: 'Falder, trykker knapper og smelter til glas i lava',
  ),
  water(
    label: 'Vand',
    emoji: '💧',
    color: Color(0xFF38BDF8),
    description: 'Flyder, slukker ild, vander planter og drejer vandhjul',
  ),
  fire(
    label: 'Ild',
    emoji: '🔥',
    color: Color(0xFFFF6B35),
    description: 'Stiger op, smelter is, brænder træ/olie og tænder krudt',
  ),
  wood(
    label: 'Træ',
    emoji: '🪵',
    color: Color(0xFFA46434),
    description: 'Byg ramper og broer — kan brændes væk med ild',
  ),
  stone(
    label: 'Sten',
    emoji: '🪨',
    color: Color(0xFF94A3B8),
    description: 'Solid mur som kan ætses med syre eller sprænges med krudt',
  ),
  ice(
    label: 'Is',
    emoji: '🧊',
    color: Color(0xFFA5F3FC),
    description: 'Smelter til vand ved ild, lava eller varm damp',
  ),
  oil(
    label: 'Olie',
    emoji: '🛢️',
    color: Color(0xFF78350F),
    description: 'Flyder oven på vand og brænder lynhurtigt!',
  ),
  plant(
    label: 'Plante',
    emoji: '🌿',
    color: Color(0xFF22C55E),
    description: 'Vokser opad når den får vand!',
  ),
  acid(
    label: 'Syre',
    emoji: '🧪',
    color: Color(0xFFA3E635),
    description: 'Ætser sten, træ og is (men ikke stål eller glas)',
  ),
  lava(
    label: 'Lava',
    emoji: '🌋',
    color: Color(0xFFEF4444),
    description: 'Glødende varm! Gør vand til sten+damp og sand til glas',
  ),
  gunpowder(
    label: 'Krudt',
    emoji: '💥',
    color: Color(0xFF475569),
    description: 'Eksploderer i en kædereaktion ved ild eller gnist!',
  ),
  steam(
    label: 'Damp',
    emoji: '☁️',
    color: Color(0xFFE2E8F0),
    description: 'Stiger op gennem skorstene og aktiverer varmesensorer',
  ),
  glass(
    label: 'Glas',
    emoji: '🔷',
    color: Color(0xFF67E8F9),
    description: 'Syrefast glas skabt af sand + lava',
    paintable: false,
  ),
  wire(
    label: 'Ledning',
    emoji: '🔌',
    color: Color(0xFFD97706),
    description: 'Leder elektriske gnister til maskiner og krudt',
  ),
  spark(
    label: 'Strøm',
    emoji: '⚡',
    color: Color(0xFFFDE047),
    description: 'Løber gennem ledninger og vand og tænder maskiner!',
  );

  const SandElement({
    required this.label,
    required this.emoji,
    required this.color,
    required this.description,
    this.paintable = true,
  });

  final String label;
  final String emoji;
  final Color color;
  final String description;
  final bool paintable;

  static const List<SandElement> sandboxElements = [
    SandElement.sand,
    SandElement.water,
    SandElement.fire,
    SandElement.wood,
    SandElement.stone,
    SandElement.ice,
    SandElement.oil,
    SandElement.plant,
    SandElement.acid,
    SandElement.lava,
    SandElement.gunpowder,
    SandElement.steam,
    SandElement.wire,
    SandElement.spark,
  ];
}

enum MachineDirection {
  right,
  down,
  left,
  up;

  MachineDirection get rotated =>
      MachineDirection.values[(index + 1) % MachineDirection.values.length];

  int get dx => switch (this) {
        MachineDirection.right => 1,
        MachineDirection.left => -1,
        MachineDirection.up || MachineDirection.down => 0,
      };

  int get dy => switch (this) {
        MachineDirection.down => 1,
        MachineDirection.up => -1,
        MachineDirection.left || MachineDirection.right => 0,
      };

  String get arrow => switch (this) {
        MachineDirection.right => '→',
        MachineDirection.down => '↓',
        MachineDirection.left => '←',
        MachineDirection.up => '↑',
      };
}

enum MachineType {
  pressurePlate(
    label: 'Vægtknap',
    emoji: '⚖️',
    description: 'Aktiveres når sand eller vand trykker på den',
    defaultW: 12,
    defaultH: 4,
    isTrigger: true,
    isActuator: false,
    canRotate: false,
    accent: Color(0xFFF59E0B),
  ),
  waterWheel(
    label: 'Vandhjul',
    emoji: '⚙️',
    description: 'Drejer rundt i vand/sand og sender strøm videre',
    defaultW: 10,
    defaultH: 10,
    isTrigger: true,
    isActuator: false,
    canRotate: false,
    accent: Color(0xFF38BDF8),
  ),
  heatSensor(
    label: 'Varmesensor',
    emoji: '🌡️',
    description: 'Tænder ved ild, lava eller varm damp',
    defaultW: 8,
    defaultH: 8,
    isTrigger: true,
    isActuator: false,
    canRotate: false,
    accent: Color(0xFFFB7185),
  ),
  fan(
    label: 'Blæser',
    emoji: '💨',
    description: 'Blæser sand, vand, ild og damp gennem luften',
    defaultW: 8,
    defaultH: 8,
    isTrigger: false,
    isActuator: true,
    canRotate: true,
    accent: Color(0xFF22D3EE),
  ),
  gate(
    label: 'Port',
    emoji: '🚧',
    description: 'Åbner sig når den får signal fra en knap eller mølle',
    defaultW: 14,
    defaultH: 4,
    isTrigger: false,
    isActuator: true,
    canRotate: true,
    accent: Color(0xFFFBBF24),
  ),
  conveyor(
    label: 'Transportbånd',
    emoji: '⏩',
    description: 'Flytter sand, krudt og dråber sidelæns',
    defaultW: 20,
    defaultH: 4,
    isTrigger: false,
    isActuator: true,
    canRotate: true,
    accent: Color(0xFFA78BFA),
  ),
  emitter(
    label: 'Rør',
    emoji: '🚿',
    description: 'Hælder elementer ud når det er tændt',
    defaultW: 8,
    defaultH: 6,
    isTrigger: false,
    isActuator: true,
    canRotate: true,
    accent: Color(0xFF60A5FA),
  ),
  launcher(
    label: 'Fjeder',
    emoji: '🔼',
    description: 'Skyder sand, vand og gnister højt op i luften!',
    defaultW: 10,
    defaultH: 4,
    isTrigger: false,
    isActuator: true,
    canRotate: true,
    accent: Color(0xFF34D399),
  ),
  portalIn(
    label: 'Portal Ind',
    emoji: '🌀',
    description: 'Suger elementer ind og sender dem til Portal Ud',
    defaultW: 8,
    defaultH: 8,
    isTrigger: false,
    isActuator: false,
    canRotate: false,
    accent: Color(0xFF06B6D4),
  ),
  portalOut(
    label: 'Portal Ud',
    emoji: '✨',
    description: 'Spytter elementer ud fra Portal Ind',
    defaultW: 8,
    defaultH: 8,
    isTrigger: false,
    isActuator: false,
    canRotate: false,
    accent: Color(0xFFE879F9),
  );

  const MachineType({
    required this.label,
    required this.emoji,
    required this.description,
    required this.defaultW,
    required this.defaultH,
    required this.isTrigger,
    required this.isActuator,
    required this.canRotate,
    required this.accent,
  });

  final String label;
  final String emoji;
  final String description;
  final int defaultW;
  final int defaultH;
  final bool isTrigger;
  final bool isActuator;
  final bool canRotate;
  final Color accent;

  static const List<MachineType> sandboxMachines = [
    MachineType.pressurePlate,
    MachineType.waterWheel,
    MachineType.heatSensor,
    MachineType.fan,
    MachineType.gate,
    MachineType.conveyor,
    MachineType.emitter,
    MachineType.launcher,
    MachineType.portalIn,
    MachineType.portalOut,
  ];
}

class MachineNode {
  MachineNode({
    required this.id,
    required this.type,
    required this.gx,
    required this.gy,
    int? w,
    int? h,
    this.dir = MachineDirection.right,
    this.locked = false,
    List<String>? targetIds,
    this.emitterElement = SandElement.water,
    Color? channelColor,
    this.alwaysOn = false,
  })  : w = w ?? type.defaultW,
        h = h ?? type.defaultH,
        targetIds = List<String>.from(targetIds ?? const []),
        channelColor = channelColor ?? type.accent;

  final String id;
  final MachineType type;
  int gx;
  int gy;
  int w;
  int h;
  MachineDirection dir;
  final bool locked;
  final List<String> targetIds;
  SandElement emitterElement;
  final Color channelColor;
  bool alwaysOn;

  // Live runtime simulation state
  double energy = 0.0;
  bool isActive = false;
  bool poweredBySignal = false;
  double phase = 0.0;
  double springBounce = 0.0;

  double get centerX => gx + w / 2.0;
  double get centerY => gy + h / 2.0;

  bool containsCell(int x, int y, {int padding = 0}) {
    return x >= gx - padding &&
        x < gx + w + padding &&
        y >= gy - padding &&
        y < gy + h + padding;
  }

  void rotate() {
    if (!type.canRotate) return;
    if (type == MachineType.conveyor) {
      dir = dir == MachineDirection.right
          ? MachineDirection.left
          : MachineDirection.right;
      return;
    }
    if (type == MachineType.gate) {
      final oldW = w;
      w = h;
      h = oldW;
      dir = dir == MachineDirection.right
          ? MachineDirection.down
          : MachineDirection.right;
      return;
    }
    if (type == MachineType.launcher) {
      // Cycles between straight up, up-right, up-left
      dir = switch (dir) {
        MachineDirection.up => MachineDirection.right,
        MachineDirection.right => MachineDirection.left,
        _ => MachineDirection.up,
      };
      return;
    }
    dir = dir.rotated;
  }
}

enum DiamondGoalType {
  water('Vand', '💧', Color(0xFF38BDF8)),
  sand('Sand', '🏖️', Color(0xFFF4C95D)),
  fire('Varme', '🔥', Color(0xFFFF6B35)),
  plant('Plante', '🌿', Color(0xFF22C55E)),
  power('Maskinkraft', '⚡', Color(0xFFFDE047)),
  ball('Bold', '⚽', Color(0xFFF97316));

  const DiamondGoalType(this.label, this.emoji, this.color);

  final String label;
  final String emoji;
  final Color color;
}

enum ActorType {
  ball(
    label: 'Bold',
    emoji: '⚽',
    description: 'Hopper, ruller på ramper, trykker knapper og skyder fra fjedre!',
    radius: 3.0,
    accent: Color(0xFFF97316),
  ),
  cheese(
    label: 'Ost',
    emoji: '🧀',
    description: 'Lokker mus hen til sig — mus elsker ost!',
    radius: 2.7,
    accent: Color(0xFFFACC15),
  ),
  mouse(
    label: 'Mus',
    emoji: '🐭',
    description: 'Løber efter ost, flygter fra katte og drejer vandhjul!',
    radius: 3.0,
    accent: Color(0xFFCBD5E1),
  ),
  cat(
    label: 'Kat',
    emoji: '🐱',
    description: 'Jager mus og bolde, trykker knapper hårdt — men hader vand!',
    radius: 3.6,
    accent: Color(0xFFFB923C),
  );

  const ActorType({
    required this.label,
    required this.emoji,
    required this.description,
    required this.radius,
    required this.accent,
  });

  final String label;
  final String emoji;
  final String description;
  final double radius;
  final Color accent;

  static const List<ActorType> sandboxActors = [
    ActorType.ball,
    ActorType.cheese,
    ActorType.mouse,
    ActorType.cat,
  ];
}

class PhysicsActor {
  PhysicsActor({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.vx = 0.0,
    this.vy = 0.0,
    this.facing = 1,
    this.locked = false,
  });

  final String id;
  final ActorType type;
  double x;
  double y;
  double vx;
  double vy;
  int facing;
  final bool locked;

  double rotation = 0.0;
  double animPhase = 0.0;
  bool grounded = false;
  int alertTicks = 0;
  int happyTicks = 0;
  int portalCooldown = 0;
  double health = 1.0;

  double get radius => type.radius;

  bool containsPoint(double gx, double gy, {double padding = 2.0}) {
    final dx = gx - x;
    final dy = gy - y;
    final r = radius + padding;
    return dx * dx + dy * dy <= r * r;
  }
}

/// Rectangular grid zone where the player cannot paint or place parts/actors.
/// Used in puzzle levels to protect the Diamond vault, tanks, and key targets
/// so the player must solve the level by engineering a chain reaction!
class NoBuildZone {
  const NoBuildZone({
    required this.gx,
    required this.gy,
    required this.w,
    required this.h,
    this.label,
  });

  final int gx;
  final int gy;
  final int w;
  final int h;
  final String? label;

  bool containsCell(int x, int y) =>
      x >= gx && x < gx + w && y >= gy && y < gy + h;

  bool overlapsRect(int rx, int ry, int rw, int rh) =>
      rx < gx + w && rx + rw > gx && ry < gy + h && ry + rh > gy;

  bool overlapsCircle(double cx, double cy, double r) {
    final closestX = cx.clamp(gx.toDouble(), (gx + w).toDouble());
    final closestY = cy.clamp(gy.toDouble(), (gy + h).toDouble());
    final dx = cx - closestX;
    final dy = cy - closestY;
    return dx * dx + dy * dy < r * r;
  }
}

class DiamondGoal {
  DiamondGoal({
    required this.gx,
    required this.gy,
    this.radius = 6,
    required this.type,
    required this.targetAmount,
    this.requiredTriggerIds = const [],
  });

  final int gx;
  final int gy;
  final int radius;
  final DiamondGoalType type;
  final double targetAmount;
  final List<String> requiredTriggerIds;

  double currentAmount = 0.0;
  bool unlocked = false;
  double sparklePhase = 0.0;

  double get progress =>
      targetAmount <= 0 ? (unlocked ? 1.0 : 0.0) : (currentAmount / targetAmount).clamp(0.0, 1.0);
}
