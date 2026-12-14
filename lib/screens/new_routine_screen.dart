import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../models/workout_routine.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'exercise_detail_screen.dart';

class NewRoutineScreen extends StatefulWidget {
  const NewRoutineScreen({required this.workouts, this.routine, super.key});

  final List<ApiWorkout> workouts;
  final WorkoutRoutine? routine;

  @override
  State<NewRoutineScreen> createState() => _NewRoutineScreenState();
}

class _NewRoutineScreenState extends State<NewRoutineScreen> {
  late final TextEditingController _nameController;
  final List<RoutineExercise> _exercises = [];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.routine?.name ?? '');
    _exercises.addAll(widget.routine?.exercises ?? const []);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        leadingWidth: 88,
        leading: TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: AppColors.secondaryText),
          child: const Text('Cancel'),
        ),
        centerTitle: true,
        title: Text(
          widget.routine == null ? 'Create Routine' : 'Edit Routine',
          style: GoogleFonts.lato(color: Colors.white, fontSize: 17),
        ),
        actions: [
          TextButton(
            onPressed: _saveRoutine,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Save'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameController,
                cursorColor: AppColors.accent,
                maxLength: 20,
                textCapitalization: TextCapitalization.words,
                style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
                decoration: const InputDecoration(
                  hintText: 'Routine title',
                  hintStyle: TextStyle(color: AppColors.inactiveText),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.outline),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: AppColors.accent),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: _exercises.isEmpty
                    ? Center(
                        child: Text(
                          'Add exercises to build your routine.',
                          style: GoogleFonts.lato(
                            color: AppColors.secondaryText,
                            fontSize: 15,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _exercises.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) =>
                            _buildExerciseTile(index),
                      ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: FilledButton.icon(
                  onPressed: _addExercise,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add exercise'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    textStyle: GoogleFonts.lato(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExerciseTile(int index) {
    final exercise = _exercises[index];
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => _editExercise(index),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceAccent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.fitness_center_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.lato(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${exercise.muscleGroup} · ${exercise.sets.length} sets',
                      style: GoogleFonts.lato(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                color: AppColors.surfaceAccent,
                onSelected: (value) {
                  if (value == 'edit') _editExercise(index);
                  if (value == 'remove') {
                    setState(() => _exercises.removeAt(index));
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit sets')),
                  const PopupMenuItem(
                    value: 'remove',
                    child: Text('Remove exercise'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addExercise() async {
    final exercise = await showModalBottomSheet<RoutineExercise>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _ExercisePickerSheet(workouts: widget.workouts),
    );
    if (!mounted || exercise == null) return;
    await _openExerciseEditor(exercise);
  }

  Future<void> _editExercise(int index) async {
    await _openExerciseEditor(_exercises[index], index: index);
  }

  Future<void> _openExerciseEditor(
    RoutineExercise exercise, {
    int? index,
  }) async {
    final edited = await Navigator.of(context).push<RoutineExercise>(
      MaterialPageRoute<RoutineExercise>(
        builder: (_) => ExerciseDetailScreen(exercise: exercise),
      ),
    );
    if (!mounted || edited == null) return;
    setState(() {
      if (index == null) {
        _exercises.add(edited);
      } else {
        _exercises[index] = edited;
      }
    });
  }

  void _saveRoutine() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showError('Enter a routine title.');
      return;
    }
    if (name.length > 20) {
      _showError('Routine titles must be 20 characters or fewer.');
      return;
    }
    if (_exercises.isEmpty) {
      _showError('Add at least one exercise.');
      return;
    }
    Navigator.of(context)
        .pop(WorkoutRoutine(name: name, exercises: List.of(_exercises)));
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ExercisePickerSheet extends StatefulWidget {
  const _ExercisePickerSheet({required this.workouts});

  final List<ApiWorkout> workouts;

  @override
  State<_ExercisePickerSheet> createState() => _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends State<_ExercisePickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final filtered = widget.workouts.where((workout) {
      final searchable = '${workout.name} ${workout.muscleGroup}'.toLowerCase();
      return searchable.contains(_query.toLowerCase());
    }).toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: (MediaQuery.sizeOf(context).height - bottomInset) * .75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add an exercise',
                style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                cursorColor: AppColors.accent,
                onChanged: (value) => setState(() => _query = value),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Search exercises',
                  hintStyle: TextStyle(color: AppColors.secondaryText),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _createCustomExercise,
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Create a custom exercise'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.outline),
                ),
              ),
              const SizedBox(height: 6),
              Flexible(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          widget.workouts.isEmpty
                              ? 'No database exercises available. Add a custom exercise.'
                              : 'No exercises match your search.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.lato(
                            color: AppColors.secondaryText,
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const Divider(color: AppColors.outline, height: 1),
                        itemBuilder: (context, index) {
                          final workout = filtered[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              workout.name,
                              style: GoogleFonts.lato(color: Colors.white),
                            ),
                            subtitle: Text(
                              workout.muscleGroup,
                              style: GoogleFonts.lato(
                                color: AppColors.secondaryText,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.add_circle_outline_rounded,
                              color: AppColors.accent,
                            ),
                            onTap: () => Navigator.of(context).pop(
                              RoutineExercise(
                                workoutId: workout.id,
                                name: workout.name,
                                muscleGroup: workout.muscleGroup,
                                sets: const [],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createCustomExercise() async {
    final details = await showDialog<_CustomExerciseDetails>(
      context: context,
      builder: (_) => const _CustomExerciseDialog(),
    );
    if (!mounted || details == null) return;
    Navigator.of(context).pop(
      RoutineExercise(
        name: details.name,
        muscleGroup: details.muscleGroup,
        sets: const [],
      ),
    );
  }
}

class _CustomExerciseDetails {
  const _CustomExerciseDetails({required this.name, required this.muscleGroup});

  final String name;
  final String muscleGroup;
}

class _CustomExerciseDialog extends StatefulWidget {
  const _CustomExerciseDialog();

  @override
  State<_CustomExerciseDialog> createState() => _CustomExerciseDialogState();
}

class _CustomExerciseDialogState extends State<_CustomExerciseDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _muscleController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _muscleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        'Custom exercise',
        style: GoogleFonts.lato(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            cursorColor: AppColors.accent,
            maxLength: 20,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Exercise name',
              labelStyle: TextStyle(color: AppColors.secondaryText),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.outline),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.accent),
              ),
            ),
            style: const TextStyle(color: Colors.white),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _muscleController,
            cursorColor: AppColors.accent,
            maxLength: 12,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Muscle group',
              labelStyle: TextStyle(color: AppColors.secondaryText),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.outline),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.accent),
              ),
            ),
            style: const TextStyle(color: Colors.white),
            onSubmitted: (_) => _save(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: AppColors.secondaryText),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: Colors.white,
          ),
          child: const Text('Continue'),
        ),
      ],
    );
  }

  void _save() {
    final name = _nameController.text.trim();
    final muscleGroup = _muscleController.text.trim();
    if (name.isEmpty || muscleGroup.isEmpty) {
      setState(() => _error = 'Enter both an exercise name and muscle group.');
      return;
    }
    if (name.length > 20 || muscleGroup.length > 12) {
      setState(() => _error = 'Exercise names and muscle groups are too long.');
      return;
    }
    Navigator.of(context)
        .pop(_CustomExerciseDetails(name: name, muscleGroup: muscleGroup));
  }
}
