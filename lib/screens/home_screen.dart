import 'dart:async';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_navigation_destination.dart';
import '../services/api_service.dart';
import '../services/step_counter_service.dart';
import '../theme/app_colors.dart';
import '../view_models/home_view_model.dart';
import '../widgets/fitness_bottom_navigation_bar.dart';
import '../widgets/weekly_steps_activity_card.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'workout_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.username,
    this.userId,
    this.enableStepTracking = true,
    this.workoutApiService,
    super.key,
  });

  final String username;
  final String? userId;
  final bool enableStepTracking;
  final ApiService? workoutApiService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeViewModel _viewModel;
  late final ApiService _apiService;
  late final bool _ownsApiService;
  StepCounterService? _stepCounterService;
  StreamSubscription<int>? _stepsSubscription;
  StreamSubscription<String>? _stepErrorsSubscription;
  ApiWorkoutStats? _workoutStats;
  List<ApiRoutineProgression> _routineProgressions = [];
  String? _selectedRoutineProgressionId;
  String? _selectedExerciseProgressionId;
  _ProgressionPeriod _selectedProgressionPeriod = _ProgressionPeriod.allTime;
  bool _showRepsChart = false;
  bool _loadingProgression = false;
  int? _weeklyWorkoutGoal;
  int? _dailyStepGoal;
  int? _steps;
  Map<String, int> _weeklyStepCounts = {};
  bool _loadingWeeklySteps = false;
  String? _statsError;
  String? _progressionError;
  String? _stepError;
  String? _weeklyStepsError;
  String? _goalStorageError;

  @override
  void initState() {
    super.initState();
    _viewModel = HomeViewModel(username: widget.username);
    _apiService = widget.workoutApiService ?? ApiService();
    _ownsApiService = widget.workoutApiService == null;
    if (widget.userId != null) {
      _loadingProgression = true;
      _loadingWeeklySteps = true;
      unawaited(_loadGoals());
      unawaited(_loadWorkoutStats());
      unawaited(_loadExerciseProgression());
      unawaited(_loadDailySteps());
      unawaited(_loadWeeklySteps());
      if (widget.enableStepTracking) {
        _stepCounterService = StepCounterService(
          userId: widget.userId!,
          apiService: _apiService,
        );
        _stepsSubscription = _stepCounterService!.steps.listen((steps) {
          if (mounted) {
            setState(() {
              _steps = steps;
              _stepError = null;
            });
          }
        });
        _stepErrorsSubscription = _stepCounterService!.errors.listen((error) {
          if (mounted) setState(() => _stepError = error);
        });
        unawaited(_stepCounterService!.start());
      }
    }
  }

  Future<void> _loadWorkoutStats() async {
    try {
      final stats = await _apiService.getWorkoutStats(userId: widget.userId!);
      if (mounted) {
        setState(() {
          _workoutStats = stats;
          _statsError = null;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _statsError = error.message);
    }
  }

  Future<void> _loadGoals() async {
    try {
      final goals = await _apiService.getUserGoals(userId: widget.userId!);
      if (!mounted) return;
      setState(() {
        _weeklyWorkoutGoal = goals.weeklyWorkoutGoal;
        _dailyStepGoal = goals.dailyStepGoal;
        _goalStorageError = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _goalStorageError = error.message);
    }
  }

  Future<void> _editWeeklyWorkoutGoal() async {
    final goal = await _askForGoal(
      title: 'Weekly workout goal',
      description: 'How many workouts would you like to complete each week?',
      fieldLabel: 'Workouts per week',
      current: _weeklyWorkoutGoal,
      maximum: 21,
    );
    if (goal != null) await _saveGoal(goal, isSteps: false);
  }

  Future<void> _editDailyStepGoal() async {
    final goal = await _askForGoal(
      title: 'Daily step goal',
      description: 'How many steps would you like to walk each day?',
      fieldLabel: 'Steps per day',
      current: _dailyStepGoal,
      maximum: 100000,
    );
    if (goal != null) await _saveGoal(goal, isSteps: true);
  }

  Future<int?> _askForGoal({
    required String title,
    required String description,
    required String fieldLabel,
    required int? current,
    required int maximum,
  }) {
    return showDialog<int>(
      context: context,
      builder: (_) => _GoalDialog(
        title: title,
        description: description,
        fieldLabel: fieldLabel,
        current: current,
        maximum: maximum,
      ),
    );
  }

  Future<void> _saveGoal(int goal, {required bool isSteps}) async {
    try {
      final goals = await _apiService.saveUserGoals(
        userId: widget.userId!,
        weeklyWorkoutGoal: isSteps ? null : goal,
        dailyStepGoal: isSteps ? goal : null,
      );
      if (!mounted) return;
      setState(() {
        _weeklyWorkoutGoal = goals.weeklyWorkoutGoal;
        _dailyStepGoal = goals.dailyStepGoal;
        _goalStorageError = null;
      });
    } on ApiException catch (error) {
      _showGoalStorageError(error.message);
    }
  }

  void _showGoalStorageError(String message) {
    if (!mounted) return;
    setState(() => _goalStorageError = message);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadExerciseProgression() async {
    try {
      final progressions = await _apiService.getExerciseProgression(
        userId: widget.userId!,
      );
      if (!mounted) return;
      final selectedRoutine = progressions
          .where((item) => item.id == _selectedRoutineProgressionId)
          .firstOrNull;
      final routineId = selectedRoutine?.id ?? progressions.firstOrNull?.id;
      final nextRoutine = progressions
          .where((item) => item.id == routineId)
          .firstOrNull;
      final exerciseId =
          nextRoutine?.exercises.any(
                (item) => item.id == _selectedExerciseProgressionId,
              ) ==
              true
          ? _selectedExerciseProgressionId
          : nextRoutine?.exercises.firstOrNull?.id;
      setState(() {
        _routineProgressions = progressions;
        _selectedRoutineProgressionId = routineId;
        _selectedExerciseProgressionId = exerciseId;
        _progressionError = null;
        _loadingProgression = false;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _progressionError = error.message;
          _loadingProgression = false;
        });
      }
    }
  }

  Future<void> _refreshWorkoutDashboard() async {
    await Future.wait([_loadWorkoutStats(), _loadExerciseProgression()]);
  }

  Future<void> _loadDailySteps() async {
    try {
      final now = DateTime.now();
      final date =
          '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final steps = await _apiService.getDailySteps(
        userId: widget.userId!,
        date: date,
      );
      if (mounted && _steps == null) setState(() => _steps = steps);
    } on ApiException catch (error) {
      if (mounted && _steps == null) setState(() => _stepError = error.message);
    }
  }

  Future<void> _loadWeeklySteps() async {
    final today = DateTime.now();
    final startOfWeek = _startOfWeek(today);
    final dates = List.generate(
      7,
      (index) => startOfWeek.add(Duration(days: index)),
    );
    try {
      final steps = await Future.wait(
        dates.map(
          (date) => _apiService.getDailySteps(
            userId: widget.userId!,
            date: _dateKey(date),
          ),
        ),
      );
      if (!mounted) return;
      setState(() {
        _weeklyStepCounts = Map.fromIterables(dates.map(_dateKey), steps);
        _loadingWeeklySteps = false;
        _weeklyStepsError = null;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _loadingWeeklySteps = false;
          _weeklyStepsError = error.message;
        });
      }
    }
  }

  List<int> _stepsForCurrentWeek() {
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

  DateTime _startOfWeek(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _viewModel,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: IndexedStack(
              index: switch (_viewModel.selectedDestination) {
                AppNavigationDestination.home => 0,
                AppNavigationDestination.workouts => 1,
                AppNavigationDestination.profile => 2,
              },
              children: [
                _buildDashboard(context),
                WorkoutScreen(
                  username: _viewModel.username,
                  userId: widget.userId,
                  apiService: _apiService,
                  onSessionFinished: _refreshWorkoutDashboard,
                ),
                ProfileScreen(
                  username: _viewModel.username,
                  workouts: _workoutStats?.workouts ?? 0,
                  minutes: _workoutStats?.minutes ?? 0,
                  onLogOut: _logOut,
                ),
              ],
            ),
          ),
          bottomNavigationBar: FitnessBottomNavigationBar(
            selectedDestination: _viewModel.selectedDestination,
            onDestinationSelected: _viewModel.selectDestination,
          ),
        );
      },
    );
  }

  Widget _buildDashboard(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context),
          const SizedBox(height: 24),
          WeeklyStepsActivityCard(
            todaySteps: _steps,
            weekSteps: _stepsForCurrentWeek(),
            todayIndex: DateTime.now().weekday - DateTime.monday,
            goal: _dailyStepGoal,
            isLoading: _loadingWeeklySteps,
            error: _weeklyStepsError ?? _stepError,
            onSetGoal: _editDailyStepGoal,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildGoalCard(
                  title: 'Workouts',
                  icon: Icons.fitness_center_rounded,
                  current: _workoutStats?.workoutsThisWeek,
                  goal: _weeklyWorkoutGoal,
                  period: 'this week',
                  unavailableMessage: _statsError,
                  onTap: _editWeeklyWorkoutGoal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildGoalCard(
                  title: 'Steps',
                  icon: Icons.directions_walk_rounded,
                  current: _steps,
                  goal: _dailyStepGoal,
                  period: 'today',
                  unavailableMessage: _stepError,
                  onTap: _editDailyStepGoal,
                ),
              ),
            ],
          ),
          if (_goalStorageError != null) ...[
            const SizedBox(height: 8),
            Text(
              _goalStorageError!,
              style: GoogleFonts.lato(color: Colors.redAccent, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          _buildProgressionCard(),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _viewModel.username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your fitness dashboard',
                style: GoogleFonts.lato(
                  color: AppColors.secondaryText,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.outline),
          ),
          child: IconButton(
            tooltip: 'Log out',
            onPressed: _logOut,
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildGoalCard({
    required String title,
    required IconData icon,
    required int? current,
    required int? goal,
    required String period,
    required String? unavailableMessage,
    required VoidCallback onTap,
  }) {
    final progress = current == null || goal == null
        ? 0.0
        : (current / goal).clamp(0.0, 1.0).toDouble();
    final detail = current == null
        ? unavailableMessage ?? 'Loading progress…'
        : goal == null
        ? 'Tap to set a goal'
        : period;
    final status = goal == null
        ? 'Set goal'
        : current == null
        ? 'Progress unavailable'
        : current >= goal
        ? 'Goal achieved'
        : '${goal - current} to go';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: ValueKey('${title.toLowerCase()}-goal-card'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 154,
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, color: AppColors.secondaryText, size: 18),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.lato(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.edit_rounded,
                    color: AppColors.secondaryText,
                    size: 15,
                  ),
                ],
              ),
              const Spacer(),
              Text(
                '${current ?? '—'} / ${goal ?? '—'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.lato(
                  color: AppColors.secondaryText,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              Semantics(
                label:
                    '$title progress ${current ?? 0} of ${goal ?? 'no goal'} $period',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    key: ValueKey('${title.toLowerCase()}-goal-progress'),
                    value: progress,
                    minHeight: 7,
                    backgroundColor: AppColors.background,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF47D7FF)),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.lato(
                  color: goal != null && current != null && current >= goal
                      ? const Color(0xFF47D7FF)
                      : AppColors.secondaryText,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressionCard() {
    final selectedRoutine = _routineProgressions
        .where((item) => item.id == _selectedRoutineProgressionId)
        .firstOrNull;
    final selectedExercise = selectedRoutine?.exercises
        .where((item) => item.id == _selectedExerciseProgressionId)
        .firstOrNull;
    final visiblePoints = selectedExercise == null
        ? const <ApiProgressionPoint>[]
        : _pointsForPeriod(selectedExercise);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up_rounded, color: AppColors.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Progression',
                  style: GoogleFonts.lato(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_progressionError != null)
                IconButton(
                  tooltip: 'Retry progression',
                  onPressed: _loadExerciseProgression,
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                ),
            ],
          ),
          if (_loadingProgression)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_progressionError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Could not load progression: $_progressionError',
                style: GoogleFonts.lato(color: AppColors.secondaryText),
              ),
            )
          else if (selectedRoutine == null || selectedExercise == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Finish a workout with completed sets to see your kg and rep progression.',
                style: GoogleFonts.lato(color: AppColors.secondaryText),
              ),
            )
          else ...[
            _progressionSelectorLabel('Period'),
            DropdownButton<_ProgressionPeriod>(
              key: const ValueKey('progression-period-selector'),
              value: _selectedProgressionPeriod,
              isExpanded: true,
              dropdownColor: AppColors.surface,
              style: GoogleFonts.lato(color: Colors.white, fontSize: 15),
              underline: const Divider(color: AppColors.outline, height: 1),
              items: _ProgressionPeriod.values
                  .map(
                    (period) => DropdownMenuItem(
                      value: period,
                      child: Text(period.label),
                    ),
                  )
                  .toList(),
              onChanged: (period) {
                if (period != null) {
                  setState(() => _selectedProgressionPeriod = period);
                }
              },
            ),
            _progressionSelectorLabel('Routine'),
            DropdownButton<String>(
              key: const ValueKey('progression-routine-selector'),
              value: selectedRoutine.id,
              isExpanded: true,
              dropdownColor: AppColors.surface,
              style: GoogleFonts.lato(color: Colors.white, fontSize: 15),
              underline: const Divider(color: AppColors.outline, height: 1),
              items: _routineProgressions
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (id) {
                if (id == null) return;
                final routine = _routineProgressions.firstWhere(
                  (item) => item.id == id,
                );
                setState(() {
                  _selectedRoutineProgressionId = id;
                  _selectedExerciseProgressionId =
                      routine.exercises.firstOrNull?.id;
                });
              },
            ),
            const SizedBox(height: 8),
            _progressionSelectorLabel('Exercise'),
            DropdownButton<String>(
              key: const ValueKey('progression-exercise-selector'),
              value: selectedExercise.id,
              isExpanded: true,
              dropdownColor: AppColors.surface,
              style: GoogleFonts.lato(color: Colors.white, fontSize: 15),
              underline: const Divider(color: AppColors.outline, height: 1),
              items: selectedRoutine.exercises
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (id) {
                if (id != null) {
                  setState(() => _selectedExerciseProgressionId = id);
                }
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _progressionMetric(
                    label: 'Progression kg',
                    value: _formatChange(
                      _changeFor(visiblePoints, weight: true),
                      ' kg',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _progressionMetric(
                    label: 'Progression reps',
                    value: _formatChange(
                      _changeFor(visiblePoints, weight: false),
                      ' reps',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Best set per workout',
                  style: GoogleFonts.lato(color: AppColors.secondaryText),
                ),
                const Spacer(),
                _chartMetricButton('KG', false),
                const SizedBox(width: 6),
                _chartMetricButton('REPS', true),
              ],
            ),
            if (visiblePoints.length < 2)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: Text(
                  visiblePoints.isEmpty ? 'No completed sets in this period.' : 'Complete this routine again in this period to see a trend.',
                  style: GoogleFonts.lato(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
              )
            else
              const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.outline),
              ),
              child: SizedBox(
                height: 168,
                child: CustomPaint(
                  painter: _ProgressionChartPainter(
                    values: visiblePoints
                        .map(
                          (point) => _showRepsChart
                              ? point.reps?.toDouble()
                              : point.weightKg,
                        )
                        .whereType<double>()
                        .toList(),
                    isReps: _showRepsChart,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            if (visiblePoints.isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _dateLabel(visiblePoints.first.completedAt),
                  _dateLabel(visiblePoints.last.completedAt),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _progressionMetric({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.lato(
              color: AppColors.secondaryText,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: GoogleFonts.lato(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressionSelectorLabel(String label) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      label,
      style: GoogleFonts.lato(
        color: AppColors.secondaryText,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _chartMetricButton(String label, bool reps) {
    final selected = _showRepsChart == reps;
    return TextButton(
      onPressed: () => setState(() => _showRepsChart = reps),
      style: TextButton.styleFrom(
        foregroundColor: selected ? Colors.white : AppColors.secondaryText,
        backgroundColor: selected
            ? AppColors.surfaceAccent
            : Colors.transparent,
        minimumSize: const Size(54, 30),
        padding: const EdgeInsets.symmetric(horizontal: 9),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11)),
    );
  }

  List<ApiProgressionPoint> _pointsForPeriod(
    ApiExerciseProgression progression,
  ) {
    final duration = _selectedProgressionPeriod.duration;
    if (duration == null) return progression.points;
    final cutoff = DateTime.now().subtract(duration);
    return progression.points
        .where((point) => !point.completedAt.isBefore(cutoff))
        .toList();
  }

  double? _changeFor(List<ApiProgressionPoint> points, {required bool weight}) {
    final values = points
        .map((point) => weight ? point.weightKg : point.reps?.toDouble())
        .whereType<double>()
        .toList();
    if (values.length < 2) return null;
    return values.last - values.first;
  }

  String _formatChange(double? change, String unit) {
    if (change == null) return '—';
    final number = change.toStringAsFixed(unit == ' kg' ? 1 : 0);
    final trimmed = unit == ' kg' && number.endsWith('.0')
        ? number.substring(0, number.length - 2)
        : number;
    return '${change > 0 ? '+' : ''}$trimmed$unit';
  }

  Widget _dateLabel(DateTime date) {
    final local = date.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return Text(
      '${local.day}/${local.month} · $hour:$minute',
      style: GoogleFonts.lato(color: AppColors.secondaryText, fontSize: 11),
    );
  }

  Future<void> _logOut() async {
    await _stepCounterService?.stopBackgroundTracking();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  void dispose() {
    unawaited(_stepsSubscription?.cancel());
    unawaited(_stepErrorsSubscription?.cancel());
    final stepCounterService = _stepCounterService;
    if (stepCounterService != null) unawaited(stepCounterService.dispose());
    if (_ownsApiService) _apiService.dispose();
    _viewModel.dispose();
    super.dispose();
  }
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({
    required this.title,
    required this.description,
    required this.fieldLabel,
    required this.current,
    required this.maximum,
  });

  final String title;
  final String description;
  final String fieldLabel;
  final int? current;
  final int maximum;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.current?.toString() ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      scrollable: true,
      title: Text(widget.title, style: const TextStyle(color: Colors.white)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.description,
            style: const TextStyle(color: AppColors.secondaryText),
          ),
          const SizedBox(height: 14),
          TextField(
            key: ValueKey('${widget.fieldLabel}-goal-input'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: widget.maximum.toString().length,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: widget.fieldLabel,
              counterText: '',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final value = int.tryParse(_controller.text.trim());
            if (value == null || value < 1 || value > widget.maximum) {
              setState(
                () => _error = 'Enter a number from 1 to ${widget.maximum}.',
              );
              return;
            }
            Navigator.of(context).pop(value);
          },
          child: const Text('Save goal'),
        ),
      ],
    );
  }
}

enum _ProgressionPeriod {
  day('1 day', Duration(days: 1)),
  week('1 week', Duration(days: 7)),
  month('1 month', Duration(days: 30)),
  allTime('All time', null);

  const _ProgressionPeriod(this.label, this.duration);

  final String label;
  final Duration? duration;
}

class _ProgressionChartPainter extends CustomPainter {
  const _ProgressionChartPainter({required this.values, required this.isReps});

  final List<double> values;
  final bool isReps;

  @override
  void paint(Canvas canvas, Size size) {
    const horizontalInset = 48.0;
    const verticalInset = 18.0;
    final chartRect = Rect.fromLTRB(
      horizontalInset,
      verticalInset,
      size.width - 14,
      size.height - 22,
    );
    final guidePaint = Paint()
      ..color = const Color(0xFF31587E)
      ..strokeWidth = 1;
    for (var index = 0; index < 4; index++) {
      final y = chartRect.top + chartRect.height * index / 3;
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        guidePaint,
      );
    }
    if (values.isEmpty) return;

    var minValue = values.reduce((a, b) => a < b ? a : b);
    var maxValue = values.reduce((a, b) => a > b ? a : b);
    final padding = (maxValue - minValue) * 0.15;
    final minimumPadding = isReps ? 1.0 : 0.5;
    minValue =
        (minValue - (padding < minimumPadding ? minimumPadding : padding))
            .clamp(0, double.infinity);
    maxValue += padding < minimumPadding ? minimumPadding : padding;
    final range = maxValue - minValue;

    for (var index = 0; index < 4; index++) {
      final value = maxValue - range * index / 3;
      _drawLabel(
        canvas,
        _formatValue(value),
        Offset(4, chartRect.top + chartRect.height * index / 3 - 7),
        color: AppColors.secondaryText,
        fontSize: 10,
      );
    }

    final points = values.asMap().entries.map((entry) {
      final x = values.length == 1
          ? chartRect.center.dx
          : chartRect.left +
                10 +
                (chartRect.width - 20) * entry.key / (values.length - 1);
      final y =
          chartRect.bottom -
          (entry.value - minValue) / range * chartRect.height;
      return Offset(x, y);
    }).toList();

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    final areaPath = Path.from(path)
      ..lineTo(points.last.dx, chartRect.bottom)
      ..lineTo(points.first.dx, chartRect.bottom)
      ..close();
    final areaPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x5547D7FF), Color(0x0547D7FF)],
      ).createShader(chartRect);
    canvas.drawPath(areaPath, areaPaint);

    final glowPaint = Paint()
      ..color = const Color(0x6647D7FF)
      ..strokeWidth = 9
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(path, glowPaint);
    final linePaint = Paint()
      ..color = const Color(0xFF47D7FF)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    for (var index = 0; index < points.length; index++) {
      final point = points[index];
      canvas.drawCircle(
        point,
        7,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        point,
        4.5,
        Paint()
          ..color = const Color(0xFF47D7FF)
          ..style = PaintingStyle.fill,
      );
      if (values.length <= 8 || index == 0 || index == points.length - 1) {
        _drawValuePill(canvas, _formatValue(values[index]), point, size);
      }
    }
  }

  void _drawValuePill(Canvas canvas, String text, Offset point, Size size) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final left = (point.dx - textPainter.width / 2)
        .clamp(2, size.width - textPainter.width - 2)
        .toDouble();
    var top = point.dy - textPainter.height - 12;
    if (top < 2) top = point.dy + 10;
    final rect = Rect.fromLTWH(
      left - 5,
      top - 2,
      textPainter.width + 10,
      textPainter.height + 4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(7)),
      Paint()..color = const Color(0xFF0B3158),
    );
    textPainter.paint(canvas, Offset(left, top));
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset offset, {
    required Color color,
    required double fontSize,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  String _formatValue(double value) {
    if (!isReps && value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(isReps ? 0 : 1);
  }

  @override
  bool shouldRepaint(covariant _ProgressionChartPainter oldDelegate) {
    if (isReps != oldDelegate.isReps ||
        values.length != oldDelegate.values.length) {
      return true;
    }
    for (var index = 0; index < values.length; index++) {
      if (values[index] != oldDelegate.values[index]) return true;
    }
    return false;
  }
}
