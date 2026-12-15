import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/workout_routine.dart';

class ApiService {
  ApiService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _baseUrl = baseUrl ?? defaultBaseUrl;

  static const _configuredBaseUrl = String.fromEnvironment('FITNESS_API_URL');

  static String get defaultBaseUrl {
    if (_configuredBaseUrl.isNotEmpty) return _configuredBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  final http.Client _client;
  final bool _ownsClient;
  final String _baseUrl;

  Future<ApiUser> login({
    required String usernameOrEmail,
    required String password,
  }) async {
    final response = await _post('login', {
      'login': usernameOrEmail,
      'password': password,
    });
    return ApiUser.fromResponse(response);
  }

  Future<ApiUser> signUp({
    required String username,
    required String email,
    required String password,
  }) async {
    final response = await _post('sign_up', {
      'name': username,
      'username': username,
      'email': email,
      'password': password,
    });
    return ApiUser.fromResponse(response);
  }

  Future<List<ApiWorkout>> getWorkouts({required String userId}) async {
    final response = await _get('workouts/$userId');
    if (response is! List<dynamic>) {
      throw const ApiException(
        'The fitness API returned an invalid workouts response.',
      );
    }
    return response.map(ApiWorkout.fromResponse).toList();
  }

  Future<List<WorkoutRoutine>> getRoutines({required String userId}) async {
    final response = await _get('routines/$userId');
    if (response is! List<dynamic>) {
      throw const ApiException(
        'The fitness API returned an invalid routines response.',
      );
    }
    return response.map(_routineFromResponse).toList();
  }

  Future<WorkoutRoutine> createRoutine({
    required String userId,
    required WorkoutRoutine routine,
  }) async {
    final response = await _post('create_routine', {
      'routine_name': routine.name,
      'user_id': userId,
      'exercises': _exercisesToJson(routine.exercises),
    });
    return _routineFromResponse(response['routine']);
  }

  Future<WorkoutRoutine> updateRoutine({
    required String userId,
    required WorkoutRoutine routine,
  }) async {
    final routineId = routine.id;
    if (routineId == null) {
      throw const ApiException('Cannot update a routine without an ID.');
    }
    final response = await _post('update_routine', {
      'routine_id': routineId,
      'routine_name': routine.name,
      'user_id': userId,
      'exercises': _exercisesToJson(routine.exercises),
    });
    return _routineFromResponse(response['routine']);
  }

  Future<void> deleteRoutine({
    required String userId,
    required String routineId,
  }) async {
    await _delete(
      'delete_routine/$routineId?user_id=${Uri.encodeQueryComponent(userId)}',
    );
  }

  Future<String> startWorkoutSession({
    required String userId,
    required String routineId,
  }) async {
    final response = await _post('workout_sessions', {
      'user_id': userId,
      'routine_id': routineId,
    });
    final sessionId = response['session_id'];
    if (sessionId is! String && sessionId is! num) {
      throw const ApiException(
        'The fitness API did not return a workout session ID.',
      );
    }
    return sessionId.toString();
  }

  Future<void> finishWorkoutSession({
    required String userId,
    required String sessionId,
    required List<Map<String, Object?>> completedExercises,
  }) async {
    await _post('workout_sessions/$sessionId/finish', {
      'user_id': userId,
      'completed_exercises': completedExercises,
    });
  }

  Future<void> cancelWorkoutSession({
    required String userId,
    required String sessionId,
  }) async {
    await _delete(
      'workout_sessions/$sessionId?user_id=${Uri.encodeQueryComponent(userId)}',
    );
  }

  Future<ApiWorkoutStats> getWorkoutStats({required String userId}) async {
    return ApiWorkoutStats.fromResponse(await _get('workout_stats/$userId'));
  }

  Future<List<ApiRoutineProgression>> getExerciseProgression({
    required String userId,
  }) async {
    final response = await _get('progression/$userId');
    if (response is! List<dynamic>) {
      throw const ApiException(
        'The fitness API returned an invalid exercise progression response.',
      );
    }
    return response.map(ApiRoutineProgression.fromResponse).toList();
  }

  Future<int> getDailySteps({
    required String userId,
    required String date,
  }) async {
    final response = await _get(
      'steps/$userId?date=${Uri.encodeQueryComponent(date)}',
    );
    if (response is! Map<String, dynamic> || response['steps'] is! num) {
      throw const ApiException(
        'The fitness API returned an invalid daily steps response.',
      );
    }
    return (response['steps'] as num).toInt();
  }

  Future<ApiUserGoals> getUserGoals({required String userId}) async {
    return ApiUserGoals.fromResponse(await _get('goals/$userId'));
  }

  Future<ApiUserGoals> saveUserGoals({
    required String userId,
    int? weeklyWorkoutGoal,
    int? dailyStepGoal,
  }) async {
    return ApiUserGoals.fromResponse(
      await _put('goals', {
        'user_id': userId,
        'weekly_workout_goal': weeklyWorkoutGoal,
        'daily_step_goal': dailyStepGoal,
      }),
    );
  }

  Future<void> saveDailySteps({
    required String userId,
    required String date,
    required int steps,
  }) async {
    await _put('steps', {'user_id': userId, 'step_date': date, 'steps': steps});
  }

  Future<Object?> _get(String endpoint) async {
    late final http.Response response;
    try {
      response = await _client
          .get(Uri.parse('$_baseUrl/api/$endpoint'))
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } on http.ClientException {
      throw const ApiException(
        'Could not connect to the fitness API. Check that the server is running.',
      );
    }
    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, Object?> body,
  ) async {
    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseUrl/api/$endpoint'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } on http.ClientException {
      throw const ApiException(
        'Could not connect to the fitness API. Check that the server is running.',
      );
    }

    late final Object? decodedResponse;
    try {
      decodedResponse = jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'The fitness API returned an invalid response '
        '(HTTP ${response.statusCode}).',
      );
    }

