import '../../core/models/player_role.dart';

/// Колода Манчкина: Двери или Сокровища.
enum MunchkinDeck {
  door('Дверь'),
  treasure('Сокровище');

  const MunchkinDeck(this.ruLabel);
  final String ruLabel;
}

/// Тип карты Манчкина.
enum MunchkinCardKind {
  monster('Монстр'),
  race('Раса'),
  playerClass('Класс'),
  superMunchkin('Суперманчкин'),
  halfBreed('Полукровка'),
  monsterEnhancer('Усилитель'),
  wanderingMonster('Бродячая тварь'),
  curse('Проклятие'),
  cheat('Чит!'),
  divineIntervention('Божеств. вмешательство'),
  gear('Шмотка'),
  oneShot('Разовая'),
  levelUp('Получи уровень'),
  specialTreasure('Особое сокровище');

  const MunchkinCardKind(this.ruLabel);
  final String ruLabel;
}

/// Класс персонажа.
enum MunchkinClass {
  warrior('Воин'),
  wizard('Волшебник'),
  thief('Вор'),
  cleric('Клирик');

  const MunchkinClass(this.ruLabel);
  final String ruLabel;
}

/// Раса персонажа (отсутствие расы = Человек).
enum MunchkinRace {
  human('Человек'),
  elf('Эльф'),
  dwarf('Дварф'),
  halfling('Хафлинг');

  const MunchkinRace(this.ruLabel);
  final String ruLabel;
}

/// Слот экипировки.
enum GearSlot {
  none('Без слота'),
  headgear('Головняк'),
  armor('Броник'),
  footgear('Обувка'),
  oneHand('1 рука'),
  twoHands('2 руки');

  const GearSlot(this.ruLabel);
  final String ruLabel;
}

/// Пол манчкина.
enum MunchkinGender {
  male('Мужчина', 'М'),
  female('Женщина', 'Ж');

  const MunchkinGender(this.ruLabel, this.shortLabel);
  final String ruLabel;
  final String shortLabel;

  MunchkinGender get flipped =>
      this == MunchkinGender.male ? MunchkinGender.female : MunchkinGender.male;
}

/// Тип непотребства при неудачной смывке.
enum BadStuffKind {
  loseLevel,
  loseTwoLevels,
  loseHeadgear,
  loseArmor,
  loseFootgear,
  loseBestGear,
  loseAllGear,
  loseHand,
  loseClass,
  loseRace,
  loseSmallGear,
  death,
  discardTwo,
  none,
}

/// Фаза хода Манчкина.
enum MunchkinPhase {
  kickDoor('Вышибание двери'),
  lootOrTrouble('Чистка нычек или бой'),
  combat('Бой с монстром'),
  runAway('Смывка'),
  charity('От щедрот'),
  finished('Партия завершена');

  const MunchkinPhase(this.ruLabel);
  final String ruLabel;
}

/// Идентификатор эффекта особой карты/проклятия для движка.
enum MunchkinSpecialEffect {
  none,
  // Проклятия
  changeGender,
  chickenOnHead,
  duckOfDoom,
  loseClass,
  loseRace,
  loseHeadgear,
  loseArmor,
  loseFootgear,
  loseSmallGear,
  loseBigGear,
  loseLevel,
  incomeTax,
  cursedMirror,
  holeInPocket,
  clumsyCurse,
  generosityAttack,
  // Особые двери
  illusion,
  // Особые сокровища
  magicLamp,
  wishingRing,
  loadedDie,
  polymorphPotion,
  friendshipPotion,
  transferralPotion,
  hiddenStash,
}

/// Статическое описание одной карты из колоды в 168 карт.
class MunchkinCardDef {
  const MunchkinCardDef({
    required this.id,
    required this.name,
    required this.deck,
    required this.kind,
    required this.iconKey,
    required this.shortSummary,
    required this.description,
    this.level = 0,
    this.bonus = 0,
    this.treasures = 0,
    this.levelsGranted = 1,
    this.gold = 0,
    this.gearSlot = GearSlot.none,
    this.isBig = false,
    this.isUndead = false,
    this.badStuffKind = BadStuffKind.none,
    this.badStuffText = '',
    this.runAwayModifier = 0,
    this.classValue,
    this.raceValue,
    this.allowedClasses = const <MunchkinClass>{},
    this.allowedRaces = const <MunchkinRace>{},
    this.forbiddenClasses = const <MunchkinClass>{},
    this.forbiddenRaces = const <MunchkinRace>{},
    this.allowedGender,
    this.monsterBonusVsClass = const <MunchkinClass, int>{},
    this.monsterBonusVsRace = const <MunchkinRace, int>{},
    this.monsterBonusVsGender = const <MunchkinGender, int>{},
    this.pursueMinLevel = 1,
    this.specialEffect = MunchkinSpecialEffect.none,
  });

