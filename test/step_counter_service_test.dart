import 'dart:async';
import 'dart:convert';

import 'package:fitness_app/services/api_service.dart';
import 'package:fitness_app/services/step_counter_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'tracks daily step deltas, persists them, and resumes after restart',
    () async {
      SharedPreferences.setMockInitialValues({});
      var savedSteps = 10;
      final client = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/steps/42') {
          return http.Response(
            jsonEncode({'date': '2026-12-14', 'steps': savedSteps}),
            200,
          );
        }
        if (request.method == 'PUT' && request.url.path == '/api/steps') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          savedSteps = body['steps'] as int;
          return http.Response(
            jsonEncode({'date': body['step_date'], 'steps': savedSteps}),
            200,
          );
        }
        return http.Response(jsonEncode({'error': 'Unexpected request'}), 500);
      });
      addTearDown(client.close);
      final apiService = ApiService(client: client, baseUrl: 'http://api.test');
      DateTime clock() => DateTime(2026, 12, 14);

      final firstStream = StreamController<int>.broadcast();
      final firstCounter = StepCounterService(
        userId: '42',
        apiService: apiService,
        stepStream: firstStream.stream,
        clock: clock,
      );
      final firstValues = firstCounter.steps.take(3).toList();
      await firstCounter.start();
      firstStream
        ..add(100)
        ..add(105)
        ..add(110);

      expect(await firstValues, [10, 15, 20]);
      await firstCounter.dispose();
      await firstStream.close();
      expect(savedSteps, 20);

      final restartedStream = StreamController<int>.broadcast();
      final restartedCounter = StepCounterService(
        userId: '42',
        apiService: apiService,
        stepStream: restartedStream.stream,
        clock: clock,
      );
      final restartedValues = restartedCounter.steps.take(3).toList();
      await restartedCounter.start();
      restartedStream
        ..add(115)
        ..add(2)
        ..add(7);

      expect(await restartedValues, [25, 25, 30]);
      await restartedCounter.dispose();
      await restartedStream.close();
      expect(savedSteps, 30);
    },
  );
}