    if (decodedResponse is! Map<String, dynamic>) {
      throw const ApiException('The fitness API returned an invalid response.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decodedResponse['error'];
      throw ApiException(
        error is String ? error : 'Request failed (${response.statusCode}).',
      );
    }

    return decodedResponse;
  }

  Future<Map<String, dynamic>> _put(
    String endpoint,
    Map<String, Object?> body,
  ) async {
    late final http.Response response;
    try {
      response = await _client
          .put(
            Uri.parse('$_baseUrl/api/$endpoint'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } on http.ClientException {
      throw const ApiException(
        'Could not connect to the fitness API. Check that the server is running.',
      );
    }
    final decodedResponse = _decodeResponse(response);
    if (decodedResponse is! Map<String, dynamic>) {
      throw const ApiException('The fitness API returned an invalid response.');
    }
    return decodedResponse;
  }

  Future<void> _delete(String endpoint) async {
    late final http.Response response;
    try {
      response = await _client
          .delete(Uri.parse('$_baseUrl/api/$endpoint'))
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException('The server took too long to respond.');
    } on http.ClientException {
      throw const ApiException(
        'Could not connect to the fitness API. Check that the server is running.',
      );
    }
    _decodeResponse(response);
  }

  Object? _decodeResponse(http.Response response) {
    late final Object? decodedResponse;
    try {
      decodedResponse = jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'The fitness API returned an invalid response '
        '(HTTP ${response.statusCode}).',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decodedResponse is Map<String, dynamic>
          ? decodedResponse['error']
          : null;
      throw ApiException(
        error is String ? error : 'Request failed (${response.statusCode}).',
      );
    }
    return decodedResponse;
  }

  List<Map<String, Object?>> _exercisesToJson(List<RoutineExercise> exercises) {
    return exercises
        .map(
          (exercise) => {
            'workout_id': exercise.workoutId,
            'name': exercise.name,
            'muscle_group': exercise.muscleGroup,
            'sets': exercise.sets
                .map((set) => {'kg': set.kg, 'reps': set.reps})
                .toList(),
          },
        )
        .toList();
  }

  WorkoutRoutine _routineFromResponse(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const ApiException(
        'The fitness API returned an invalid routine entry.',
      );
    }
    final routineId = value['routine_id'];
    final name = value['routine_name'];
    final exercises = value['exercises'];
    if ((routineId is! String && routineId is! num) ||
        name is! String ||
        exercises is! List<dynamic>) {
      throw const ApiException(
        'A routine entry is missing its ID, name, or exercises.',
      );
    }

    return WorkoutRoutine(
      id: routineId.toString(),
      name: name,
      exercises: exercises.map((value) {
        if (value is! Map<String, dynamic> ||
            value['name'] is! String ||
            value['muscle_group'] is! String ||
            value['sets'] is! List<dynamic>) {
          throw const ApiException(
            'The fitness API returned an invalid routine exercise.',
          );
        }
        final workoutId = value['workout_id'];
        final userWorkoutId = value['user_workout_id'];
        if ((workoutId != null && workoutId is! String && workoutId is! num) ||
            (userWorkoutId != null &&
                userWorkoutId is! String &&
                userWorkoutId is! num)) {
          throw const ApiException(
            'The fitness API returned an invalid workout ID.',
          );
        }
        return RoutineExercise(
          workoutId: workoutId?.toString(),
          userWorkoutId: userWorkoutId?.toString(),
          name: value['name'] as String,
          muscleGroup: value['muscle_group'] as String,
          sets: (value['sets'] as List<dynamic>).map((set) {
            if (set is! Map<String, dynamic>) {
              throw const ApiException(
                'The fitness API returned an invalid exercise set.',
              );
            }
            final kg = set['kg'];
            final reps = set['reps'];
            if ((kg != null && kg is! num) || (reps != null && reps is! num)) {
              throw const ApiException(
                'The fitness API returned invalid set values.',
              );
            }
            return ExerciseSet(
              kg: (kg as num?)?.toDouble(),
              reps: (reps as num?)?.toInt(),
            );
          }).toList(),
        );
      }).toList(),
    );
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}

class ApiWorkout {
  const ApiWorkout({this.id, required this.name, required this.muscleGroup});

  final String? id;
  final String name;
  final String muscleGroup;

  factory ApiWorkout.fromResponse(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const ApiException(
        'The fitness API returned an invalid workout entry.',
      );
    }

    final id = value['workout_id'] ?? value['id'];
    final name =
        value['workout_name'] ?? value['name'] ?? value['exercise_name'];
    final muscleGroup =
        value['muscle_group'] ?? value['muscle'] ?? value['target_muscle'];
    if ((id != null && id is! String && id is! num) ||
        name is! String ||
        name.trim().isEmpty) {
      throw const ApiException(
        'A workout entry is missing its name or has an invalid ID.',
      );
    }

    return ApiWorkout(
      id: id?.toString(),
      name: name,
      muscleGroup: muscleGroup is String && muscleGroup.trim().isNotEmpty
          ? muscleGroup
          : 'Other',
    );
  }
}

class ApiWorkoutStats {
  const ApiWorkoutStats({
    required this.workouts,
    required this.workoutsThisWeek,
    required this.minutes,
    required this.recent,
  });

