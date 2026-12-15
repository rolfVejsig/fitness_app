import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/workout_routine.dart';
import '../services/api_service.dart';

class WorkoutViewModel extends ChangeNotifier {
  WorkoutViewModel({required this.userId, required ApiService apiService})
    : _apiService = apiService;

  final String? userId;
  final ApiService _apiService;

  List<WorkoutRoutine> _routines = [];
  List<ApiWorkout> _workouts = [];
  bool _loadingWorkouts = true;
  bool _loadingRoutines = true;
  String? _workoutError;
  String? _routineError;
  bool _disposed = false;

  List<WorkoutRoutine> get routines => List.unmodifiable(_routines);
  List<ApiWorkout> get workouts => List.unmodifiable(_workouts);
  bool get loadingWorkouts => _loadingWorkouts;
  bool get loadingRoutines => _loadingRoutines;
  String? get workoutError => _workoutError;
  String? get routineError => _routineError;

  void initialize() {
    unawaited(loadWorkouts());
    unawaited(loadRoutines());
  }

  Future<void> loadWorkouts() async {
    final id = userId;
    if (id == null) {
      _workoutError = 'Sign in again to load exercises.';
      _loadingWorkouts = false;
      _notifyListeners();
      return;
    }
    _loadingWorkouts = true;
    _workoutError = null;
    _notifyListeners();
    try {
      _workouts = await _apiService.getWorkouts(userId: id);
      _loadingWorkouts = false;
      _notifyListeners();
    } on ApiException catch (error) {
      _workoutError = error.message;
      _loadingWorkouts = false;
      _notifyListeners();
    }
  }

  Future<void> loadRoutines() async {
    final id = userId;
    if (id == null) {
      _routineError = 'Sign in again to load your routines.';
      _loadingRoutines = false;
      _notifyListeners();
      return;
    }
    _loadingRoutines = true;
    _routineError = null;
    _notifyListeners();
    try {
      _routines = await _apiService.getRoutines(userId: id);
      _loadingRoutines = false;
      _notifyListeners();
    } on ApiException catch (error) {
      _routineError = error.message;
      _loadingRoutines = false;
      _notifyListeners();
    }
  }

  Future<WorkoutRoutine> createRoutine(WorkoutRoutine routine) async {
    final id = _requireUserId('create a routine');
    final savedRoutine = await _apiService.createRoutine(
      userId: id,
      routine: routine,
    );
    if (_disposed) return savedRoutine;
    _routines = [savedRoutine, ..._routines];
    _routineError = null;
    _notifyListeners();
    return savedRoutine;
  }

  Future<WorkoutRoutine> updateRoutine(WorkoutRoutine routine) async {
    final id = _requireUserId('edit a routine');
    final savedRoutine = await _apiService.updateRoutine(
      userId: id,
      routine: routine,
    );
    if (_disposed) return savedRoutine;
    _routines = _routines
        .map((item) => item.id == savedRoutine.id ? savedRoutine : item)
        .toList();
    _notifyListeners();
    return savedRoutine;
  }

  Future<void> deleteRoutine(WorkoutRoutine routine) async {
    final id = _requireUserId('delete a routine');
    final routineId = routine.id;
    if (routineId == null) {
      throw const ApiException('This routine is missing its saved ID.');
    }
    await _apiService.deleteRoutine(userId: id, routineId: routineId);
    if (_disposed) return;
    _routines = _routines.where((item) => item.id != routineId).toList();
    _notifyListeners();
  }

  Future<String> startWorkout(WorkoutRoutine routine) async {
    final id = _requireUserId('start a workout');
    final routineId = routine.id;
    if (routineId == null) {
      throw const ApiException(
        'This routine is missing its saved ID. Refresh and try again.',
      );
    }
    return _apiService.startWorkoutSession(userId: id, routineId: routineId);
  }

  Future<void> finishWorkout({
    required String sessionId,
    required List<Map<String, Object?>> completedExercises,
  }) async {
    final id = _requireUserId('save a workout');
    await _apiService.finishWorkoutSession(
      userId: id,
      sessionId: sessionId,
      completedExercises: completedExercises,
    );
  }

  Future<void> cancelWorkout({required String sessionId}) async {
    final id = _requireUserId('cancel a workout');
    await _apiService.cancelWorkoutSession(
      userId: id,
      sessionId: sessionId,
    );
  }

  String _requireUserId(String action) {
    final id = userId;
    if (id == null) {
      throw ApiException('Sign in again before you $action.');
    }
    return id;
  }

  void _notifyListeners() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
