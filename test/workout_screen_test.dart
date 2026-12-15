import 'dart:convert';

import 'package:fitness_app/screens/home_screen.dart';
import 'package:fitness_app/services/api_service.dart';
import 'package:fitness_app/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  testWidgets('dashboard saves weekly workout and daily step goals', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final today = DateTime.now();
    final todayKey =
        '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final storedGoals = <String, Object?>{
      'weekly_workout_goal': null,
      'daily_step_goal': null,
    };
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/api/goals/42') {
        return http.Response(jsonEncode(storedGoals), 200);
      }
      if (request.method == 'PUT' && request.url.path == '/api/goals') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['weekly_workout_goal'] != null) {
          storedGoals['weekly_workout_goal'] = body['weekly_workout_goal'];
        }
        if (body['daily_step_goal'] != null) {
          storedGoals['daily_step_goal'] = body['daily_step_goal'];
        }
        return http.Response(jsonEncode(storedGoals), 200);
      }
      if (request.method == 'GET' && request.url.path == '/api/workouts/42') {
        return http.Response(jsonEncode([]), 200);
      }
      if (request.method == 'GET' && request.url.path == '/api/routines/42') {
        return http.Response(jsonEncode([]), 200);
      }
      if (request.method == 'GET' &&
          request.url.path == '/api/workout_stats/42') {
        return http.Response(
          jsonEncode({
            'workouts': 8,
            'workouts_this_week': 2,
            'minutes': 120,
            'recent': [],
          }),
          200,
        );
      }
      if (request.method == 'GET' && request.url.path == '/api/steps/42') {
        return http.Response(
          jsonEncode({
            'date': request.url.queryParameters['date'],
            'steps': request.url.queryParameters['date'] == todayKey ? 4000 : 0,
          }),
          200,
        );
      }
      if (request.method == 'GET' &&
          request.url.path == '/api/progression/42') {
        return http.Response(jsonEncode([]), 200);
      }
      return http.Response(jsonEncode({'error': 'Unexpected request'}), 500);
    });
    addTearDown(client.close);
    final apiService = ApiService(client: client, baseUrl: 'http://api.test');
    addTearDown(apiService.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          username: 'Alex',
          userId: '42',
          enableStepTracking: false,
          workoutApiService: apiService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final workoutCard = find.byKey(const ValueKey('workouts-goal-card'));
    await tester.ensureVisible(workoutCard);
    await tester.tap(workoutCard);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('Workouts per week-goal-input')),
      '3 workouts',
    );
    await tester.tap(find.text('Save goal'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byKey(const ValueKey('workouts-goal-progress')),
          )
          .value,
      closeTo(2 / 3, 0.001),
    );

    final stepsCard = find.byKey(const ValueKey('steps-goal-card'));
    await tester.ensureVisible(stepsCard);
    await tester.tap(stepsCard);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('Steps per day-goal-input')),
      '8000 steps',
    );
    await tester.tap(find.text('Save goal'));
    await tester.pumpAndSettle();
    expect(find.text('4000 / 8000'), findsOneWidget);
    expect(find.text('Goal reached 0/7 days'), findsOneWidget);
    expect(find.byKey(const ValueKey('weekly-steps-chart')), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.byKey(const ValueKey('steps-goal-progress')),
          )
          .value,
      0.5,
    );
    expect(storedGoals['weekly_workout_goal'], 3);
    expect(storedGoals['daily_step_goal'], 8000);
  });

  testWidgets('creates a routine and edits each exercise on its own screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final referenceTime = DateTime.now();
    final sevenDaysAgo = DateTime(
      referenceTime.year,
      referenceTime.month,
      referenceTime.day,
    ).subtract(const Duration(days: 7));
    final sixDaysAgo = DateTime(
      referenceTime.year,
      referenceTime.month,
      referenceTime.day,
    ).subtract(const Duration(days: 6));
    final previousMonth = DateTime(
      referenceTime.year,
      referenceTime.month - 1,
      1,
    );
    final lastDayOfPreviousMonth = DateTime(
      previousMonth.year,
      previousMonth.month + 1,
      0,
    ).day;
    final sameDatePreviousMonth = DateTime(
      previousMonth.year,
      previousMonth.month,
      referenceTime.day > lastDayOfPreviousMonth
          ? lastDayOfPreviousMonth
          : referenceTime.day,
    );
    Map<String, dynamic>? storedRoutine;
    List<dynamic> completedExercises = [];
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/api/workouts/42') {
        return http.Response(
          jsonEncode([
            {'workout_id': 12, 'workout_name': 'Squat', 'muscle_group': 'Legs'},
          ]),
          200,
        );
      }
      if (request.method == 'GET' && request.url.path == '/api/routines/42') {
        return http.Response(
          jsonEncode(storedRoutine == null ? [] : [storedRoutine]),
          200,
        );
      }
      if (request.method == 'GET' &&
          request.url.path == '/api/workout_stats/42') {
        return http.Response(
          jsonEncode({
            'workouts': completedExercises.isEmpty ? 0 : 1,
            'workouts_this_week': completedExercises.isEmpty ? 0 : 1,
            'minutes': completedExercises.isEmpty ? 0 : 1,
            'recent': [],
          }),
          200,
        );
      }
      if (request.method == 'GET' &&
          request.url.path == '/api/progression/42') {
        return http.Response(
          jsonEncode([
            {
              'id': '7',
              'name': 'Full Body',
              'exercises': [
                {
                  'id': '12',
                  'name': 'Squat',
                  'points': [
                    {
                      'session_id': '90',
                      'completed_at': referenceTime
                          .subtract(const Duration(days: 40))
                          .toUtc()
                          .toIso8601String(),
                      'weight_kg': 40,
                      'reps': 4,
                    },
                    {
                      'session_id': '91',
                      'completed_at': sameDatePreviousMonth
                          .toUtc()
                          .toIso8601String(),
                      'weight_kg': 45,
                      'reps': 4,
                    },
                    {
                      'session_id': '92',
                      'completed_at': sevenDaysAgo.toUtc().toIso8601String(),
                      'weight_kg': 42,
                      'reps': 3,
                    },
                    {
                      'session_id': '93',
                      'completed_at': sixDaysAgo.toUtc().toIso8601String(),
                      'weight_kg': 50,
                      'reps': 4,
                    },
                    {
                      'session_id': '100',
                      'completed_at': referenceTime
                          .subtract(const Duration(hours: 2))
                          .toUtc()
                          .toIso8601String(),
                      'weight_kg': 55,
                      'reps': 5,
                    },
                    {
                      'session_id': '101',
                      'completed_at': referenceTime
                          .subtract(const Duration(hours: 1))
                          .toUtc()
                          .toIso8601String(),
                      'weight_kg': 60,
                      'reps': 6,
                    },
                  ],
                },
              ],
            },
            {
              'id': '8',
              'name': 'Leg Day',
              'exercises': [
                {
                  'id': '13',
                  'name': 'Lunge',
                  'points': [
                    {
                      'session_id': '200',
                      'completed_at': '2026-12-14T09:00:00.000Z',
                      'weight_kg': 40,
                      'reps': 10,
                    },
                    {
                      'session_id': '201',
                      'completed_at': '2026-12-14T11:00:00.000Z',
                      'weight_kg': 45,
                      'reps': 12,
                    },
                  ],
                },
              ],
            },
          ]),
          200,
        );
      }
      if (request.method == 'GET' && request.url.path == '/api/steps/42') {
        return http.Response(
          jsonEncode({'date': '2026-12-14', 'steps': 0}),
          200,
        );
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/create_routine') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final exercises = (body['exercises'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .asMap()
            .entries
            .map(
              (entry) => {
                ...entry.value,
                'workout_id': entry.value['workout_id'] ?? 20 + entry.key,
                'user_workout_id': 50 + entry.key,
              },
            )
            .toList();
        storedRoutine = {
          'routine_id': 7,
          'routine_name': body['routine_name'],
          'user_id': 42,
          'exercises': exercises,
        };
        return http.Response(jsonEncode({'routine': storedRoutine}), 201);
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/workout_sessions') {
        return http.Response(jsonEncode({'session_id': 101}), 201);
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/workout_sessions/101/finish') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        completedExercises = body['completed_exercises'] as List<dynamic>;
        final routineExercises =
            storedRoutine!['exercises'] as List<Map<String, dynamic>>;
        for (final completedExercise
            in completedExercises.cast<Map<String, dynamic>>()) {
          final routineExercise = routineExercises.firstWhere(
            (exercise) =>
                exercise['workout_id'].toString() ==
                completedExercise['workout_id'].toString(),
          );
          final routineSets = routineExercise['sets'] as List<dynamic>;
          for (final performedSet
              in (completedExercise['sets'] as List<dynamic>)
                  .cast<Map<String, dynamic>>()) {
            routineSets[(performedSet['set_number'] as int) - 1] = {
              'kg': performedSet['kg'],
              'reps': performedSet['reps'],
            };
          }
        }
        return http.Response(jsonEncode({'message': 'Workout completed'}), 200);
      }
      return http.Response(
        jsonEncode({
          'error': 'Unexpected request: ${request.method} ${request.url}',
        }),
        500,
      );
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          username: 'Alex',
          userId: '42',
          enableStepTracking: false,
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
    final loadedRoutines = await ApiService(
      client: client,
      baseUrl: 'http://api.test',
    ).getRoutines(userId: '42');
    expect(loadedRoutines.single.id, '7');
    expect(loadedRoutines.single.exercises, hasLength(2));

    await tester.tap(find.text('Start routine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('session-set-0-0')));
    await tester.enterText(
      find.byKey(const ValueKey('session-set-0-0-kg')),
      '62.5',
    );
    await tester.enterText(
      find.byKey(const ValueKey('session-set-0-0-reps')),
      '9',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('session-set-0-0')));
    await tester.tap(find.byKey(const ValueKey('session-set-0-0')));
    await tester.tap(find.text('Finish workout'));
    await tester.pumpAndSettle();
    expect(completedExercises, hasLength(1));
    expect(completedExercises.single, {
      'workout_id': '12',
      'user_workout_id': '50',
      'name': 'Squat',
      'muscle_group': 'Legs',
      'sets': [
        {'set_number': 1, 'kg': 62.5, 'reps': 9},
      ],
    });
    expect(find.text('Workout saved: Full Body'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButton<String>), findsNWidgets(2));
    expect(find.text('Routine'), findsOneWidget);
    expect(find.text('Exercise'), findsOneWidget);
    expect(find.text('Progression kg'), findsOneWidget);
    expect(find.text('+20 kg'), findsOneWidget);
    expect(find.text('+2 reps'), findsOneWidget);
    final periodSelector = find.byKey(
      const ValueKey('progression-period-selector'),
    );
    await tester.ensureVisible(periodSelector);
    await tester.tap(periodSelector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 day').last);
    await tester.pumpAndSettle();
    expect(find.text('+5 kg'), findsOneWidget);
    expect(find.text('+1 reps'), findsOneWidget);
    await tester.tap(periodSelector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 week').last);
    await tester.pumpAndSettle();
    expect(find.text('+10 kg'), findsOneWidget);
    expect(find.text('+2 reps'), findsOneWidget);
    await tester.tap(periodSelector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 month').last);
    await tester.pumpAndSettle();
    expect(find.text('+15 kg'), findsOneWidget);
    expect(find.text('+2 reps'), findsOneWidget);
    final routineSelector = find.byKey(
      const ValueKey('progression-routine-selector'),
    );
    await tester.ensureVisible(routineSelector);
    await tester.tap(routineSelector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leg Day').last);
    await tester.pumpAndSettle();
    expect(find.text('Lunge'), findsOneWidget);
    expect(find.text('+2 reps'), findsOneWidget);
    await tester.tap(find.text('Workouts').last);
    await tester.pumpAndSettle();
    expect(find.text('Full Body'), findsOneWidget);
    await tester.tap(find.text('Start routine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('session-set-0-0-kg')))
          .controller
          ?.text,
      '62.5',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('session-set-0-0-reps')))
          .controller
          ?.text,
      '9',
    );
  });
}
