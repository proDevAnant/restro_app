double toD(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

int toI(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? 0;
}

double? toDN(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

String str(dynamic v) => v == null ? '' : v.toString();

List<Map<String, dynamic>> mapList(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];

class Option {
  final int id;
  final String name;
  final double price;
  const Option(this.id, this.name, this.price);
  factory Option.fromJson(Map<String, dynamic> j) => Option(toI(j['id']), str(j['name']), toD(j['price']));
}

class MenuCategory {
  final int id;
  final String name;
  final String icon;
  const MenuCategory(this.id, this.name, this.icon);
  factory MenuCategory.fromJson(Map<String, dynamic> j) =>
      MenuCategory(toI(j['id']), str(j['name']), str(j['icon']).isEmpty ? '🍽️' : str(j['icon']));
}

class FoodItem {
  final int id, categoryId;
  final String name, description;
  final String? image;
  final double price, mrp;
  final bool veg, available, popular, special, recommended;
  final List<Option> variants, addons;

  FoodItem({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.image,
    required this.price,
    required this.mrp,
    required this.veg,
    required this.available,
    required this.popular,
    required this.special,
    required this.recommended,
    required this.variants,
    required this.addons,
  });

  bool get customizable => variants.isNotEmpty || addons.isNotEmpty;
  double get startPrice => variants.isNotEmpty ? variants.first.price : price;

  factory FoodItem.fromJson(Map<String, dynamic> j) => FoodItem(
        id: toI(j['id']),
        categoryId: toI(j['category_id']),
        name: str(j['name']),
        description: str(j['description']),
        image: j['image']?.toString(),
        price: toD(j['price']),
        mrp: toD(j['mrp']),
        veg: j['veg'] == true,
        available: j['available'] == true,
        popular: j['popular'] == true,
        special: j['special'] == true,
        recommended: j['recommended'] == true,
        variants: mapList(j['variants']).map(Option.fromJson).toList(),
        addons: mapList(j['addons']).map(Option.fromJson).toList(),
      );
}

class CartLine {
  final FoodItem item;
  final Option? variant;
  final List<Option> addons;
  final String note;
  int qty;

  CartLine({required this.item, this.variant, this.addons = const [], this.note = '', this.qty = 1});

  double get unit => (variant?.price ?? item.price) + addons.fold<double>(0, (s, a) => s + a.price);
  double get total => unit * qty;
  String get key => '${item.id}|${variant?.id ?? 0}|${addons.map((a) => a.id).join(',')}|$note';
  String get details => [if (variant != null) variant!.name, if (addons.isNotEmpty) '+ ${addons.map((a) => a.name).join(', ')}', if (note.isNotEmpty) '“$note”'].join(' · ');

  Map<String, dynamic> toJson() => {
        'food_id': item.id,
        'variant_id': variant?.id ?? 0,
        'addon_ids': addons.map((a) => a.id).toList(),
        'qty': qty,
        'note': note,
      };
}
