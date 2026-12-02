class WorkoutRoutine {
  const WorkoutRoutine({required this.name, required this.exercises});

  final String name;
  final List<RoutineExercise> exercises;

  String get description => exercises.isEmpty
      ? 'No exercises added'
      : exercises.map((exercise) => exercise.muscleGroup).toSet().join(', ');

  int get exerciseCount => exercises.length;
}

class RoutineExercise {
  const RoutineExercise({
    required this.name,
    required this.muscleGroup,
    required this.sets,
    this.workoutId,
    this.note,
    this.restEnabled = false,
  });

  final String? workoutId;
  final String name;
  final String muscleGroup;
  final List<ExerciseSet> sets;
  final String? note;
  final bool restEnabled;
}

class ExerciseSet {
  const ExerciseSet({this.kg, this.reps});

  final double? kg;
  final int? reps;
}
