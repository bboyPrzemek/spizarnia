import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;

/// Uruchamia strumień ponownie, gdy Firestore chwilowo odmówi dostępu
/// (permission-denied). Zdarza się to zaraz po założeniu konta lub spiżarni,
/// zanim serwer zdąży zobaczyć świeży zapis. Po kilku nieudanych próbach
/// błąd jest zgłaszany normalnie.
Stream<T> retryingStream<T>(
  Stream<T> Function() make, {
  int maxAttempts = 6,
}) {
  late StreamController<T> controller;
  StreamSubscription<T>? sub;
  var attempt = 0;
  var cancelled = false;
  var startedAt = DateTime.now();

  void start() {
    startedAt = DateTime.now();
    sub = make().listen(
      controller.add,
      onError: (Object error, StackTrace stack) {
        if (cancelled) return;
        // Po dłuższym spokoju licznik prób zaczyna się od nowa.
        if (DateTime.now().difference(startedAt) > const Duration(seconds: 30)) {
          attempt = 0;
        }
        final retryable = error is FirebaseException &&
            error.code == 'permission-denied' &&
            attempt < maxAttempts;
        if (retryable) {
          attempt++;
          sub?.cancel();
          Future.delayed(Duration(milliseconds: 600 * attempt), () {
            if (!cancelled) start();
          });
        } else {
          controller.addError(error, stack);
        }
      },
    );
  }

  controller = StreamController<T>(
    onListen: start,
    onCancel: () {
      cancelled = true;
      return sub?.cancel();
    },
  );
  return controller.stream;
}
