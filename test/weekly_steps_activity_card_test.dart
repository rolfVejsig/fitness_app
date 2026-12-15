import 'package:fitness_app/widgets/weekly_steps_activity_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('weekly activity chart shows goal progress and today', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeeklyStepsActivityCard(
            todaySteps: 8000,
            weekSteps: const [0, 8000, 4000, 0, 500, 9000, 0],
            todayIndex: 1,
            goal: 8000,
            isLoading: false,
            error: null,
            onSetGoal: () {},
          ),
        ),
      ),
    );

    expect(find.text('Goal reached today'), findsOneWidget);
    expect(find.text('Goal reached 2/7 days'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.byKey(const ValueKey('weekly-steps-chart')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('weekday labels align with the chart bar columns', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 350,
              child: WeeklyStepsActivityCard(
                todaySteps: 8000,
                weekSteps: const [1000, 8000, 4000, 0, 500, 9000, 0],
                todayIndex: 1,
                goal: 8000,
                isLoading: false,
                error: null,
                onSetGoal: () {},
              ),
            ),
          ),
        ),
      ),
    );

    final chart = tester.getRect(
      find.byKey(const ValueKey('weekly-steps-chart')),
    );
    final tuesday = tester.getRect(find.text('Tue'));
    final plotWidth = chart.width - 36 - 4;
    final expectedTuesdayCenter = chart.left + 36 + plotWidth * 1.5 / 7;

    expect(tuesday.center.dx, closeTo(expectedTuesdayCenter, 0.1));
  });
}
