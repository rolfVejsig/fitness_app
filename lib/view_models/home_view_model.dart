import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_navigation_destination.dart';
import '../services/api_service.dart';
import '../services/step_counter_service.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required this.username,
    required this.userId,
    required ApiService apiService,
    this.enableStepTracking = true,
  }) : _apiService = apiService;

  final String username;
  final String? userId;
  final ApiService _apiService;
  final bool enableStepTracking;

  AppNavigationDestination _selectedDestination = AppNavigationDestination.home;
  ApiWorkoutStats? _workoutStats;
  List<ApiRoutineProgression> _routineProgressions = [];
  String? _selectedRoutineProgressionId;
  String? _selectedExerciseProgressionId;
  StepCounterService? _stepCounterService;
  StreamSubscription<int>? _stepsSubscription;
  StreamSubscription<String>? _stepErrorsSubscription;
  int? _weeklyWorkoutGoal;
  int? _dailyStepGoal;
  int? _steps;
  Map<String, int> _weeklyStepCounts = {};
  bool _loadingProgression = false;
  bool _loadingWeeklySteps = false;
  String? _statsError;
  String? _progressionError;
  String? _stepError;
  String? _weeklyStepsError;
  String? _goalStorageError;
  bool _initialized = false;
  bool _disposed = false;

  AppNavigationDestination get selectedDestination => _selectedDestination;
  ApiWorkoutStats? get workoutStats => _workoutStats;
  List<ApiRoutineProgression> get routineProgressions =>
      List.unmodifiable(_routineProgressions);
  String? get selectedRoutineProgressionId =>
      _selectedRoutineProgressionId;
  String? get selectedExerciseProgressionId =>
      _selectedExerciseProgressionId;
  int? get weeklyWorkoutGoal => _weeklyWorkoutGoal;
  int? get dailyStepGoal => _dailyStepGoal;
  int? get steps => _steps;
  bool get loadingProgression => _loadingProgression;
  bool get loadingWeeklySteps => _loadingWeeklySteps;
  String? get statsError => _statsError;
  String? get progressionError => _progressionError;
  String? get stepError => _stepError;
  String? get weeklyStepsError => _weeklyStepsError;
  String? get goalStorageError => _goalStorageError;

  void initialize() {
    if (_initialized || userId == null) return;
    _initialized = true;
    _loadingProgression = true;
    _loadingWeeklySteps = true;
    unawaited(_loadGoals());
    unawaited(_loadWorkoutStats());
    unawaited(_loadExerciseProgression());
    unawaited(_loadDailySteps());
    unawaited(_loadWeeklySteps());
    if (enableStepTracking) _startStepTracking();
  }

  void selectDestination(AppNavigationDestination destination) {
    if (_selectedDestination == destination) return;
    _selectedDestination = destination;
    _notifyListeners();
  }

  Future<void> saveGoal(int goal, {required bool isSteps}) async {
    final id = userId;
    if (id == null) {
      throw const ApiException('Sign in again before saving a goal.');
    }
    try {
      final goals = await _apiService.saveUserGoals(
        userId: id,
        weeklyWorkoutGoal: isSteps ? null : goal,
        dailyStepGoal: isSteps ? goal : null,
      );
      if (_disposed) return;
      _weeklyWorkoutGoal = goals.weeklyWorkoutGoal;
      _dailyStepGoal = goals.dailyStepGoal;
      _goalStorageError = null;
      _notifyListeners();
    } on ApiException catch (error) {
      if (!_disposed) {
        _goalStorageError = error.message;
        _notifyListeners();
      }
      rethrow;
    }
  }

  Future<void> refreshWorkoutDashboard() async {
    await Future.wait([_loadWorkoutStats(), _loadExerciseProgression()]);
  }

  Future<void> reloadExerciseProgression() => _loadExerciseProgression();

  void selectRoutineProgression(String? routineId) {
    if (routineId == _selectedRoutineProgressionId) return;
    _selectedRoutineProgressionId = routineId;
    final routine = _routineForId(routineId);
    _selectedExerciseProgressionId = routine == null || routine.exercises.isEmpty
        ? null
        : routine.exercises.first.id;
    _notifyListeners();
  }

  void selectExerciseProgression(String? exerciseId) {
    if (exerciseId == _selectedExerciseProgressionId) return;
    _selectedExerciseProgressionId = exerciseId;
    _notifyListeners();
  }

  List<int> stepsForCurrentWeek() {
    final now = DateTime.now();
    final todayKey = _dateKey(now);
    final startOfWeek = _startOfWeek(now);
    return List.generate(7, (index) {
      final date = startOfWeek.add(Duration(days: index));
      final dateKey = _dateKey(date);
      if (dateKey == todayKey && _steps != null) return _steps!;
      return _weeklyStepCounts[dateKey] ?? 0;
    });
  }

  Future<void> stopBackgroundTracking() async {
    await _stepCounterService?.stopBackgroundTracking();
  }

  Future<void> _loadWorkoutStats() async {
    final id = userId;
    if (id == null) return;
    try {
      final stats = await _apiService.getWorkoutStats(userId: id);
      if (_disposed) return;
      _workoutStats = stats;
      _statsError = null;
      _notifyListeners();
    } on ApiException catch (error) {
      if (_disposed) return;
      _statsError = error.message;
      _notifyListeners();
    }
  }

  Future<void> _loadGoals() async {
    final id = userId;
    if (id == null) return;
    try {
      final goals = await _apiService.getUserGoals(userId: id);
      if (_disposed) return;
      _weeklyWorkoutGoal = goals.weeklyWorkoutGoal;
      _dailyStepGoal = goals.dailyStepGoal;
      _goalStorageError = null;
      _notifyListeners();
    } on ApiException catch (error) {
      if (_disposed) return;
      _goalStorageError = error.message;
      _notifyListeners();
    }
  }

  Future<void> _loadExerciseProgression() async {
    final id = userId;
    if (id == null) return;
    try {
      final progressions = await _apiService.getExerciseProgression(
        userId: id,
      );
      if (_disposed) return;
      _routineProgressions = progressions;
      final selectedRoutine = _routineForId(_selectedRoutineProgressionId);
      final routine =
          selectedRoutine ??
          (progressions.isEmpty ? null : progressions.first);
      _selectedRoutineProgressionId = routine?.id;
      final selectedExerciseIsValid =
          routine?.exercises.any(
            (exercise) => exercise.id == _selectedExerciseProgressionId,
          ) ??
          false;
      _selectedExerciseProgressionId = selectedExerciseIsValid
          ? _selectedExerciseProgressionId
          : (routine == null || routine.exercises.isEmpty
                ? null
                : routine.exercises.first.id);
      _progressionError = null;
      _loadingProgression = false;
      _notifyListeners();
    } on ApiException catch (error) {
      if (_disposed) return;
      _progressionError = error.message;
      _loadingProgression = false;
      _notifyListeners();
    }
  }

  Future<void> _loadDailySteps() async {
    final id = userId;
    if (id == null) return;
    try {
      final steps = await _apiService.getDailySteps(
        userId: id,
        date: _dateKey(DateTime.now()),
      );
      if (_disposed) return;
      if (_steps == null) _steps = steps;
      _stepError = null;
      _notifyListeners();
    } on ApiException catch (error) {
      if (_disposed || _steps != null) return;
      _stepError = error.message;
      _notifyListeners();
    }
  }

  Future<void> _loadWeeklySteps() async {
    final id = userId;
    if (id == null) return;
    final dates = List.generate(
      7,
      (index) => _startOfWeek(DateTime.now()).add(Duration(days: index)),
    );
    try {
      final steps = await Future.wait(
        dates.map(
          (date) => _apiService.getDailySteps(
            userId: id,
            date: _dateKey(date),
          ),
        ),
      );
      if (_disposed) return;
      _weeklyStepCounts = Map.fromIterables(dates.map(_dateKey), steps);
      _loadingWeeklySteps = false;
      _weeklyStepsError = null;
      _notifyListeners();
    } on ApiException catch (error) {
      if (_disposed) return;
      _loadingWeeklySteps = false;
      _weeklyStepsError = error.message;
      _notifyListeners();
    }
  }

  void _startStepTracking() {
    final id = userId;
    if (id == null) return;
    _stepCounterService = StepCounterService(
      userId: id,
      apiService: _apiService,
    );
    _stepsSubscription = _stepCounterService!.steps.listen((steps) {
      if (_disposed) return;
      _steps = steps;
      _stepError = null;
      _notifyListeners();
    });
    _stepErrorsSubscription = _stepCounterService!.errors.listen((error) {
      if (_disposed) return;
      _stepError = error;
      _notifyListeners();
    });
    unawaited(_stepCounterService!.start());
  }

  ApiRoutineProgression? _routineForId(String? id) {
    for (final routine in _routineProgressions) {
      if (routine.id == id) return routine;
    }
    return null;
  }

  DateTime _startOfWeek(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void _notifyListeners() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_stepsSubscription?.cancel());
    unawaited(_stepErrorsSubscription?.cancel());
    final stepCounterService = _stepCounterService;
    if (stepCounterService != null) unawaited(stepCounterService.dispose());
    super.dispose();
  }
}
