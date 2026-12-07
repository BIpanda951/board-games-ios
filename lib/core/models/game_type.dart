/// Доступные настольные игры.
enum GameType {
  chess('chess', 'Шахматы', 'Классические шахматы 8×8 с полными правилами'),
  checkers(
    'checkers',
    'Русские шашки',
    'Обязательный и серийный бой, дальнобойная дамка',
  ),
  battleship(
    'battleship',
    'Морской бой',
    'Поле 10×10, флот 4-3-3-2-2-2-1-1-1-1, автоореол',
  ),
  poker(
    'poker',
    'Покер (Холдем)',
    'Техасский холдем Heads-Up 1 на 1 с олл-инами и дележом банка',
  ),
  durak(
    'durak',
    'Дурак',
    'Подкидной и Переводной, колода 24 или 36 карт',
  ),
  uno101(
    'uno101',
    'UNO и 101',
    'Официальное UNO (108 карт) или классическое «101» (36 карт)',
  ),
  munchkin(
    'munchkin',
    'Манчкин',
    'Полная 2D-версия: 168 карт, классы, расы, бои и шмотки',
  );

  const GameType(this.wireName, this.russianTitle, this.russianDescription);

  final String wireName;
  final String russianTitle;
  final String russianDescription;

  bool get supportsDrawOffer =>
      this == GameType.chess || this == GameType.checkers;

  static GameType fromWireName(String? value) {
    return GameType.values.firstWhere(
      (g) => g.wireName == value,
      orElse: () => GameType.chess,
    );
  }
}
