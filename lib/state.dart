import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alarm.dart';
import 'api.dart';
import 'models.dart';
import 'push.dart';

enum Phase { loading, error, loggedOut, ready }

/// Global app state: restaurant config, menu, logged-in user and the cart.
class AppState extends ChangeNotifier {
  final Api api = Api.instance;
  Phase phase = Phase.loading;
  String error = '';

  Map<String, dynamic> restaurant = {};
  List<Map<String, dynamic>> offers = [];
  List<MenuCategory> categories = [];
  List<FoodItem> items = [];
  Map<String, dynamic>? user;
  final List<CartLine> cart = [];

  /// Customer bottom-nav tab + category / quick filter to show on the Menu tab
  int tab = 0;
  int? menuCategory;
  String menuFilter = ''; // '', 'offers', 'bestseller', 'special', 'under149'
  bool focusSearch = false;

  /// Global VEG switch + favourite dishes (saved on the phone)
  bool vegOnly = false;
  final Set<int> favs = {};

  SharedPreferences? _prefs;

  String get role => (user?['role'] ?? '').toString();
  bool get isRider => role == 'rider';
  bool get isOwner => role == 'owner';

  /// Push notification bookkeeping
  int pushTick = 0;
  Map<String, dynamic>? pendingOpen;
  String get name => (restaurant['name'] ?? '').toString();
  bool get isOpen => restaurant['open'] == true;
  int get cartCount => cart.fold(0, (s, l) => s + l.qty);
  double get cartTotal => cart.fold(0.0, (s, l) => s + l.total);

  Future<void> boot() async {
    phase = Phase.loading;
    error = '';
    notifyListeners();
    try {
      _prefs ??= await SharedPreferences.getInstance();
      api.token = _prefs!.getString('token');
      api.lang = _prefs!.getString('lang') ?? 'en';
      vegOnly = _prefs!.getBool('veg') ?? false;
      favs
        ..clear()
        ..addAll((_prefs!.getStringList('favs') ?? const <String>[]).map(int.tryParse).whereType<int>());
      api.onAuthExpired = _expired;
      await loadConfig();
      await loadMenu();
      PushService.onForeground = _onPush;
      PushService.onOpen = (data) {
        pendingOpen = data;
        notifyListeners();
      };
      await PushService.init();
      final initial = PushService.takeInitial();
      if (initial != null) pendingOpen = initial;
      if (api.token != null) {
        try {
          final r = await api.get('me');
          user = Map<String, dynamic>.from(r['user'] as Map);
        } on ApiException catch (e) {
          if (e.isAuth) {
            await _clearLogin();
          } else {
            rethrow;
          }
        }
      }
      _restoreCart();
      phase = user == null ? Phase.loggedOut : Phase.ready;
      if (user != null) PushService.register();
    } on ApiException catch (e) {
      error = e.message;
      phase = Phase.error;
    } catch (e) {
      error = 'Could not start the app. ($e)';
      phase = Phase.error;
    }
    notifyListeners();
  }

  Future<void> loadConfig() async {
    final r = await api.get('config');
    restaurant = Map<String, dynamic>.from(r['restaurant'] as Map);
    offers = mapList(r['offers']);
    notifyListeners();
  }

  Future<void> loadMenu() async {
    final r = await api.get('menu');
    categories = mapList(r['categories']).map(MenuCategory.fromJson).toList();
    items = mapList(r['items']).map(FoodItem.fromJson).toList();
    notifyListeners();
  }

  Future<void> refreshAll() async {
    await loadConfig();
    await loadMenu();
  }

  Future<void> setLang(String l) async {
    api.lang = l;
    await _prefs?.setString('lang', l);
    await loadMenu();
  }

  // ---------------- auth ----------------
  Future<void> login(String mobile, String password) async {
    final r = await api.post('auth/login', {'mobile': mobile, 'password': password});
    await _saveLogin(r);
  }

  Future<void> register(String name, String mobile, String password) async {
    final r = await api.post('auth/register', {'name': name, 'mobile': mobile, 'password': password});
    await _saveLogin(r);
  }

  Future<void> _saveLogin(Map<String, dynamic> r) async {
    api.token = r['token'].toString();
    await _prefs?.setString('token', api.token!);
    user = Map<String, dynamic>.from(r['user'] as Map);
    tab = 0;
    phase = Phase.ready;
    notifyListeners();
    PushService.register();
  }

  /// Push received while the app is open
  void Function(String title, String body)? showBanner;
  void _onPush(String title, String body, Map<String, dynamic> data) {
    pushTick++;
    if (isOwner && data['role'] == 'staff') OrderAlarm.start();
    showBanner?.call(title, body);
    notifyListeners();
  }

  Future<void> refreshMe() async {
    final r = await api.get('me');
    user = Map<String, dynamic>.from(r['user'] as Map);
    notifyListeners();
  }

