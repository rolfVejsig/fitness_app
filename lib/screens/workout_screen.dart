import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../models/workout_routine.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'new_routine_screen.dart';
import 'workout_session_screen.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({
    required this.username,
    required this.userId,
    this.onSessionFinished,
    this.apiService,
    super.key,
  });

  final String username;
  final String? userId;
  final VoidCallback? onSessionFinished;
  final ApiService? apiService;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  late final ApiService _apiService;
  late final bool _ownsApiService;
  final List<WorkoutRoutine> _routines = [];
  List<ApiWorkout> _workouts = [];
  bool _loadingWorkouts = true;
  bool _loadingRoutines = true;
  String? _workoutError;
  String? _routineError;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? ApiService();
    _ownsApiService = widget.apiService == null;
    _loadWorkouts();
    _loadRoutines();
  }

  Future<void> _loadWorkouts() async {
    final userId = widget.userId;
    if (userId == null) {
      setState(() {
        _workoutError = 'Sign in again to load exercises.';
        _loadingWorkouts = false;
      });
      return;
    }
    setState(() {
      _loadingWorkouts = true;
      _workoutError = null;
    });
    try {
      final workouts = await _apiService.getWorkouts(userId: userId);
      if (!mounted) return;
      setState(() {
        _workouts = workouts;
        _loadingWorkouts = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _workoutError = error.message;
        _loadingWorkouts = false;
      });
    }
  }

  Future<void> _loadRoutines() async {
    final userId = widget.userId;
    if (userId == null) {
      setState(() {
        _routineError = 'Sign in again to load your routines.';
        _loadingRoutines = false;
      });
      return;
    }
    setState(() {
      _loadingRoutines = true;
      _routineError = null;
    });
    try {
      final routines = await _apiService.getRoutines(userId: userId);
      if (!mounted) return;
      setState(() {
        _routines
          ..clear()
          ..addAll(routines);
        _loadingRoutines = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _routineError = error.message;
        _loadingRoutines = false;
      });
    }
  }

  @override
  void dispose() {
    if (_ownsApiService) _apiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
      children: [
        _buildHeader(),
        const SizedBox(height: 28),
        if (_loadingWorkouts)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: LinearProgressIndicator(),
          )
        else if (_workoutError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _CatalogError(
              message: _workoutError!,
              onRetry: _loadWorkouts,
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My routines',
                    style: GoogleFonts.lato(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_routines.length} saved '
                    '${_routines.length == 1 ? 'routine' : 'routines'}',
                    style: GoogleFonts.lato(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: _createRoutine,
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text('New routine'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.lato(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loadingRoutines)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 22),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_routineError != null)
          _RoutineLoadError(message: _routineError!, onRetry: _loadRoutines)
        else if (_routines.isEmpty)
          _buildEmptyState(),
        ..._routines.map(
          (routine) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _RoutineCard(
              routine: routine,
              onStart: () => _showStartSheet(routine),
              onEdit: () => _editRoutine(routine),
              onDelete: () => _deleteRoutine(routine),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    final initial = widget.username.trim().isEmpty
        ? '?'
        : widget.username.trim()[0].toUpperCase();

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Workout',
                style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Make every session count.',
                style: GoogleFonts.lato(
                  color: AppColors.secondaryText,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.outline),
          ),
          child: Text(
            initial,
            style: GoogleFonts.lato(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.library_add_check_rounded,
            color: AppColors.secondaryText,
            size: 30,
          ),
          const SizedBox(height: 10),
          Text(
            'Create your first routine',
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Add a training plan to get started.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(
              color: AppColors.secondaryText,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createRoutine() async {
    final userId = widget.userId;
    if (userId == null) {
      _showMessage('Sign in again before creating a routine.');
      return;
    }
    final routine = await Navigator.of(context).push<WorkoutRoutine>(
      MaterialPageRoute<WorkoutRoutine>(
        builder: (_) => NewRoutineScreen(workouts: _workouts),
      ),
    );
    if (!mounted || routine == null) return;
    try {
      final savedRoutine = await _apiService.createRoutine(
        userId: userId,
        routine: routine,
      );
      if (!mounted) return;
      setState(() => _routines.insert(0, savedRoutine));
    } on ApiException catch (error) {
      if (mounted) _showMessage('Could not save routine: ${error.message}');
    }
  }

  Future<void> _editRoutine(WorkoutRoutine existing) async {
    final userId = widget.userId;
    if (userId == null) {
      _showMessage('Sign in again before editing a routine.');
      return;
    }
    final routine = await Navigator.of(context).push<WorkoutRoutine>(
      MaterialPageRoute<WorkoutRoutine>(
        builder: (_) =>
            NewRoutineScreen(workouts: _workouts, routine: existing),
      ),
    );
    if (!mounted || routine == null) return;
    try {
      final savedRoutine = await _apiService.updateRoutine(
        userId: userId,
        routine: routine.copyWithId(existing.id),
      );
      if (!mounted) return;
      final index = _routines.indexOf(existing);
      if (index >= 0) setState(() => _routines[index] = savedRoutine);
    } on ApiException catch (error) {
      if (mounted) _showMessage('Could not update routine: ${error.message}');
    }
  }

  Future<void> _showStartSheet(WorkoutRoutine routine) async {
    final started = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.outline,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                routine.name,
                style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                '${routine.exerciseCount} exercises',
                style: GoogleFonts.lato(
                  color: AppColors.secondaryText,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start workout'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  textStyle: GoogleFonts.lato(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (started != true || !mounted) return;

    final userId = widget.userId;
    final routineId = routine.id;
    if (userId == null || routineId == null) {
      _showMessage(
        'This routine is missing its saved ID. Refresh and try again.',
      );
      return;
    }

    try {
      final sessionId = await _apiService.startWorkoutSession(
        userId: userId,
        routineId: routineId,
      );
      if (!mounted) return;
      final completed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => WorkoutSessionScreen(
            routine: routine,
            sessionId: sessionId,
            userId: userId,
            apiService: _apiService,
          ),
        ),
      );
      if (completed == true && mounted) {
        await _loadRoutines();
        if (!mounted) return;
        widget.onSessionFinished?.call();
        _showMessage('Workout saved: ${routine.name}');
      }
    } on ApiException catch (error) {
      if (mounted) _showMessage('Could not start workout: ${error.message}');
    }
  }

  Future<void> _deleteRoutine(WorkoutRoutine routine) async {
    final userId = widget.userId;
    final routineId = routine.id;
    if (userId == null || routineId == null) {
      _showMessage('This routine is missing its saved ID.');
      return;
    }
    try {
      await _apiService.deleteRoutine(userId: userId, routineId: routineId);
      if (mounted) setState(() => _routines.remove(routine));
    } on ApiException catch (error) {
      if (mounted) _showMessage('Could not delete routine: ${error.message}');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.routine,
    required this.onStart,
    required this.onEdit,
    required this.onDelete,
  });

  final WorkoutRoutine routine;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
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
              const _RoutineIcon(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      routine.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.lato(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      routine.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.lato(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Routine options',
                color: AppColors.surfaceAccent,
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: AppColors.secondaryText,
                ),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(
                      'Edit routine',
                      style: GoogleFonts.lato(color: Colors.white),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete routine',
                      style: GoogleFonts.lato(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 13),
          _RoutineDetail(
            icon: Icons.fitness_center_rounded,
            label:
                '${routine.exerciseCount} ${routine.exerciseCount == 1 ? 'exercise' : 'exercises'}',
          ),
          if (routine.exercises.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...routine.exercises.map(
              (exercise) => Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        exercise.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.lato(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${exercise.sets.length} sets',
                      style: GoogleFonts.lato(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 46,
            child: FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text('Start routine'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.background,
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.lato(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutineIcon extends StatelessWidget {
  const _RoutineIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.surfaceAccent,
        borderRadius: BorderRadius.circular(13),
      ),
      child: const Icon(
        Icons.fitness_center_rounded,
        color: AppColors.secondaryText,
        size: 22,
      ),
    );
  }
}

class _RoutineDetail extends StatelessWidget {
  const _RoutineDetail({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceAccent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.secondaryText, size: 13),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.lato(
              color: AppColors.secondaryText,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.secondaryText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Could not load exercises: $message',
                  style: GoogleFonts.lato(color: AppColors.secondaryText),
                ),
                const SizedBox(height: 4),
                Text(
                  'Check that the API is running and GET /api/workouts is '
                  'registered. You can still add custom exercises.',
                  style: GoogleFonts.lato(
                    color: AppColors.inactiveText,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _RoutineLoadError extends StatelessWidget {
  const _RoutineLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.secondaryText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Could not load routines: $message',
              style: GoogleFonts.lato(color: AppColors.secondaryText),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
