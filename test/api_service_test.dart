import 'dart:convert';

import 'package:fitness_app/models/workout_routine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_app/services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'login sends the API login field and returns the account username',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/login');
        expect(jsonDecode(request.body), {
          'login': 'runner',
          'password': 'secret',
        });
        return http.Response(
          jsonEncode({
            'user': {'id': 42, 'username': 'runner'},
          }),
          200,
        );
      });
      addTearDown(client.close);

      final service = ApiService(client: client, baseUrl: 'http://api.test');
      final user = await service.login(
        usernameOrEmail: 'runner',
        password: 'secret',
      );

      expect(user.username, 'runner');
      expect(user.id, '42');
    },
  );

  test(
    'sign up sends username as the API name and surfaces API errors',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/sign_up');
        expect(jsonDecode(request.body), {
          'name': 'runner',
          'username': 'runner',
          'email': 'runner@example.com',
          'password': 'Stronger1!',
        });
        return http.Response(
          jsonEncode({'error': 'Username or email already exists'}),
          409,
        );
      });
      addTearDown(client.close);

      final service = ApiService(client: client, baseUrl: 'http://api.test');

      await expectLater(
        service.signUp(
          username: 'runner',
          email: 'runner@example.com',
          password: 'Stronger1!',
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Username or email already exists',
          ),
        ),
      );
    },
  );

  test('workout catalog loads IDs, names, and muscle groups', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/workouts/42');
      return http.Response(
        jsonEncode([
          {
            'workout_id': 12,
            'workout_name': 'Dumbbell row',
            'muscle_group': 'Back',
          },
        ]),
        200,
      );
    });
    addTearDown(client.close);

    final service = ApiService(client: client, baseUrl: 'http://api.test');
    final workouts = await service.getWorkouts(userId: '42');

    expect(workouts, hasLength(1));
    expect(workouts.single.id, '12');
    expect(workouts.single.name, 'Dumbbell row');
    expect(workouts.single.muscleGroup, 'Back');
  });

  test('workout catalog accepts rows that do not include an ID', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/workouts/42');
      return http.Response(
        jsonEncode([
          {'workout_name': 'Push-ups', 'muscle_group': 'Chest'},
        ]),
        200,
      );
    });
    addTearDown(client.close);

    final service = ApiService(client: client, baseUrl: 'http://api.test');
    final workouts = await service.getWorkouts(userId: '42');

    expect(workouts.single.id, isNull);
    expect(workouts.single.name, 'Push-ups');
    expect(workouts.single.muscleGroup, 'Chest');
  });

  test(
    'routine create sends exercise sets and parses the saved routine',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/create_routine');
        expect(jsonDecode(request.body), {
          'routine_name': 'Push day',
          'user_id': '42',
          'exercises': [
            {
              'workout_id': '12',
              'name': 'Bench press',
              'muscle_group': 'Chest',
              'sets': [
                {'kg': 60.5, 'reps': 8},
              ],
            },
          ],
        });
        return http.Response(
          jsonEncode({
            'routine': {
              'routine_id': 7,
              'routine_name': 'Push day',
              'user_id': 42,
              'exercises': [
                {
                  'workout_id': 12,
                  'name': 'Bench press',
                  'muscle_group': 'Chest',
                  'sets': [
                    {'kg': 60.5, 'reps': 8},
                  ],
                },
              ],
            },
          }),
          201,
        );
      });
      addTearDown(client.close);

      final service = ApiService(client: client, baseUrl: 'http://api.test');
      final routine = await service.createRoutine(
        userId: '42',
        routine: const WorkoutRoutine(
          name: 'Push day',
          exercises: [
            RoutineExercise(
              workoutId: '12',
              name: 'Bench press',
              muscleGroup: 'Chest',
              sets: [ExerciseSet(kg: 60.5, reps: 8)],
            ),
          ],
        ),
      );

      expect(routine.id, '7');
      expect(routine.exercises.single.sets.single.kg, 60.5);
      expect(routine.exercises.single.sets.single.reps, 8);
    },
  );

  test(
    'workout completion sends performed sets and parses saved statistics',
    () async {
      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/workout_sessions') {
          expect(jsonDecode(request.body), {
            'user_id': '42',
            'routine_id': '7',
          });
          return http.Response(jsonEncode({'session_id': 73}), 201);
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/workout_sessions/73/finish') {
          expect(jsonDecode(request.body), {
            'user_id': '42',
            'completed_exercises': [
              {
                'name': 'Bench press',
                'muscle_group': 'Chest',
                'sets': [
                  {'kg': 60.5, 'reps': 8},
                ],
              },
            ],
          });
          return http.Response(
            jsonEncode({'message': 'Workout completed'}),
            200,
          );
        }
        expect(request.url.path, '/api/workout_stats/42');
        return http.Response(
          jsonEncode({
            'workouts': 1,
            'workouts_this_week': 1,
            'minutes': 12,
            'recent': [
              {
                'routine_name': 'Push day',
                'completed_at': '2026-12-14T12:00:00.000Z',
                'duration_seconds': 720,
                'sets_completed': 1,
                'volume_kg': 484,
              },
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);

      final service = ApiService(client: client, baseUrl: 'http://api.test');
      final sessionId = await service.startWorkoutSession(
        userId: '42',
        routineId: '7',
      );
      await service.finishWorkoutSession(
        userId: '42',
        sessionId: sessionId,
        completedExercises: [
          {
            'name': 'Bench press',
            'muscle_group': 'Chest',
            'sets': [
              {'kg': 60.5, 'reps': 8},
            ],
          },
        ],
      );
      final stats = await service.getWorkoutStats(userId: '42');

      expect(sessionId, '73');
      expect(stats.workouts, 1);
      expect(stats.workoutsThisWeek, 1);
      expect(stats.minutes, 12);
      expect(stats.recent.single.setsCompleted, 1);
      expect(stats.recent.single.volumeKg, 484);
    },
  );

  test('workout cancellation deletes the pending session for its user', () async {
    final client = MockClient((request) async {
      expect(request.method, 'DELETE');
      expect(request.url.path, '/api/workout_sessions/73');
      expect(request.url.queryParameters['user_id'], '42');
      return http.Response(
        jsonEncode({'message': 'Workout session cancelled.'}),
        200,
      );
    });
    addTearDown(client.close);

    final service = ApiService(client: client, baseUrl: 'http://api.test');
    await service.cancelWorkoutSession(userId: '42', sessionId: '73');
  });

  test(
    'user goals load from and save to the API without overwriting other goals',
    () async {
      final savedGoals = <String, Object?>{
        'weekly_workout_goal': null,
        'daily_step_goal': null,
      };
      final client = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/goals/42') {
          return http.Response(jsonEncode(savedGoals), 200);
        }
        expect(request.method, 'PUT');
        expect(request.url.path, '/api/goals');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['user_id'], '42');
        if (body['weekly_workout_goal'] != null) {
          savedGoals['weekly_workout_goal'] = body['weekly_workout_goal'];
        }
        if (body['daily_step_goal'] != null) {
          savedGoals['daily_step_goal'] = body['daily_step_goal'];
        }
        return http.Response(jsonEncode(savedGoals), 200);
      });
      addTearDown(client.close);

      final service = ApiService(client: client, baseUrl: 'http://api.test');
      final initialGoals = await service.getUserGoals(userId: '42');
      final weeklyGoals = await service.saveUserGoals(
        userId: '42',
        weeklyWorkoutGoal: 3,
      );
      final allGoals = await service.saveUserGoals(
        userId: '42',
        dailyStepGoal: 8000,
      );

      expect(initialGoals.weeklyWorkoutGoal, isNull);
      expect(initialGoals.dailyStepGoal, isNull);
      expect(weeklyGoals.weeklyWorkoutGoal, 3);
      expect(weeklyGoals.dailyStepGoal, isNull);
      expect(allGoals.weeklyWorkoutGoal, 3);
      expect(allGoals.dailyStepGoal, 8000);
    },
  );

  test(
    'exercise progression parses per-session weight and rep records',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/progression/42');
        return http.Response(
          jsonEncode([
            {
              'id': '7',
              'name': 'Push Day',
              'exercises': [
                {
                  'id': '12',
                  'name': 'Bench press',
                  'points': [
                    {
                      'session_id': '101',
                      'completed_at': '2026-12-14T10:00:00.000Z',
                      'weight_kg': 55,
                      'reps': 5,
                    },
                    {
                      'session_id': '102',
                      'completed_at': '2026-12-14T12:00:00.000Z',
                      'weight_kg': 60,
                      'reps': 5,
                    },
                  ],
                },
              ],
            },
          ]),
          200,
        );
      });
      addTearDown(client.close);

      final service = ApiService(client: client, baseUrl: 'http://api.test');
      final progressions = await service.getExerciseProgression(userId: '42');

      final pushDay = progressions.single;
      final benchPress = pushDay.exercises.single;
      expect(pushDay.name, 'Push Day');
      expect(benchPress.name, 'Bench press');
      expect(benchPress.points, hasLength(2));
      expect(benchPress.points.last.sessionId, '102');
      expect(benchPress.points.last.completedAt.day, 14);
      expect(benchPress.points.last.weightKg, 60);
      expect(benchPress.points.last.reps, 5);
    },
  );
}
