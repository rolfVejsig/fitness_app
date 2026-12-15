import 'dart:math' as math;

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

const _chartLeftInset = 36.0;
const _chartRightInset = 4.0;

class WeeklyStepsActivityCard extends StatelessWidget {
  const WeeklyStepsActivityCard({
    required this.todaySteps,
    required this.weekSteps,
    required this.todayIndex,
    required this.goal,
    required this.isLoading,
    required this.error,
    required this.onSetGoal,
    super.key,
  }) : assert(weekSteps.length == 7),
       assert(todayIndex >= 0 && todayIndex < 7);

  final int? todaySteps;
  final List<int> weekSteps;
  final int todayIndex;
  final int? goal;
  final bool isLoading;
  final String? error;
  final VoidCallback onSetGoal;

  @override
  Widget build(BuildContext context) {
    final currentSteps = todaySteps ?? weekSteps[todayIndex];
    final daysMet = goal == null
        ? 0
        : weekSteps.where((steps) => steps >= goal!).length;
    final goalReached = goal != null && currentSteps >= goal!;

    return Container(
      height: 350,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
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
              const Icon(Icons.insights_rounded, color: AppColors.secondaryText, size: 20),
              const SizedBox(width: 9),
              Text(
                'Activity',
                style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                'THIS WEEK',
                style: GoogleFonts.lato(
                  color: AppColors.secondaryText,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatSteps(currentSteps),
                      style: GoogleFonts.lato(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'steps today',
                      style: GoogleFonts.lato(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (goal == null)
                TextButton.icon(
                  onPressed: onSetGoal,
                  icon: const Icon(Icons.flag_rounded, size: 16),
                  label: const Text('Set daily goal'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF47D7FF),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          goalReached
                              ? Icons.check_circle_rounded
                              : Icons.flag_rounded,
                          color: goalReached
                              ? const Color(0xFF36D18B)
                              : const Color(0xFF47D7FF),
                          size: 15,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          goalReached
                              ? 'Goal reached today'
                              : '${_formatSteps(math.max(goal! - currentSteps, 0))} to goal',
                          style: GoogleFonts.lato(
                            color: goalReached
                                ? const Color(0xFF70E1AE)
                                : AppColors.secondaryText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Goal reached $daysMet/7 days',
                      style: GoogleFonts.lato(
                        color: AppColors.secondaryText,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 3),
            Text(
              error!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.lato(color: Colors.redAccent, fontSize: 11),
            ),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: Semantics(
              label: _chartDescription(),
              child: ExcludeSemantics(
                child: CustomPaint(
                  key: const ValueKey('weekly-steps-chart'),
                  painter: _WeeklyStepsChartPainter(
                    steps: weekSteps,
                    goal: goal,
                    todayIndex: todayIndex,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(
              left: _chartLeftInset,
              right: _chartRightInset,
            ),
            child: Row(
              children: List.generate(7, (index) {
                final isToday = index == todayIndex;
                return Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index],
                        style: GoogleFonts.lato(
                          color: isToday
                              ? Colors.white
                              : AppColors.secondaryText,
                          fontSize: 10,
                          fontWeight: isToday
                              ? FontWeight.w700
                              : FontWeight.normal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isToday ? 'Today' : '',
                        style: GoogleFonts.lato(
                          color: const Color(0xFF47D7FF),
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          if (isLoading) ...[
            const SizedBox(height: 5),
            const LinearProgressIndicator(
              minHeight: 2,
              color: Color(0xFF47D7FF),
              backgroundColor: AppColors.surfaceAccent,
            ),
          ],
        ],
      ),
    );
  }

  String _chartDescription() {
    final labels = <String>[];
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    for (var index = 0; index < weekSteps.length; index++) {
      labels.add('${weekdays[index]}: ${weekSteps[index]} steps');
    }
    return labels.join(', ');
  }

  static String _formatSteps(int steps) {
    return steps.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
  }
}

class _WeeklyStepsChartPainter extends CustomPainter {
  const _WeeklyStepsChartPainter({
    required this.steps,
    required this.goal,
    required this.todayIndex,
  });

  final List<int> steps;
  final int? goal;
  final int todayIndex;

  @override
  void paint(Canvas canvas, Size size) {
    const topInset = 20.0;
    const bottomInset = 4.0;
    final chart = Rect.fromLTRB(
      _chartLeftInset,
      topInset,
      size.width - _chartRightInset,
      size.height - bottomInset,
    );
    if (chart.width <= 0 || chart.height <= 0) return;

    final largestStepValue = steps.fold<int>(
      0,
      (largest, value) => value > largest ? value : largest,
    );
    final largestValue = math.max(goal ?? 0, largestStepValue);
    final maxValue = largestValue == 0
        ? 1000.0
        : math.max(1000, (largestValue * 1.15).ceil()).toDouble();
    final gridPaint = Paint()
      ..color = AppColors.outline
      ..strokeWidth = 1;
    for (var index = 0; index <= 3; index++) {
      final y = chart.bottom - chart.height * index / 3;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      _drawText(
        canvas,
        _formatCompact((maxValue * index / 3).round()),
        Offset(0, y - 6),
        color: AppColors.secondaryText,
        fontSize: 9,
      );
    }

    final slotWidth = chart.width / 7;
    final barWidth = math.min(slotWidth * 0.54, 28.0);
    for (var index = 0; index < steps.length; index++) {
      final value = steps[index].toDouble().clamp(0, maxValue);
      final barHeight = value / maxValue * chart.height;
      final left = chart.left + slotWidth * index + (slotWidth - barWidth) / 2;
      final top = chart.bottom - barHeight;
      if (barHeight > 0) {
        final reachedGoal = goal != null && steps[index] >= goal!;
        final isToday = index == todayIndex;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(left, top, left + barWidth, chart.bottom),
            topLeft: const Radius.circular(5),
            topRight: const Radius.circular(5),
          ),
          Paint()
            ..color = reachedGoal
                ? const Color(0xFF36C987)
                : isToday
                ? const Color(0xFF47D7FF)
                : const Color(0xFF7194C4),
        );
        _drawText(
          canvas,
          _formatCompact(steps[index]),
          Offset(left + barWidth / 2, math.max(top - 14, 1)),
          color: Colors.white,
          fontSize: 9,
          centered: true,
        );
      }
    }

    final target = goal;
    if (target != null && target > 0) {
      final y = chart.bottom - target / maxValue * chart.height;
      final goalPaint = Paint()
        ..color = const Color(0xFF36D18B)
        ..strokeWidth = 1.5;
      for (var x = chart.left; x < chart.right; x += 9) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 5, chart.right), y),
          goalPaint,
        );
      }
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset, {
    required Color color,
    required double fontSize,
    bool centered = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(centered ? offset.dx - painter.width / 2 : offset.dx, offset.dy),
    );
  }

  static String _formatCompact(int value) {
    if (value < 10000) return value.toString();
    final thousands = value / 1000;
    final formatted = thousands == thousands.roundToDouble()
        ? thousands.toInt().toString()
        : thousands.toStringAsFixed(1);
    return '${formatted}k';
  }

  @override
  bool shouldRepaint(covariant _WeeklyStepsChartPainter oldDelegate) {
    if (goal != oldDelegate.goal ||
        todayIndex != oldDelegate.todayIndex ||
        steps.length != oldDelegate.steps.length) {
      return true;
    }
    for (var index = 0; index < steps.length; index++) {
      if (steps[index] != oldDelegate.steps[index]) return true;
    }
    return false;
  }
}
