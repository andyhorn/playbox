import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/config/dev_flags.dart';
import 'package:playbox/worlds/world_definition.dart';

void main() {
  test('defaults all five rough-draft flags to false', () {
    const flags = DevFlags.fromEnvironment;

    expect(flags.showMoveAndGo, isFalse);
    expect(flags.showColorSort, isFalse);
    expect(flags.showLetterFind, isFalse);
    expect(flags.showNumberFind, isFalse);
    expect(flags.showCountPlay, isFalse);
    expect(flags.hasAnyLetterActivity, isFalse);
    expect(flags.hasAnyNumberActivity, isFalse);
    expect(flags.hasAnyActivitySettings, isFalse);

    expect(flags.isWorldEnabled(WorldId.fireStation), isTrue);
    expect(flags.isWorldEnabled(WorldId.digSite), isTrue);
    expect(flags.isWorldEnabled(WorldId.airplaneSky), isTrue);
    expect(flags.isWorldEnabled(WorldId.shapeSorter), isTrue);
    expect(flags.isWorldEnabled(WorldId.moveAndGo), isFalse);
    expect(flags.isWorldEnabled(WorldId.colorSort), isFalse);

    expect(flags.isActivityEnabled(ActivityId.coloring), isTrue);
    expect(flags.isActivityEnabled(ActivityId.letterFind), isFalse);
    expect(flags.isActivityEnabled(ActivityId.numberFind), isFalse);
    expect(flags.isActivityEnabled(ActivityId.countPlay), isFalse);
  });

  test('allEnabled enables every gated destination and setting group', () {
    const flags = DevFlags.allEnabled;

    for (final id in WorldId.values) {
      expect(flags.isWorldEnabled(id), isTrue);
    }
    for (final id in ActivityId.values) {
      expect(flags.isActivityEnabled(id), isTrue);
    }
    expect(flags.hasAnyLetterActivity, isTrue);
    expect(flags.hasAnyNumberActivity, isTrue);
    expect(flags.hasAnyActivitySettings, isTrue);
  });

  test(
    'enabling each flag only affects its own destination and setting group',
    () {
      const moveOnly = DevFlags(showMoveAndGo: true);
      expect(moveOnly.isWorldEnabled(WorldId.moveAndGo), isTrue);
      expect(moveOnly.isWorldEnabled(WorldId.colorSort), isFalse);
      expect(moveOnly.hasAnyActivitySettings, isFalse);

      const colorSortOnly = DevFlags(showColorSort: true);
      expect(colorSortOnly.isWorldEnabled(WorldId.colorSort), isTrue);
      expect(colorSortOnly.isWorldEnabled(WorldId.moveAndGo), isFalse);

      const letterOnly = DevFlags(showLetterFind: true);
      expect(letterOnly.isActivityEnabled(ActivityId.letterFind), isTrue);
      expect(letterOnly.isActivityEnabled(ActivityId.numberFind), isFalse);
      expect(letterOnly.isActivityEnabled(ActivityId.countPlay), isFalse);
      expect(letterOnly.hasAnyLetterActivity, isTrue);
      expect(letterOnly.hasAnyNumberActivity, isFalse);
      expect(letterOnly.hasAnyActivitySettings, isTrue);

      const numberOnly = DevFlags(showNumberFind: true);
      expect(numberOnly.hasAnyLetterActivity, isFalse);
      expect(numberOnly.hasAnyNumberActivity, isTrue);
      expect(numberOnly.hasAnyActivitySettings, isTrue);

      const countOnly = DevFlags(showCountPlay: true);
      expect(countOnly.isActivityEnabled(ActivityId.countPlay), isTrue);
      expect(countOnly.hasAnyLetterActivity, isFalse);
      expect(countOnly.hasAnyNumberActivity, isTrue);
      expect(countOnly.hasAnyActivitySettings, isTrue);
    },
  );

  test('supports value equality and hashCode', () {
    const a = DevFlags(showLetterFind: true, showCountPlay: true);
    const b = DevFlags(showLetterFind: true, showCountPlay: true);
    const c = DevFlags(showLetterFind: true);

    expect(a, equals(b));
    expect(a.hashCode, equals(b.hashCode));
    expect(a, isNot(equals(c)));
  });
}
