import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "星课程·课程表",
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark
        ),
      ),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
      home: const CourseGridPage()
    );
  }
}

class CourseGridPage extends StatelessWidget {
  const CourseGridPage({super.key});

  static const int sectionCount = 12;  // 默认的行数
  static const int dayCount = 7;  // 列数
  static const double cellHeight = 72;  // Cell 高度
  static const double cardInset = 3;  // Cell 和 Grid 间距
  static const double radius = 6;  // Cell 圆角

  static const List<String> weekDays = [
    '周一', '周二', '周三', '周四', '周五', '周六', '周日',
  ];

  // 临时演示数据：含跨节课程
  static const List<Course> demoCourses = [
    Course(name: '高等数学', room: 'A101', day: 0, startSection: 0, sectionCount: 2, colorIndex: 0),
    Course(name: '大学英语', room: 'B203', day: 1, startSection: 2, colorIndex: 1),
    Course(name: '数据结构', room: 'C305', day: 2, startSection: 4, sectionCount: 3, colorIndex: 2),
    Course(name: '体育', room: '操场', day: 4, startSection: 6, sectionCount: 2, colorIndex: 3),
    Course(name: '操作系统', room: 'A402', day: 3, startSection: 8, sectionCount: 2, colorIndex: 0),
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('星课程·课程表')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 几何推导：节次列宽 = 格子宽的一半，表头高 = 格子高的一半
            final double cellW = constraints.maxWidth / (dayCount + 0.5);
            final double gutterW = cellW / 2;
            const double headerH = cellHeight / 2;
            final double totalH = headerH + sectionCount * cellHeight;

            return SizedBox(
              width: constraints.maxWidth,
              height: totalH,
              child: Stack(
                children: [
                  // 底层：整张网格线
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _GridPainter(
                        courses: demoCourses,
                        dayCount: dayCount,
                        sectionCount: sectionCount,
                        cellW: cellW,
                        cellH: cellHeight,
                        gutterW: gutterW,
                        headerH: headerH,
                        lineColor: colorScheme.outlineVariant,
                      ),
                    ),
                  ),

                  // 表头
                  ...List.generate(dayCount, (d) {
                    return Positioned(
                      left: gutterW + d * cellW,
                      top: 0,
                      width: cellW,
                      height: headerH,
                      child: Center(
                        child: Text(
                          weekDays[d],
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                    );
                  }),

                  // 左侧节次编号
                  ...List.generate(sectionCount, (s) {
                    return Positioned(
                      left: 0,
                      top: headerH + s * cellHeight,
                      width: gutterW,
                      height: cellHeight,
                      child: Center(
                        child: Text(
                          '${s + 1}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    );
                  }),

                  // 课程卡片：跨节课程自然成为长圆角块
                  ...demoCourses.map((course) {
                    final rect = Rect.fromLTWH(
                      gutterW + course.day * cellW,
                      headerH + course.startSection * cellHeight,
                      cellW,
                      course.sectionCount * cellHeight,
                    ).deflate(cardInset);

                    final colors = _courseColors(colorScheme);
                    final bg = colors[course.colorIndex % colors.length];

                    return Positioned.fromRect(
                      rect: rect,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(radius),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              course.name,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const Spacer(),
                            Text(
                              course.room,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 课程配色
  List<Color> _courseColors(ColorScheme cs) => [
        cs.primaryContainer,
        cs.secondaryContainer,
        cs.tertiaryContainer,
        cs.errorContainer,
      ];
}

// 课程数据模型
class Course {
  final String name;  // 课程名
  final String room;  // 课程所在教室
  final int day;  // 课程列，0-6对应 MON~SUN  // 这里能不能改成 0-6对应SUN~SAT？然后考虑支持SUN/MON 可选作为第一天，但这个不在课设里面做
  final int startSection;  // 起始节次，0开始
  final int sectionCount;  // 持续节数，默认为1
  final int colorIndex;  // 配色索引

  const Course({
    required this.name,
    required this.room,
    required this.day,
    required this.startSection,
    this.sectionCount = 1,
    this.colorIndex = 0,
  });
}

class _GridPainter extends CustomPainter {
  final List<Course> courses;
  final int dayCount;
  final int sectionCount;
  final double cellW, cellH, gutterW, headerH;
  final Color lineColor;

  _GridPainter({
    required this.courses,
    required this.dayCount,
    required this.sectionCount,
    required this.cellW,
    required this.cellH,
    required this.gutterW,
    required this.headerH,
    required this.lineColor,
  });

  /// 第 b 条横边界（第 b-1 节与第 b 节之间）是否落在某天某课程内部
  bool _hLineBlocked(int day, int boundary) {
    for (final c in courses) {
      if (c.day == day &&
          boundary > c.startSection &&
          boundary < c.startSection + c.sectionCount) {
        return true;
      }
    }
    return false;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.5; // 高 dpi 屏上约 1 物理像素的细线

    final gridTop = headerH;
    final gridBottom = headerH + sectionCount * cellH;
    final gridRight = gutterW + dayCount * cellW;

    // 横线：按天分段，仅被跨节课程内部覆盖的段跳过；
    // 课程顶边、底边所在的横线保留，保证卡片贴着封闭单元格
    for (int b = 0; b <= sectionCount; b++) {
      final y = gridTop + b * cellH;
      for (int d = 0; d < dayCount; d++) {
        if (_hLineBlocked(d, b)) { continue; }
        final x1 = gutterW + d * cellW;
        canvas.drawLine(Offset(x1, y), Offset(x1 + cellW, y), paint);
      }
    }

    // 竖线：全部完整绘制，不做任何断开
    for (int i = 0; i <= dayCount; i++) {
      final x = gutterW + i * cellW;
      canvas.drawLine(Offset(x, gridTop), Offset(x, gridBottom), paint);
    }

    // 表头底线与节次列右边界
    canvas.drawLine(Offset(0, gridTop), Offset(gridRight, gridTop), paint);
    canvas.drawLine(Offset(gutterW, 0), Offset(gutterW, gridBottom), paint);
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      oldDelegate.courses != courses ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.cellW != cellW;
}
