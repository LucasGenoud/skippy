import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/state/sparse_position.dart';

void main() {
  test('a drop between two neighbours lands halfway', () {
    expect(positionAt([1024, 2048], 1, current: 5000), 1536);
  });

  test('a drop at either end steps one gap past the neighbour', () {
    expect(positionAt([1024, 2048], 0, current: 5000), 0);
    expect(positionAt([1024, 2048], 2, current: 5000), 3072);
  });

  test('an item with nothing to order against keeps its position', () {
    expect(positionAt([], 0, current: 5000), 5000);
  });

  test('an index past the end clamps to it', () {
    expect(positionAt([1024], 9, current: 0), 2048);
  });

  group('positionsAfterMove', () {
    // Moves the last item to slot 1, [times] times, as positions only.
    List<double> dragLastToSecond(List<double> list, int times) {
      var current = list;
      for (var i = 0; i < times; i++) {
        final others = current.sublist(0, current.length - 1);
        current = positionsAfterMove(others, 1, current: current.last);
      }
      return current;
    }

    bool strictlyIncreasing(List<double> list) {
      for (var i = 1; i < list.length; i++) {
        if (list[i] <= list[i - 1]) {
          return false;
        }
      }
      return true;
    }

    test('only the moved item changes while the gap has room', () {
      expect(positionsAfterMove([1024, 2048], 1, current: 5000), [
        1024,
        1536,
        2048,
      ]);
    });

    test('an item alone keeps its position', () {
      expect(positionsAfterMove([], 0, current: 5000), [5000]);
    });

    test('an exhausted gap respaces the whole list', () {
      const a = 1.0;
      const b = 1.0 + 2.220446049250313e-16;
      expect(positionsAfterMove([a, b], 1, current: 9), [1024, 2048, 3072]);
    });

    test('neighbours that already collided are pulled apart', () {
      expect(positionsAfterMove([7, 7], 1, current: 9), [1024, 2048, 3072]);
    });

    test('a hundred drops into the same gap keep a strict order', () {
      final result = dragLastToSecond([1024, 2048, 3072], 100);
      expect(strictlyIncreasing(result), isTrue);
    });
  });
}
