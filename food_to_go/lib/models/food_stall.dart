import 'food_item.dart';

class FoodStall {
  final String id;
  String name;
  String description;
  String imageUrl;
  String contactPhone;
  String contactEmail;
  int likeCount;
  bool ordersPaused;
  String? opensAt;
  String? closesAt;
  int pickupMinutes;

  bool get acceptsOrders {
    if (ordersPaused) return false;
    final opens = opensAt;
    final closes = closesAt;
    if (opens == null || closes == null || opens == closes) return true;

    final campusTime = DateTime.now().toUtc().add(const Duration(hours: 8));
    final hour = campusTime.hour.toString().padLeft(2, '0');
    final minute = campusTime.minute.toString().padLeft(2, '0');
    final now = '$hour:$minute';
    final afterOpening = now.compareTo(opens) >= 0;
    final beforeClosing = now.compareTo(closes) < 0;
    return opens.compareTo(closes) < 0
        ? afterOpening && beforeClosing
        : afterOpening || beforeClosing;
  }

  final List<FoodItem> menu;

  FoodStall({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    this.contactPhone = '',
    this.contactEmail = '',
    this.likeCount = 0,
    this.ordersPaused = false,
    this.opensAt,
    this.closesAt,
    this.pickupMinutes = 15,
    required this.menu,
  });

  factory FoodStall.fromMap(
    Map<String, dynamic> row, {
    required List<FoodItem> menu,
  }) {
    return FoodStall(
      id: row['id'] as String,
      name: row['name'] as String,
      description: row['description'] as String? ?? '',
      imageUrl: row['image_url'] as String? ?? '',
      contactPhone: row['contact_phone'] as String? ?? '',
      contactEmail: row['contact_email'] as String? ?? '',
      likeCount: row['like_count'] as int? ?? 0,
      ordersPaused: row['orders_paused'] == true,
      opensAt: (row['opens_at'] as String?)?.substring(0, 5),
      closesAt: (row['closes_at'] as String?)?.substring(0, 5),
      pickupMinutes: row['pickup_minutes'] as int? ?? 15,
      menu: menu,
    );
  }
}
