import 'package:equatable/equatable.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class Quest extends Equatable {
  const Quest({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.target,
    required this.progress,
    required this.reward,
    required this.claimed,
  });

  factory Quest.fromJson(Json j) => Quest(
    id: j.str('id'),
    title: j.str('title'),
    description: j.str('description'),
    icon: j.str('icon', '🎯'),
    target: j.integer('target', 1),
    progress: j.integer('progress'),
    reward: j.integer('reward'),
    claimed: j.boolean('claimed'),
  );

  final String id;
  final String title;
  final String description;
  final String icon;
  final int target;
  final int progress;
  final int reward;
  final bool claimed;

  bool get completed => progress >= target;

  bool get claimable => completed && !claimed;

  @override
  List<Object?> get props => [id, progress, claimed];
}

class QuestBoard extends Equatable {
  const QuestBoard({required this.streak, required this.dailyBonusAvailable, required this.dailyBonusAmount, required this.quests, required this.coins});

  factory QuestBoard.fromJson(Json j) => QuestBoard(
    streak: j.integer('streak'),
    dailyBonusAvailable: j.boolean('dailyBonusAvailable'),
    dailyBonusAmount: j.integer('dailyBonusAmount'),
    quests: j.objList('quests').map(Quest.fromJson).toList(),
    coins: j.integer('coins'),
  );

  final int streak;
  final bool dailyBonusAvailable;
  final int dailyBonusAmount;
  final List<Quest> quests;
  final int coins;

  int get claimableCount => quests.where((q) => q.claimable).length + (dailyBonusAvailable ? 1 : 0);

  @override
  List<Object?> get props => [streak, dailyBonusAvailable, quests, coins];
}

class QuestRepository {
  QuestRepository(this._api);

  final ApiClient _api;

  Future<QuestBoard> board() async => QuestBoard.fromJson(await _api.getJson('/quests'));

  Future<QuestBoard> claim(String questId) async => QuestBoard.fromJson(await _api.postJson('/quests/$questId/claim'));

  Future<QuestBoard> claimDailyBonus() async => QuestBoard.fromJson(await _api.postJson('/quests/daily-bonus'));
}
