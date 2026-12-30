import 'dart:async';

import 'package:englizia/app/shell/practice_due.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'the last count of whichever tab was open stays for the others',
    () async {
      final due = PracticeDue();
      final home = StreamController<int?>();
      due.follow(home.stream);

      home
        ..add(null)
        ..add(12);
      await pumpEventQueue();
      expect(due.value, 12);

      // Home closes, «تدرّب» opens, and a review is done there.
      await home.close();
      final practice = StreamController<int?>();
      due.follow(practice.stream);
      practice.add(null);
      await pumpEventQueue();
      expect(due.value, 12);
      practice.add(3);
      await pumpEventQueue();
      expect(due.value, 3);
      await practice.close();
    },
  );
}
