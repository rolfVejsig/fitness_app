class WorkoutRoutine {
  const WorkoutRoutine({this.id, required this.name, required this.exercises});

  final String? id;
  final String name;
  final List<RoutineExercise> exercises;

  String get description => exercises.isEmpty
      ? 'No exercises added'
      : exercises.map((exercise) => exercise.muscleGroup).toSet().join(', ');

  int get exerciseCount => exercises.length;

  WorkoutRoutine copyWithId(String? id) {
    return WorkoutRoutine(id: id, name: name, exercises: exercises);
  }
}

class RoutineExercise {
  const RoutineExercise({
    required this.name,
    required this.muscleGroup,
    required this.sets,
    this.workoutId,
    this.userWorkoutId,
  });

  final String? workoutId;
  final String? userWorkoutId;
  final String name;
  final String muscleGroup;
  final List<ExerciseSet> sets;
}

class ExerciseSet {
  const ExerciseSet({this.kg, this.reps});

  final double? kg;
  final int? reps;
}
