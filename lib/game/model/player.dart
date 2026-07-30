class Player {
  const Player({required this.id, required this.name, required this.isCpu});

  final String id;
  final String name;
  final bool isCpu;

  static const String humanId = 'you';
}
