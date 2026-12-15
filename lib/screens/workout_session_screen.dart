import 'dart:async';

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../models/workout_routine.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../view_models/workout_view_model.dart';

class WorkoutSessionScreen extends StatefulWidget {
  const WorkoutSessionScreen({
    required this.routine,
    required this.sessionId,
    required this.viewModel,
    super.key,
  });

  final WorkoutRoutine routine;
  final String sessionId;
  final WorkoutViewModel viewModel;

  @override
  State<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends State<WorkoutSessionScreen> {
  late final DateTime _startedAt;
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  bool _isFinishing = false;
  bool _isCancelling = false;
  bool _isShowingCancelConfirmation = false;
  final Set<String> _completedSets = {};
  late final List<List<TextEditingController>> _kgControllers;
  late final List<List<TextEditingController>> _repControllers;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    _kgControllers = widget.routine.exercises
        .map(
          (exercise) => exercise.sets
              .map(
                (set) => TextEditingController(
                  text: set.kg == null ? '' : _formatWeight(set.kg!),
                ),
              )
              .toList(),
        )
        .toList();
    _repControllers = widget.routine.exercises
        .map(
          (exercise) => exercise.sets
              .map(
                (set) =>
                    TextEditingController(text: set.reps?.toString() ?? ''),
              )
              .toList(),
        )
        .toList();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed = DateTime.now().difference(_startedAt));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final controllers in [..._kgControllers, ..._repControllers]) {
      for (final controller in controllers) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isFinishing && !_isCancelling) {
          unawaited(_cancelWorkout());
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: Colors.white,
          title: Text(widget.routine.name),
          actions: [
            IconButton(
              tooltip: 'Cancel workout',
              onPressed: _isFinishing || _isCancelling
                  ? null
                  : _cancelWorkout,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Text(
                    '$minutes:$seconds',
                    style: GoogleFonts.lato(
                      color: Colors.white,
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Workout in progress',
                    style: GoogleFonts.lato(color: AppColors.secondaryText),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                itemCount: widget.routine.exercises.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final exercise = widget.routine.exercises[index];
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: AppColors.outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.name,
                          style: GoogleFonts.lato(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (exercise.sets.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'No sets recorded',
                              style: GoogleFonts.lato(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          )
                        else ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 14, bottom: 4),
                            child: Row(
                              children: [
                                const SizedBox(width: 46),
                                Expanded(child: _columnLabel('KG')),
                                const SizedBox(width: 8),
                                Expanded(child: _columnLabel('REPS')),
                                const SizedBox(width: 44),
                              ],
                            ),
                          ),
                          ...exercise.sets.asMap().entries.map((entry) {
                            final setIndex = entry.key;
                            final key = '$index-$setIndex';
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 38,
                                    height: 42,
                                    child: Center(
                                      child: Text(
                                        '${setIndex + 1}',
                                        style: GoogleFonts.lato(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: _setField(
                                      key: 'session-set-$key-kg',
                                      controller:
                                          _kgControllers[index][setIndex],
                                      hint: 'kg',
                                      decimal: true,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _setField(
                                      key: 'session-set-$key-reps',
                                      controller:
                                          _repControllers[index][setIndex],
                                      hint: 'reps',
                                    ),
                                  ),
                                  SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Center(
                                      child: Semantics(
                                        button: true,
                                        checked: _completedSets.contains(key),
                                        label:
                                            'Mark set ${setIndex + 1} completed',
                                        child: InkWell(
                                          key: ValueKey('session-set-$key'),
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                          onTap: () {
                                            setState(() {
                                              if (_completedSets.contains(
                                                key,
                                              )) {
                                                _completedSets.remove(key);
                                              } else {
                                                _completedSets.add(key);
                                              }
                                            });
                                          },
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 160,
                                            ),
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color:
                                                  _completedSets.contains(key)
                                                  ? AppColors.accent
                                                  : AppColors.background,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color:
                                                    _completedSets.contains(key)
                                                    ? AppColors.accent
                                                    : AppColors.outline,
                                                width: 2,
                                              ),
                                              boxShadow:
                                                  _completedSets.contains(key)
                                                  ? [
                                                      BoxShadow(
                                                        color: AppColors.accent
                                                            .withValues(
                                                              alpha: 0.3,
                                                            ),
                                                        blurRadius: 8,
                                                        spreadRadius: 1,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                            child: _completedSets.contains(key)
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    size: 23,
                                                    color: Colors.white,
                                                  )
                                                : const SizedBox.shrink(),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _isFinishing || _isCancelling
                            ? null
                            : _finishWorkout,
                        icon: _isFinishing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(
                          _isFinishing ? 'Saving workout…' : 'Finish workout',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _isFinishing || _isCancelling
                          ? null
                          : _cancelWorkout,
                      icon: _isCancelling
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.close_rounded, size: 18),
                      label: Text(
                        _isCancelling
                            ? 'Cancelling workout…'
                            : 'Cancel workout',
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _cancelWorkout() async {
    if (_isFinishing || _isCancelling || _isShowingCancelConfirmation) return;
    _isShowingCancelConfirmation = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel workout?'),
        content: const Text('Your progress in this workout will be discarded.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep working out'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Discard workout',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    _isShowingCancelConfirmation = false;
    if (discard != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      await widget.viewModel.cancelWorkout(sessionId: widget.sessionId);
      if (mounted) Navigator.of(context).pop(false);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not cancel workout: ${error.message}')),
      );
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  Future<void> _finishWorkout() async {
    final completedExercises = _completedExerciseData();
    if (completedExercises == null) return;
    setState(() => _isFinishing = true);
    try {
      await widget.viewModel.finishWorkout(
        sessionId: widget.sessionId,
        completedExercises: completedExercises,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save workout: ${error.message}')),
      );
    } finally {
      if (mounted) setState(() => _isFinishing = false);
    }
  }

  List<Map<String, Object?>>? _completedExerciseData() {
    final completed = <Map<String, Object?>>[];
    for (
      var exerciseIndex = 0;
      exerciseIndex < widget.routine.exercises.length;
      exerciseIndex++
    ) {
      final exercise = widget.routine.exercises[exerciseIndex];
      final sets = <Map<String, Object?>>[];
      for (var setIndex = 0; setIndex < exercise.sets.length; setIndex++) {
        if (!_completedSets.contains('$exerciseIndex-$setIndex')) continue;
        final kgText = _kgControllers[exerciseIndex][setIndex].text.trim();
        final repsText = _repControllers[exerciseIndex][setIndex].text.trim();
        final kg = kgText.isEmpty ? null : double.tryParse(kgText);
        final reps = repsText.isEmpty ? null : int.tryParse(repsText);
        if ((kgText.isNotEmpty && (kg == null || !kg.isFinite || kg < 0)) ||
            (repsText.isNotEmpty && (reps == null || reps < 1))) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Enter valid non-negative kg and positive reps.'),
            ),
          );
          return null;
        }
        sets.add({'set_number': setIndex + 1, 'kg': kg, 'reps': reps});
      }
      if (sets.isEmpty) continue;
      completed.add({
        'workout_id': exercise.workoutId,
        'user_workout_id': exercise.userWorkoutId,
        'name': exercise.name,
        'muscle_group': exercise.muscleGroup,
        'sets': sets,
      });
    }
    return completed;
  }

  Widget _columnLabel(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: GoogleFonts.lato(
      color: AppColors.secondaryText,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    ),
  );

  Widget _setField({
    required String key,
    required TextEditingController controller,
    required String hint,
    bool decimal = false,
  }) {
    return SizedBox(
      height: 42,
      child: TextField(
        key: ValueKey(key),
        controller: controller,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        style: GoogleFonts.lato(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: AppColors.inactiveText),
          filled: true,
          fillColor: AppColors.background,
          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AppColors.outline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AppColors.accent),
          ),
        ),
      ),
    );
  }

  String _formatWeight(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}