  void updateUser(Map<String, dynamic> u) {
    user = u;
    notifyListeners();
  }

  Future<void> logout() async {
    await OrderAlarm.stop();
    try {
      await api.post('auth/logout', {'push_token': PushService.token ?? ''});
    } catch (_) {}
    await _clearLogin();
    phase = Phase.loggedOut;
    notifyListeners();
  }

  Future<void> _clearLogin() async {
    api.token = null;
    user = null;
    await _prefs?.remove('token');
  }

  void _expired() {
    if (user == null) return;
    _clearLogin();
    phase = Phase.loggedOut;
    notifyListeners();
  }

  // ---------------- cart ----------------
  int qtyOf(int itemId) => cart.where((l) => l.item.id == itemId).fold(0, (s, l) => s + l.qty);

  void addToCart(CartLine line) {
    final i = cart.indexWhere((l) => l.key == line.key);
    if (i >= 0) {
      cart[i].qty = (cart[i].qty + line.qty).clamp(1, 50);
    } else {
      cart.add(line);
    }
    _saveCart();
  }

  /// +1 / -1 for simple (non customised) items from the menu list
  void bumpSimple(FoodItem item, int delta) {
    final i = cart.lastIndexWhere((l) => l.item.id == item.id);
    if (i < 0) {
      if (delta > 0) cart.add(CartLine(item: item));
    } else {
      cart[i].qty += delta;
      if (cart[i].qty <= 0) cart.removeAt(i);
    }
    _saveCart();
  }

  void setQty(CartLine line, int qty) {
    if (qty <= 0) {
      cart.remove(line);
    } else {
      line.qty = qty.clamp(1, 50);
    }
    _saveCart();
  }

  void clearCart() {
    cart.clear();
    _saveCart();
  }

  void _saveCart() {
    _prefs?.setString('cart', jsonEncode(cart.map((l) => l.toJson()).toList()));
    notifyListeners();
  }

  void _restoreCart() {
    cart.clear();
    final raw = _prefs?.getString('cart');
    if (raw == null) return;
    try {
      for (final j in mapList(jsonDecode(raw))) {
        final item = items.where((m) => m.id == toI(j['food_id'])).firstOrNull;
        if (item == null || !item.available) continue;
        final vid = toI(j['variant_id']);
        final variant = item.variants.where((v) => v.id == vid).firstOrNull;
        if (item.variants.isNotEmpty && variant == null) continue;
        final ids = (j['addon_ids'] is List) ? (j['addon_ids'] as List).map(toI).toSet() : <int>{};
        cart.add(CartLine(
            item: item,
            variant: variant,
            addons: item.addons.where((a) => ids.contains(a.id)).toList(),
            note: str(j['note']),
            qty: toI(j['qty']).clamp(1, 50)));
      }
    } catch (_) {}
  }

  /// Re-add items of a previous order (skips items that no longer exist)
  int reorder(List<Map<String, dynamic>> orderItems) {
    var added = 0;
    for (final j in orderItems) {
      final item = items.where((m) => m.id == toI(j['food_id'])).firstOrNull;
      if (item == null || !item.available) continue;
      final variant = item.variants.where((v) => v.id == toI(j['variant_id'])).firstOrNull;
      if (item.variants.isNotEmpty && variant == null) continue;
      final ids = (j['addon_ids'] is List) ? (j['addon_ids'] as List).map(toI).toSet() : <int>{};
      addToCart(CartLine(item: item, variant: variant, addons: item.addons.where((a) => ids.contains(a.id)).toList(), note: str(j['note']), qty: toI(j['qty']).clamp(1, 50)));
      added++;
    }
    return added;
  }

  void goTab(int t, {int? category, String filter = '', bool search = false}) {
    tab = t;
    menuCategory = category;
    menuFilter = filter;
    focusSearch = search;
    notifyListeners();
  }

  void toggleVeg() {
    vegOnly = !vegOnly;
    _prefs?.setBool('veg', vegOnly);
    notifyListeners();
  }

  void toggleFav(int id) {
    if (!favs.remove(id)) favs.add(id);
    _prefs?.setStringList('favs', favs.map((e) => '$e').toList());
    notifyListeners();
  }

  /// Items after the global VEG switch
  List<FoodItem> get visibleItems => vegOnly ? items.where((i) => i.veg).toList() : items;

  /// Photo to show for a category (first dish with a photo)
  String? categoryImage(int categoryId) => items.where((i) => i.categoryId == categoryId && (i.image ?? '').isNotEmpty).firstOrNull?.image;

  String get deliverySubtitle {
    final t = (restaurant['timing'] ?? '').toString();
    return isOpen ? 'Open now · $t' : 'Closed now · opens ${restaurant['opening_time'] ?? ''}';
  }
}
