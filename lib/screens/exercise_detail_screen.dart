import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../models/workout_routine.dart';
import '../theme/app_colors.dart';

class ExerciseDetailScreen extends StatefulWidget {
  const ExerciseDetailScreen({required this.exercise, super.key});

  final RoutineExercise exercise;

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen> {
  final List<_SetDraft> _sets = [];
  
  @override
  void initState() {
    super.initState();
    _sets.addAll(widget.exercise.sets.map(_SetDraft.fromSet));
    if (_sets.isEmpty) {
      _sets.addAll(List.generate(3, (_) => _SetDraft()));
    }
  }

  @override
  void dispose() {
    for (final set in _sets) {
      set.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        leadingWidth: 84,
        leading: TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: AppColors.secondaryText),
          child: const Text('Cancel'),
        ),
        centerTitle: true,
        title: Text(
          'Exercise',
          style: GoogleFonts.lato(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _save,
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
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceAccent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.fitness_center_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.exercise.name,
                          style: GoogleFonts.lato(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.exercise.muscleGroup,
                          style: GoogleFonts.lato(
                            color: AppColors.secondaryText,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.more_vert, color: Colors.white),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  const SizedBox(
                    width: 64,
                    child: Text('SET', style: _columnLabelStyle),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('KG', style: _columnLabelStyle)),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('REPS', style: _columnLabelStyle)),
                  const SizedBox(width: 42),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  itemCount: _sets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _buildSetRow(index),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _addSet,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Set'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.surfaceAccent,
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

  Widget _buildSetRow(int index) {
    return Row(
      children: [
        Container(
          width: 64,
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surfaceAccent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '${index + 1}',
            style: GoogleFonts.lato(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _setField(
            controller: _sets[index].kgController,
            key: ValueKey('set-$index-kg'),
            decimal: true,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _setField(
            controller: _sets[index].repsController,
            key: ValueKey('set-$index-reps'),
          ),
        ),
        SizedBox(
          width: 42,
          child: IconButton(
            tooltip: 'Remove set',
            onPressed: _sets.length == 1 ? null : () => _removeSet(index),
            icon: const Icon(Icons.remove_circle_outline),
            color: AppColors.secondaryText,
          ),
        ),
      ],
    );
  }

  Widget _setField({
    required TextEditingController controller,
    required Key key,
    bool decimal = false,
  }) {
    return TextField(
      key: key,
      controller: controller,
      cursorColor: AppColors.accent,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      style: GoogleFonts.lato(color: Colors.white, fontSize: 17),
      decoration: InputDecoration(
        hintText: '-',
        hintStyle: GoogleFonts.lato(color: AppColors.inactiveText),
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accent),
        ),
      ),
    );
  }

  void _addSet() {
    setState(() => _sets.add(_SetDraft()));
  }

  void _removeSet(int index) {
    setState(() {
      _sets.removeAt(index).dispose();
    });
  }

  void _save() {
    final sets = <ExerciseSet>[];
    for (var index = 0; index < _sets.length; index++) {
      final kgText = _sets[index].kgController.text.trim();
      final repsText = _sets[index].repsController.text.trim();
      final kg = kgText.isEmpty ? null : double.tryParse(kgText);
      final reps = repsText.isEmpty ? null : int.tryParse(repsText);
      if ((kgText.isNotEmpty && (kg == null || !kg.isFinite || kg < 0)) ||
          (repsText.isNotEmpty && (reps == null || reps < 1))) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Check the kg and reps for set ${index + 1}.'),
          ),
        );
        return;
      }
      sets.add(ExerciseSet(kg: kg, reps: reps));
    }

    Navigator.of(context).pop(
      RoutineExercise(
        workoutId: widget.exercise.workoutId,
        name: widget.exercise.name,
        muscleGroup: widget.exercise.muscleGroup,
        sets: sets,
      ),
    );
  }
}

const _columnLabelStyle = TextStyle(
  color: AppColors.inactiveText,
  fontSize: 12,
  fontWeight: FontWeight.w700,
);

class _SetDraft {
  _SetDraft({String? kg, String? reps})
    : kgController = TextEditingController(text: kg ?? ''),
      repsController = TextEditingController(text: reps ?? '');

  factory _SetDraft.fromSet(ExerciseSet set) => _SetDraft(
    kg: set.kg == null ? null : _formatNumber(set.kg!),
    reps: set.reps?.toString(),
  );

  final TextEditingController kgController;
  final TextEditingController repsController;

  void dispose() {
    kgController.dispose();
    repsController.dispose();
  }
}

String _formatNumber(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';
