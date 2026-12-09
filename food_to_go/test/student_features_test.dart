import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_to_go/models/food_item.dart';
import 'package:food_to_go/models/food_stall.dart';
import 'package:food_to_go/screens/notifications_screen.dart';
import 'package:food_to_go/screens/reports_concerns_screen.dart';
import 'package:food_to_go/services/app_data.dart';

class _StudentData extends AppData {
  _StudentData() : super.withStalls([]);

  bool productSeen = false;
  String? submittedSubject;

  @override
  Future<List<Map<String, dynamic>>> loadRecentProducts({int days = 7}) async =>
      [
        {'id': 'rice', 'name': 'Rice Bowl', 'seen': productSeen},
      ];

  @override
  Future<(FoodItem, FoodStall)> loadNotifiedProduct(String id) async {
    final food = FoodItem(
      id: id,
      name: 'Rice Bowl',
      description: '',
      imageUrl: '',
      soloPrice: 50,
      mealPrice: 75,
    );
    return (
      food,
      FoodStall(
        id: 'cafe',
        name: 'Cafe',
        description: '',
        imageUrl: '',
        menu: [food],
      ),
    );
  }

  @override
  Future<void> markProductSeen(String id) async => productSeen = true;

  @override
  Future<void> submitFeedback({
    required String kind,
    required String subject,
    required String description,
    String? stallId,
  }) async {
    expect(kind, 'Report');
    expect(description, 'Please check the menu.');
    submittedSubject = subject;
  }
}

void main() {
  testWidgets('new product opens its details and clears the badge', (
    tester,
  ) async {
    final data = _StudentData();
    addTearDown(data.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(actions: [NotificationButton(appData: data)]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rice Bowl'));
    await tester.pumpAndSettle();
    expect(find.text('Customize Order'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
  });

  testWidgets('student report is sent with the entered details', (
    tester,
  ) async {
    final data = _StudentData();
    addTearDown(data.dispose);
    await tester.pumpWidget(
      MaterialApp(home: ReportsConcernsScreen(appData: data)),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Subject'),
      'Menu issue',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Description'),
      'Please check the menu.',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();
    expect(data.submittedSubject, 'Menu issue');
    expect(find.text('Sent to the administrator.'), findsOneWidget);
  });
}
