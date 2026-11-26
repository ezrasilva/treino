/// Planos iniciais (migrados do esqueleto anterior), gravados no banco na criação (v2)
/// e na migração 1→2. Depois disso o usuário edita à vontade.
class SeedItem {
  const SeedItem(this.name, this.sets, this.scheme);

  final String name;
  final int sets;
  final String scheme;
}

class SeedPlan {
  const SeedPlan(this.name, this.weekday, this.items);

  final String name;

  /// `DateTime.weekday`: seg e qui = superior; ter e sex = inferior.
  final int weekday;
  final List<SeedItem> items;
}

const defaultPlans = <SeedPlan>[
  SeedPlan('Superior A', DateTime.monday, [
    SeedItem('Supino reto', 3, '3x8-12'),
    SeedItem('Remada curvada', 3, '3x8-12'),
    SeedItem('Desenvolvimento de ombros', 3, '3x8-12'),
    SeedItem('Rosca direta', 3, '3x8-12'),
    SeedItem('Tríceps corda', 3, '3x8-12'),
  ]),
  SeedPlan('Inferior A', DateTime.tuesday, [
    SeedItem('Agachamento', 3, '3x8-12'),
    SeedItem('Terra romeno', 3, '3x8-12'),
    SeedItem('Avanço', 3, '3x8-12'),
    SeedItem('Panturrilha', 3, '3x12-15'),
  ]),
  SeedPlan('Superior B', DateTime.thursday, [
    SeedItem('Supino inclinado', 3, '3x8-12'),
    SeedItem('Puxada frontal', 3, '3x8-12'),
    SeedItem('Elevação lateral', 3, '3x8-12'),
    SeedItem('Rosca direta', 3, '3x8-12'),
    SeedItem('Tríceps corda', 3, '3x8-12'),
  ]),
  SeedPlan('Inferior B', DateTime.friday, [
    SeedItem('Leg press', 3, '3x8-12'),
    SeedItem('Afundo', 3, '3x8-12'),
    SeedItem('Stiff', 3, '3x8-12'),
    SeedItem('Prancha', 3, '3x30s'),
  ]),
];
