import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../../auth/domain/user_profile.dart';

class MarketItem {
  const MarketItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.type,
    required this.rarity,
    required this.icon,
  });

  factory MarketItem.fromJson(Json j) => MarketItem(
    id: j.integer('id'),
    name: j.str('name'),
    description: j.str('description'),
    price: j.integer('price'),
    type: j.str('type'),
    rarity: j.str('rarity', 'COMMON'),
    icon: j.str('icon', '🎁'),
  );

  final int id;
  final String name;
  final String description;
  final int price;
  final String type;
  final String rarity;
  final String icon;
}

class MarketplaceRepository {
  MarketplaceRepository(this._api);

  final ApiClient _api;

  Future<List<MarketItem>> items() async => (await _api.getList('/marketplace/items')).map(MarketItem.fromJson).toList();

  /// Item ids the player owns.
  Future<Set<int>> inventory() async => (await _api.getList('/marketplace/inventory')).map((j) => j.obj('item').integer('id')).toSet();

  Future<UserProfile> purchase(int itemId) async => UserProfile.fromJson(await _api.postJson('/marketplace/purchase/$itemId'));
}
