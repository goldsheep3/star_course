import 'package:flutter_test/flutter_test.dart';
import 'package:star_course/ui/periods_editor.dart';

PeriodDraft period(int start, int end, [String section = 'morning']) =>
    PeriodDraft(
      originIdx: null,
      section: section,
      startMin: start,
      endMin: end,
    );

void main() {
  test('允许首尾相接和课间休息', () {
    expect(
      validatePeriodTimes([
        period(480, 525),
        period(525, 570),
        period(580, 625),
      ]),
      isNull,
    );
  });

  test('跨时段重叠一分钟也提示实际节次和时间', () {
    final error = validatePeriodTimes([
      period(480, 525),
      period(690, 735),
      period(734, 780, 'afternoon'),
    ]);
    expect(error, contains('第2节（11:30–12:15）'));
    expect(error, contains('第3节（12:14–13:00）'));
    expect(error, contains('时间重叠'));
  });

  test('拦截包含、完全相同和倒序的节次', () {
    final first = period(480, 525);
    for (final next in [period(490, 515), period(470, 530), period(480, 525)]) {
      expect(validatePeriodTimes([first, next]), contains('时间重叠'));
    }
    expect(validatePeriodTimes([first, period(400, 440)]), contains('顺序颠倒'));
  });

  test('拦截零时长、负时长和顺延到次日的时间', () {
    for (final invalid in [
      period(480, 480),
      period(480, 470),
      period(1410, 1455),
    ]) {
      expect(validatePeriodTimes([invalid]), isNotNull);
    }
  });
}
