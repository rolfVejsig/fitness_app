import 'dart:convert';

import 'package:fitness_app/screens/home_screen.dart';
import 'package:fitness_app/services/api_service.dart';
import 'package:fitness_app/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('profile destination shows user profile and can log out', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(username: 'Alex')),
    );

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();

    expect(find.text('Profile'), findsAtLeastNWidgets(1));
    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Fitness member'), findsOneWidget);
    expect(find.text('Personal details'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);

    await tester.ensureVisible(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Username or email'), findsOneWidget);
  });

  testWidgets('creates a routine and edits each exercise on its own screen', (
    tester,
  ) async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/workouts');
      return http.Response(
        jsonEncode([
          {'workout_name': 'Squat', 'muscle_group': 'Legs'},
        ]),
        200,
      );
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          username: 'Alex',
          workoutApiService: ApiService(
            client: client,
            baseUrl: 'http://api.test',
          ),
        ),
      ),
    );

    await tester.tap(find.text('Workouts').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New routine'));
    await tester.pumpAndSettle();
    expect(find.text('Create Routine'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).cursorColor,
      AppColors.accent,
    );

    await tester.enterText(find.byType(TextField).first, 'Full Body');
    await tester.tap(find.text('Add exercise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Squat'));
    await tester.pumpAndSettle();
    expect(find.text('Exercise'), findsOneWidget);
    expect(find.text('Note'), findsNothing);
    expect(find.text('Rest: OFF'), findsNothing);
    expect(find.byKey(const ValueKey('set-0-kg')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('set-0-kg')), '60');
    await tester.enterText(find.byKey(const ValueKey('set-0-reps')), '8');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add exercise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create a custom exercise'));
    await tester.pumpAndSettle();
    final exerciseNameField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Exercise name',
    );
    final muscleGroupField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Muscle group',
    );
    expect(
      tester.widget<TextField>(exerciseNameField).cursorColor,
      AppColors.accent,
    );
    await tester.enterText(exerciseNameField, 'Plank');
    await tester.enterText(muscleGroupField, 'Core');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Exercise'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('set-0-kg')), '10');
    await tester.enterText(find.byKey(const ValueKey('set-0-reps')), '30');
    await tester.tap(find.text('Add Set'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('set-3-reps')), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Full Body'), findsOneWidget);
    expect(find.text('Plank'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Full Body'), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Plank'), findsOneWidget);
    expect(find.text('4 sets'), findsOneWidget);
    expect(find.text('Start routine'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Workouts').last);
    await tester.pumpAndSettle();
    expect(find.text('Full Body'), findsOneWidget);
  });
}
