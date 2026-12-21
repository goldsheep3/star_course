import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:star_course/data/course.dart';
import 'package:star_course/ui/grid.dart';

Widget card(String location, String teacher, double height) => MaterialApp(
  home: Center(
    child: SizedBox(
      width: 35,
      height: height,
      child: CourseCardText(
        course: Course(
          name: '计算机系统结构',
          location: location,
          teacher: teacher,
          day: 1,
          weeks: [1],
          startSection: 1,
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('教室与教师最多三行，长文本在单节和连堂卡片内均不溢出', (tester) async {
    for (final height in [56.0, 128.0, 200.0]) {
      await tester.pumpWidget(card('综合教学楼三楼301', '张老师、王老师、陈老师', height));
      expect(tester.takeException(), isNull);
      for (final label in ['@综合教学楼三楼301', '张老师、王老师、陈老师']) {
        final text = tester.widget<Text>(find.text(label));
        expect(text.maxLines, 3);
        expect(text.overflow, TextOverflow.ellipsis);
      }
    }
  });
  testWidgets('空字段隐藏，保留教室缩写且不重复添加 @', (tester) async {
    await tester.pumpWidget(card(' ', ' ', 56));
    expect(
      find.descendant(
        of: find.byType(CourseCardText),
        matching: find.byType(Text),
      ),
      findsOneWidget,
    );
    for (final value in ['@A301', '教学楼(A)301']) {
      await tester.pumpWidget(card(value, '', 56));
      expect(find.text('@A301'), findsOneWidget);
    }
  });
}