  final String id;
  final String name;
  final MunchkinDeck deck;
  final MunchkinCardKind kind;
  final String iconKey;
  final String shortSummary;
  final String description;

  final int level;
  final int bonus;
  final int treasures;
  final int levelsGranted;
  final int gold;
  final GearSlot gearSlot;
  final bool isBig;
  final bool isUndead;
  final BadStuffKind badStuffKind;
  final String badStuffText;
  final int runAwayModifier;

  final MunchkinClass? classValue;
  final MunchkinRace? raceValue;
  final Set<MunchkinClass> allowedClasses;
  final Set<MunchkinRace> allowedRaces;
  final Set<MunchkinClass> forbiddenClasses;
  final Set<MunchkinRace> forbiddenRaces;
  final MunchkinGender? allowedGender;

  final Map<MunchkinClass, int> monsterBonusVsClass;
  final Map<MunchkinRace, int> monsterBonusVsRace;
  final Map<MunchkinGender, int> monsterBonusVsGender;
  final int pursueMinLevel;
  final MunchkinSpecialEffect specialEffect;

  Map<String, dynamic> toUiJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'deck': deck.name,
        'deckRu': deck.ruLabel,
        'kind': kind.name,
        'kindRu': kind.ruLabel,
        'iconKey': iconKey,
        'shortSummary': shortSummary,
        'description': description,
        'level': level,
        'bonus': bonus,
        'treasures': treasures,
        'levelsGranted': levelsGranted,
        'gold': gold,
        'gearSlot': gearSlot.name,
        'gearSlotRu': gearSlot.ruLabel,
        'isBig': isBig,
        'isUndead': isUndead,
        'badStuffText': badStuffText,
        'runAwayModifier': runAwayModifier,
        'pursueMinLevel': pursueMinLevel,
      };
}

/// Состояние игрока в партии Манчкина.
class MunchkinPlayerState {
  MunchkinPlayerState({
    required this.role,
    this.level = 1,
    this.gender = MunchkinGender.male,
    this.genderChangePenaltyTurns = 0,
    List<MunchkinClass>? classes,
    this.hasSuperMunchkin = false,
    List<MunchkinRace>? races,
    this.hasHalfBreed = false,
    List<String>? hand,
    List<String>? equipped,
    List<String>? backpack,
    Set<String>? cheatedItemIds,
    this.cursedNoBonusNextCombat = false,
    this.chickenCurse = false,
    this.soldHalfPriceUsedThisTurn = false,
    this.soldGoldThisTurn = 0,
  })  : classes = classes ?? <MunchkinClass>[],
        races = races ?? <MunchkinRace>[],
        hand = hand ?? <String>[],
        equipped = equipped ?? <String>[],
        backpack = backpack ?? <String>[],
        cheatedItemIds = cheatedItemIds ?? <String>{};

  final PlayerRole role;
  int level;
  MunchkinGender gender;
  int genderChangePenaltyTurns;

  final List<MunchkinClass> classes;
  bool hasSuperMunchkin;
  final List<MunchkinRace> races;
  bool hasHalfBreed;

  final List<String> hand;
  final List<String> equipped;
  final List<String> backpack;
  final Set<String> cheatedItemIds;

  bool cursedNoBonusNextCombat;
  bool chickenCurse;
  bool soldHalfPriceUsedThisTurn;
  int soldGoldThisTurn;

  int get maxHandSize => races.contains(MunchkinRace.dwarf) ? 6 : 5;
  int get maxBigItems => races.contains(MunchkinRace.dwarf) ? 99 : 1;
  int get maxClasses => hasSuperMunchkin ? 2 : 1;
  int get maxRaces => hasHalfBreed ? 2 : 1;

  String get raceLabel {
    if (races.isEmpty) {
      return MunchkinRace.human.ruLabel;
    }
    return races.map((r) => r.ruLabel).join(' / ');
  }

  String get classLabel {
    if (classes.isEmpty) {
      return 'Без класса';
    }
    return classes.map((c) => c.ruLabel).join(' / ');
  }
}

/// Экземпляр монстра в текущем бою (с усилителями).
class ActiveCombatMonster {
  ActiveCombatMonster({
    required this.monsterId,
    List<String>? enhancerIds,
    this.resolved = false,
    this.runAwayRolled = false,
    this.runAwaySucceeded = false,
    this.lastRoll,
  }) : enhancerIds = enhancerIds ?? <String>[];

  final String monsterId;
  final List<String> enhancerIds;
  bool resolved;
  bool runAwayRolled;
  bool runAwaySucceeded;
  int? lastRoll;
}
