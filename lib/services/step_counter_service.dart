import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class StepCounterService {
  static const _backgroundTrackingChannel = MethodChannel(
    'com.example.fitness_app/step_counter',
  );
  static const _backgroundStepsChannel = EventChannel(
    'com.example.fitness_app/step_counter_events',
  );

  StepCounterService({
    required this.userId,
    required this._apiService,
    this._stepStream,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final String userId;
  final ApiService _apiService;
  final Stream<int>? _stepStream;
  final DateTime Function() _clock;
  final StreamController<int> _stepsController =
      StreamController<int>.broadcast();
  final StreamController<String> _errorsController =
      StreamController<String>.broadcast();

  StreamSubscription<int>? _subscription;
  Future<void> _pendingUpdates = Future<void>.value();
  String? _stateDate;
  int? _baseline;
  int? _lastRaw;
  int _offset = 0;
  int _steps = 0;
  int _lastSavedSteps = -1;
  bool _androidBackgroundTracking = false;

  Stream<int> get steps => _stepsController.stream;
  Stream<String> get errors => _errorsController.stream;

  Future<void> start() async {
    if (_stepStream == null &&
        (kIsWeb ||
            (defaultTargetPlatform != TargetPlatform.android &&
                defaultTargetPlatform != TargetPlatform.iOS))) {
      return;
    }

    if (_stepStream == null) {
      final permission = defaultTargetPlatform == TargetPlatform.android
          ? Permission.activityRecognition
          : Permission.sensors;
      late final PermissionStatus status;
      try {
        status = await permission.request();
      } on MissingPluginException {
        _errorsController.add(
          'Step counting is not available in this app build.',
        );
        return;
      } on PlatformException {
        _errorsController.add('Could not request permission to count steps.');
        return;
      }
      if (!status.isGranted) {
        _errorsController.add(
          'Allow motion and fitness access to count your steps.',
        );
        return;
      }

      if (defaultTargetPlatform == TargetPlatform.android) {
        final notificationPermission = await Permission.notification.request();
        if (!notificationPermission.isGranted) {
          _errorsController.add(
            'Allow notifications to keep step counting active in the background.',
          );
          return;
        }

        _subscription = _backgroundStepsChannel
            .receiveBroadcastStream()
            .cast<int>()
            .listen(
              (steps) {
                _steps = steps;
                _stepsController.add(steps);
              },
              onError: (Object error) {
                _errorsController.add(
                  'Background step counting is unavailable: $error',
                );
              },
            );
        try {
          await _backgroundTrackingChannel.invokeMethod<void>('start', {
            'userId': userId,
            'baseUrl': ApiService.defaultBaseUrl,
          });
          _androidBackgroundTracking = true;
        } on PlatformException catch (error) {
          await _subscription?.cancel();
          _subscription = null;
          _errorsController.add(
            error.message ?? 'Could not start background step counting.',
          );
        }
        return;
      }
    }

    final stream =
        _stepStream ?? Pedometer.stepCountStream.map((event) => event.steps);
    _subscription = stream.listen(
      (rawSteps) {
        _pendingUpdates = _pendingUpdates
            .then((_) => _processStepCount(rawSteps))
            .catchError((Object error) {
              _errorsController.add(
                error is ApiException
                    ? error.message
                    : 'Could not update your step count.',
              );
            });
      },
      onError: (Object error) {
        _errorsController.add(
          'Step counting is unavailable on this device: $error',
        );
      },
    );
  }

  Future<void> _processStepCount(int rawSteps) async {
    if (rawSteps < 0) return;
    final preferences = await SharedPreferences.getInstance();
    final today = _formatDate(_clock());
    if (_stateDate != today) {
      final savedDate = preferences.getString(_key('date'));
      final savedBaseline = preferences.getInt(_key('baseline'));
      final savedLastRaw = preferences.getInt(_key('lastRaw'));
      final savedOffset = preferences.getInt(_key('offset'));
      final savedSteps = preferences.getInt(_key('steps'));
      final remoteSteps = await _apiService.getDailySteps(
        userId: userId,
        date: today,
      );
      if (savedDate == today &&
          savedBaseline != null &&
          savedLastRaw != null &&
          savedOffset != null &&
          savedSteps != null) {
        _baseline = savedBaseline;
        _lastRaw = savedLastRaw;
        _offset = savedOffset;
        _steps = savedSteps;
        if (rawSteps < _lastRaw!) {
          _baseline = rawSteps;
          _offset = _steps;
        }
        final localTotal = _offset + rawSteps - _baseline!;
        if (remoteSteps > localTotal) {
          _baseline = rawSteps;
          _offset = remoteSteps;
          _steps = remoteSteps;
        } else {
          _steps = localTotal > _steps ? localTotal : _steps;
        }
      } else {
        _offset = remoteSteps;
        _baseline = rawSteps;
        _steps = remoteSteps;
      }
      _lastRaw = rawSteps;
      _lastSavedSteps = remoteSteps;
      _stateDate = today;
    }

    if (rawSteps < _lastRaw!) {
      _offset = _steps;
      _baseline = rawSteps;
    }
    _steps = _offset + rawSteps - _baseline!;
    if (_steps < 0) _steps = _offset;
    _lastRaw = rawSteps;

    await preferences.setString(_key('date'), today);
    await preferences.setInt(_key('baseline'), _baseline!);
    await preferences.setInt(_key('lastRaw'), _lastRaw!);
    await preferences.setInt(_key('offset'), _offset);
    await preferences.setInt(_key('steps'), _steps);
    _stepsController.add(_steps);

    if (_steps > _lastSavedSteps) {
      await _apiService.saveDailySteps(
        userId: userId,
        date: today,
        steps: _steps,
      );
      _lastSavedSteps = _steps;
    }
  }

  String _key(String key) => 'fitness_steps_${userId}_$key';

  Future<void> stopBackgroundTracking() async {
    if (!_androidBackgroundTracking) return;
    await _backgroundTrackingChannel.invokeMethod<void>('stop');
    _androidBackgroundTracking = false;
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _pendingUpdates;
    await _stepsController.close();
    await _errorsController.close();
  }
}
