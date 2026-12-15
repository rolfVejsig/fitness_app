import 'dart:convert';

import 'package:fitness_app/models/workout_routine.dart';
import 'package:fitness_app/screens/workout_session_screen.dart';
import 'package:fitness_app/services/api_service.dart';
import 'package:fitness_app/view_models/workout_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('cancelling a workout deletes it and returns without finishing', (
    tester,
  ) async {
    var deleteRequests = 0;
    final client = MockClient((request) async {
      deleteRequests++;
      expect(request.method, 'DELETE');
      expect(request.url.path, '/api/workout_sessions/73');
      expect(request.url.queryParameters['user_id'], '42');
      return http.Response(
        jsonEncode({'message': 'Workout session cancelled.'}),
        200,
      );
    });
    addTearDown(client.close);
    final apiService = ApiService(client: client, baseUrl: 'http://api.test');
    final viewModel = WorkoutViewModel(
      userId: '42',
      apiService: apiService,
    );
    addTearDown(viewModel.dispose);
    addTearDown(apiService.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => WorkoutSessionScreen(
                      routine: const WorkoutRoutine(
                        id: '7',
                        name: 'Push Day',
                        exercises: [
                          RoutineExercise(
                            name: 'Bench Press',
                            muscleGroup: 'Chest',
                            sets: [],
                          ),
                        ],
                      ),
                      sessionId: '73',
                      viewModel: viewModel,
                    ),
                  ),
                );
              },
              child: const Text('Open session'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel workout'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel workout?'), findsOneWidget);
    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();

    expect(deleteRequests, 1);
    expect(find.text('Open session'), findsOneWidget);
  });
}
