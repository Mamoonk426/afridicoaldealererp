import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afridicoaldealererp/features/authentication/services/session_inactivity_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SessionInactivityService (CT-016 10-Minute Policy)', () {
    late DateTime currentTime;
    DateTime clock() => currentTime;

    setUp(() {
      currentTime = DateTime.utc(2026, 10, 30, 10, 0, 0);
    });

    test('confirmed default inactivity timeout is strictly 10 minutes', () {
      expect(
        SessionInactivityService.defaultTimeout,
        equals(const Duration(minutes: 10)),
      );
    });

    test('start initializes last activity time and observer', () {
      final service = SessionInactivityService(clock: clock);
      addTearDown(service.dispose);

      expect(service.isStarted, isFalse);
      service.start();
      expect(service.isStarted, isTrue);
      expect(service.lastActivityTime, equals(currentTime));
    });

    test('recordActivity updates last activity timestamp', () {
      final service = SessionInactivityService(clock: clock);
      addTearDown(service.dispose);
      service.start();

      currentTime = currentTime.add(const Duration(minutes: 4));
      service.recordActivity();
      expect(service.lastActivityTime, equals(currentTime));
    });

    test(
      'hardware keyboard events record user activity and reset timer',
      () async {
        final service = SessionInactivityService(clock: clock);
        addTearDown(service.dispose);
        service.start();

        currentTime = currentTime.add(const Duration(minutes: 7));
        await simulateKeyDownEvent(LogicalKeyboardKey.keyA);
        expect(service.lastActivityTime, equals(currentTime));
      },
    );

    test(
      'checkIsTimedOut returns false when under 10 minutes of inactivity',
      () {
        var timedOut = false;
        final service = SessionInactivityService(
          clock: clock,
          onTimeout: () => timedOut = true,
        );
        addTearDown(service.dispose);
        service.start();

        currentTime = currentTime.add(const Duration(minutes: 9, seconds: 59));
        final result = service.checkIsTimedOut();

        expect(result, isFalse);
        expect(timedOut, isFalse);
      },
    );

    test(
      'checkIsTimedOut returns true and fires onTimeout when 10 minutes elapse',
      () {
        var timeoutCount = 0;
        final service = SessionInactivityService(
          clock: clock,
          onTimeout: () => timeoutCount++,
        );
        addTearDown(service.dispose);
        service.start();

        currentTime = currentTime.add(const Duration(minutes: 10));
        final result = service.checkIsTimedOut();

        expect(result, isTrue);
        expect(timeoutCount, equals(1));
      },
    );

    test(
      'backgrounding for under 10 minutes and resuming does not trigger lock',
      () {
        var timedOut = false;
        final service = SessionInactivityService(
          clock: clock,
          onTimeout: () => timedOut = true,
        );
        addTearDown(service.dispose);
        service.start();

        // App goes to background
        currentTime = currentTime.add(const Duration(minutes: 2));
        service.didChangeAppLifecycleState(AppLifecycleState.paused);
        expect(service.backgroundedTime, equals(currentTime));

        // Resumes 8 minutes later (total background = 8 min < 10 min)
        currentTime = currentTime.add(const Duration(minutes: 8));
        service.didChangeAppLifecycleState(AppLifecycleState.resumed);

        expect(service.backgroundedTime, isNull);
        expect(timedOut, isFalse);
      },
    );

    test('backgrounding for 10 or more minutes and resuming immediately triggers auto-lock', () {
      var timedOut = false;
      final service = SessionInactivityService(
        clock: clock,
        onTimeout: () => timedOut = true,
      );
      addTearDown(service.dispose);
      service.start();

      // App goes to background
      service.didChangeAppLifecycleState(AppLifecycleState.paused);

      // Resumes 10 minutes 1 second later
      currentTime = currentTime.add(const Duration(minutes: 10, seconds: 1));
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(service.backgroundedTime, isNull);
      expect(timedOut, isTrue);
    });

    test('disposing cancels tracking and removes observer', () {
      var timedOut = false;
      final service = SessionInactivityService(
        clock: clock,
        onTimeout: () => timedOut = true,
      );
      service.start();
      service.dispose();

      expect(service.isStarted, isFalse);
      currentTime = currentTime.add(const Duration(minutes: 20));
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(timedOut, isFalse);
    });
  });
}
