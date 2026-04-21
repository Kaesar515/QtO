import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/application/ai_work_scheduler.dart';

void main() {
  test('interactive work starts before queued background work', () async {
    final scheduler = AiWorkScheduler();
    final firstNotePermit = await scheduler.acquire(AiWorkType.noteRefine);
    final started = <String>[];

    final backgroundStarted = Completer<void>();
    final releaseChat = Completer<void>();
    final chatStarted = Completer<void>();

    unawaited(() async {
      final permit = await scheduler.acquire(AiWorkType.noteRefine);
      started.add('background-note');
      backgroundStarted.complete();
      permit.release();
    }());

    unawaited(() async {
      final permit = await scheduler.acquire(AiWorkType.chatInteractive);
      started.add('chat');
      chatStarted.complete();
      await releaseChat.future;
      permit.release();
    }());

    await Future<void>.delayed(Duration.zero);
    firstNotePermit.release();

    await chatStarted.future;
    expect(started, ['chat']);
    expect(backgroundStarted.isCompleted, isFalse);

    releaseChat.complete();
    await backgroundStarted.future;
    expect(started, ['chat', 'background-note']);
  });

  test('background work starts before queued maintenance work', () async {
    final scheduler = AiWorkScheduler();
    final activeChatPermit =
        await scheduler.acquire(AiWorkType.chatInteractive);
    final started = <String>[];

    final maintenanceStarted = Completer<void>();
    final backgroundStarted = Completer<void>();
    final releaseBackground = Completer<void>();

    unawaited(() async {
      final permit = await scheduler.acquire(AiWorkType.benchmark);
      started.add('benchmark');
      maintenanceStarted.complete();
      permit.release();
    }());

    unawaited(() async {
      final permit = await scheduler.acquire(AiWorkType.noteRefine);
      started.add('background-note');
      backgroundStarted.complete();
      await releaseBackground.future;
      permit.release();
    }());

    await Future<void>.delayed(Duration.zero);
    activeChatPermit.release();

    await backgroundStarted.future;
    expect(started, ['background-note']);
    expect(maintenanceStarted.isCompleted, isFalse);

    releaseBackground.complete();
    await maintenanceStarted.future;
    expect(started, ['background-note', 'benchmark']);
  });

  test('reports when background work is paused for interactive work', () async {
    final scheduler = AiWorkScheduler();
    final activeBackgroundPermit =
        await scheduler.acquire(AiWorkType.noteRefine);

    final interactiveQueued = scheduler.acquire(AiWorkType.chatInteractive);
    final backgroundQueued = scheduler.acquire(AiWorkType.noteRefine);

    await Future<void>.delayed(Duration.zero);

    final statusWhileBlocked = scheduler.currentStatus;
    expect(statusWhileBlocked.backgroundPausedForInteractive, isTrue);
    expect(statusWhileBlocked.pendingInteractive, 1);
    expect(statusWhileBlocked.pendingBackground, 1);

    activeBackgroundPermit.release();
    final interactivePermit = await interactiveQueued;
    interactivePermit.release();
    final backgroundPermit = await backgroundQueued;
    backgroundPermit.release();
  });

  test('parallel mode allows chat and note work at the same time', () async {
    final scheduler = AiWorkScheduler(parallelSupported: true);
    final started = <String>[];
    final releaseInteractive = Completer<void>();
    final releaseBackground = Completer<void>();

    final interactiveFuture = () async {
      final permit = await scheduler.acquire(AiWorkType.chatInteractive);
      started.add('chat');
      await releaseInteractive.future;
      permit.release();
    }();

    final backgroundFuture = () async {
      final permit = await scheduler.acquire(AiWorkType.noteRefine);
      started.add('note');
      await releaseBackground.future;
      permit.release();
    }();

    await Future<void>.delayed(Duration.zero);

    expect(started.toSet(), <String>{'chat', 'note'});
    expect(scheduler.currentStatus.parallelSupported, isTrue);
    expect(scheduler.currentStatus.activeWorkTypes, hasLength(2));

    releaseInteractive.complete();
    releaseBackground.complete();
    await Future.wait(<Future<void>>[interactiveFuture, backgroundFuture]);
  });

  test('manual background pause blocks new note work until released', () async {
    final scheduler = AiWorkScheduler(parallelSupported: true);
    final pause = scheduler.pauseBackground('chat open');
    final started = Completer<void>();

    final backgroundFuture = () async {
      final permit = await scheduler.acquire(AiWorkType.noteRefine);
      started.complete();
      permit.release();
    }();

    await Future<void>.delayed(Duration.zero);
    expect(started.isCompleted, isFalse);
    expect(scheduler.currentStatus.backgroundManuallyPaused, isTrue);
    expect(scheduler.currentStatus.backgroundPauseReason, 'chat open');

    pause.release();
    await started.future;
    await backgroundFuture;
    expect(scheduler.currentStatus.backgroundManuallyPaused, isFalse);
  });
}