  final int workouts;
  final int workoutsThisWeek;
  final int minutes;
  final List<ApiWorkoutSession> recent;

  factory ApiWorkoutStats.fromResponse(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['workouts'] is! num ||
        value['workouts_this_week'] is! num ||
        value['minutes'] is! num ||
        value['recent'] is! List<dynamic>) {
      throw const ApiException(
        'The fitness API returned invalid workout statistics.',
      );
    }

    return ApiWorkoutStats(
      workouts: (value['workouts'] as num).toInt(),
      workoutsThisWeek: (value['workouts_this_week'] as num).toInt(),
      minutes: (value['minutes'] as num).toInt(),
      recent: (value['recent'] as List<dynamic>)
          .map(ApiWorkoutSession.fromResponse)
          .toList(),
    );
  }
}

class ApiWorkoutSession {
  const ApiWorkoutSession({
    required this.name,
    required this.completedAt,
    required this.durationSeconds,
    required this.setsCompleted,
    required this.volumeKg,
  });

  final String name;
  final DateTime completedAt;
  final int durationSeconds;
  final int setsCompleted;
  final double volumeKg;

  factory ApiWorkoutSession.fromResponse(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['routine_name'] is! String ||
        value['completed_at'] is! String ||
        value['duration_seconds'] is! num ||
        value['sets_completed'] is! num ||
        value['volume_kg'] is! num) {
      throw const ApiException(
        'The fitness API returned an invalid workout session.',
      );
    }
    final completedAt = DateTime.tryParse(value['completed_at'] as String);
    if (completedAt == null) {
      throw const ApiException(
        'The fitness API returned an invalid completion date.',
      );
    }
    return ApiWorkoutSession(
      name: value['routine_name'] as String,
      completedAt: completedAt,
      durationSeconds: (value['duration_seconds'] as num).toInt(),
      setsCompleted: (value['sets_completed'] as num).toInt(),
      volumeKg: (value['volume_kg'] as num).toDouble(),
    );
  }
}

