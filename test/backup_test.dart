import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:star_course/data/backup.dart';
import 'package:star_course/data/db.dart';

const first = {'index': 1, 'start': '11:15', 'end': '12:00'};
const second = {
  'index': 2,
  'start': '12:00',
  'end': '12:45',
  'section': 'afternoon',
};
const course = {
  'name': '数学',
  'day': 1,
  'start_section': 1,
  'weeks': [1],
};
const slot = {
  'day': 2,
  'periods': [2],
  'weeks': [1],
};

ParsedBackup read({
  List periods = const [first, second],
  List courses = const [],
}) => parseBackup(
  jsonEncode({
    'calendar': {'first_monday': '2026-08-31', 'week_count': 20},
    'periods': periods,
    'courses': courses,
  }),
);

void main() {
  test('按节次编号排序，允许首尾相接', () {
    expect(read(periods: [second, first]).periods.first.idx, 1);
  });
  test('跨时段重叠时指出冲突节次', () {
    expect(
      () => read(
        periods: [
          first,
          {...second, 'start': '11:59'},
        ],
      ),
      throwsA(
        isA<BackupException>().having(
          (e) => e.message,
          'message',
          allOf(contains('第1节'), contains('第2节'), contains('时间重叠')),
        ),
      ),
    );
  });
  test('拒绝重复、缺号、格式错误、倒序和跨天', () {
    for (final change in [
      {'index': 1},
      {'index': 3},
      {'index': 2.5},
      {'start': 'bad'},
      {'start': '08:00', 'end': '08:45'},
      {'end': '00:30'},
      {'end': '24:00'},
    ]) {
      expect(
        () => read(
          periods: [
            first,
            {...second, ...change},
          ],
        ),
        throwsA(isA<BackupException>()),
      );
    }
  });
  test('两种格式与重复导入均按同名分色，空白和 null 等同于未填', () {
    final expected = read(courses: [course]).courses.single.color;
    final data = read(
      courses: [
        {...course, 'color': '  '},
        {...course, 'color': null},
        {
          'name': ' 数学 ',
          'sessions': [slot],
        },
      ],
    );
    expect(kCourseColors, contains(expected));
    expect(data.courses.map((c) => c.color), everyElement(expected));
    final colors = read(
      courses: [
        for (var i = 0; i < 20; i++) {...course, 'name': '课程$i'},
      ],
    ).courses.map((c) => c.color).toSet();
    expect(colors.length, greaterThan(1));
    expect(kCourseColors.toSet().containsAll(colors), isTrue);
  });
  test('保留显式颜色，场次优先，空场次颜色继承课程色', () {
    final data = read(
      courses: [
        {...course, 'color': '#112233'},
        {
          'name': '英语',
          'color': '445566',
          'sessions': [
            slot,
            {...slot, 'color': ''},
            {...slot, 'color': '#FF778899'},
          ],
        },
      ],
    );
    expect(data.courses.map((c) => c.color), [
      0xff112233,
      0xff445566,
      0xff445566,
      0xff778899,
    ]);
  });
}