class ApiRoutineProgression {
  const ApiRoutineProgression({
    required this.id,
    required this.name,
    required this.exercises,
  });

  final String id;
  final String name;
  final List<ApiExerciseProgression> exercises;

  factory ApiRoutineProgression.fromResponse(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['name'] is! String ||
        value['exercises'] is! List<dynamic>) {
      throw const ApiException(
        'The fitness API returned an invalid routine progression.',
      );
    }
    return ApiRoutineProgression(
      id: value['id'] as String,
      name: value['name'] as String,
      exercises: (value['exercises'] as List<dynamic>)
          .map(ApiExerciseProgression.fromResponse)
          .toList(),
    );
  }
}

class ApiExerciseProgression {
  const ApiExerciseProgression({
    required this.id,
    required this.name,
    required this.points,
  });

  final String id;
  final String name;
  final List<ApiProgressionPoint> points;

  factory ApiExerciseProgression.fromResponse(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        value['name'] is! String ||
        value['points'] is! List<dynamic>) {
      throw const ApiException(
        'The fitness API returned an invalid exercise progression.',
      );
    }
    return ApiExerciseProgression(
      id: value['id'] as String,
      name: value['name'] as String,
      points: (value['points'] as List<dynamic>)
          .map(ApiProgressionPoint.fromResponse)
          .toList(),
    );
  }
}

class ApiProgressionPoint {
  const ApiProgressionPoint({
    required this.sessionId,
    required this.completedAt,
    required this.weightKg,
    required this.reps,
  });

  final String sessionId;
  final DateTime completedAt;
  final double? weightKg;
  final int? reps;

  factory ApiProgressionPoint.fromResponse(Object? value) {
    if (value is! Map<String, dynamic> ||
        (value['session_id'] is! String && value['session_id'] is! num) ||
        value['completed_at'] is! String ||
        (value['weight_kg'] != null && value['weight_kg'] is! num) ||
        (value['reps'] != null && value['reps'] is! num)) {
      throw const ApiException(
        'The fitness API returned an invalid progression point.',
      );
    }
    final completedAt = DateTime.tryParse(value['completed_at'] as String);
    if (completedAt == null) {
      throw const ApiException(
        'The fitness API returned an invalid progression date.',
      );
    }
    return ApiProgressionPoint(
      sessionId: value['session_id'].toString(),
      completedAt: completedAt,
      weightKg: (value['weight_kg'] as num?)?.toDouble(),
      reps: (value['reps'] as num?)?.toInt(),
    );
  }
}

class ApiUserGoals {
  const ApiUserGoals({
    required this.weeklyWorkoutGoal,
    required this.dailyStepGoal,
  });

  final int? weeklyWorkoutGoal;
  final int? dailyStepGoal;

  factory ApiUserGoals.fromResponse(Object? value) {
    if (value is! Map<String, dynamic> ||
        !value.containsKey('weekly_workout_goal') ||
        !value.containsKey('daily_step_goal')) {
      throw const ApiException('The fitness API returned invalid user goals.');
    }

    int? parseGoal(Object? goal) {
      if (goal == null) return null;
      if (goal is! num || goal < 1 || goal.toInt() != goal) {
        throw const ApiException('The fitness API returned invalid user goals.');
      }
      return goal.toInt();
    }

    return ApiUserGoals(
      weeklyWorkoutGoal: parseGoal(value['weekly_workout_goal']),
      dailyStepGoal: parseGoal(value['daily_step_goal']),
    );
  }
}

class ApiUser {
  const ApiUser({required this.id, required this.username});

  final String id;
  final String username;

  factory ApiUser.fromResponse(Map<String, dynamic> response) {
    final user = response['user'];
    final id = user is Map<String, dynamic> ? user['id'] : null;
    if (user is! Map<String, dynamic> ||
        (id is! String && id is! num) ||
        user['username'] is! String) {
      throw const ApiException(
        'The fitness API response did not include a user ID and username.',
      );
    }

    return ApiUser(id: id.toString(), username: user['username'] as String);
  }
}

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
