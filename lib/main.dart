import 'dart:math';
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

class CourseGridPage extends StatefulWidget {
  const CourseGridPage({super.key});

  @override
  State<CourseGridPage> createState() => _CourseGridPageState();
}

class _CourseGridPageState extends State<CourseGridPage> {
  static const int sectionCount = 12;  // 默认的行数
  static const int dayCount = 7;  // 列数
  static const double cellHeight = 72;  // Cell 高度
  static const double cardInset = 3;  // Cell 和 Grid 间距
  static const double radius = 6;  // Cell 圆角

  static const List<String> weekDays = [
    '周一', '周二', '周三', '周四', '周五', '周六', '周日',
  ];

  // 临时演示数据：含跨节课程
  static const int totalWeeks = 20;
  int _currentWeek = 13;

  // 演示数据：后续给 Course 加 weeks 字段后按周过滤
  static final List<Course> _allCourses = [
    Course(name: "系统仿真与调试软件应用", location: "西区守正楼(1教)419", teacher: "刘彦忠", 
           day: 1, weeks: [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], startSection: 1, sectionCount: 2),
    Course(name: "数据库原理", location: "西区守正楼(1教)122", teacher: "马卉宇", 
           day: 1, weeks: [5,6,7,8,9,10,11,12,13,14,15,16], startSection: 3, sectionCount: 2),
    Course(name: "软件工程", location: "西区守正楼(1教)419", teacher: "杜鹃",
           day: 1, weeks: [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], startSection: 5, sectionCount: 2),
    Course(name: "程序设计基础", location: "西区守正楼(1教)419", teacher: "王崇",
           day: 1, weeks: [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], startSection: 7, sectionCount: 2),
    Course(name: "程序设计基础", location: "西区守正楼(1教)419", teacher: "王崇",
           day: 2, weeks: [1,2,3,4], startSection: 3, sectionCount: 2),
    Course(name: "中国近现代史纲要", location: "西区守正楼(1教)523", teacher: "姜玲玲",
           day: 2, weeks: [5,6,7,8,9,10,11], startSection: 3, sectionCount: 2),
    Course(name: "离散数学", location: "西区守正楼(1教)422", teacher: "韩金库",
           day: 2, weeks: [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], startSection: 5, sectionCount: 2),
    Course(name: "数据结构与算法", location: "西区守正楼(1教)420", teacher: "黄德海",
           day: 2, weeks: [1,2,3,4,5,6,7,8], startSection: 7, sectionCount: 2),
    Course(name: "数据结构与算法", location: "西二区博才楼(6教)427", teacher: "黄德海",
           day: 2, weeks: [13,14,15,16], startSection: 9, sectionCount: 2),
    Course(name: "数据结构与算法", location: "西区守正楼(1教)419", teacher: "黄德海",
           day: 3, weeks: [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], startSection: 1, sectionCount: 2),
    Course(name: "Java程序设计", location: "西区守正楼(1教)420", teacher: "王军",
           day: 3, weeks: [1,2,3,4], startSection: 3, sectionCount: 2),
    Course(name: "数据库原理", location: "西区守正楼(1教)420", teacher: "马卉宇",
           day: 3, weeks: [5,6,7,8,9,10,11,12], startSection: 3, sectionCount: 2),
    Course(name: "数据库原理", location: "西二区博才楼(6教)608", teacher: "马卉宇",
           day: 3, weeks: [13,14,15,16,17], startSection: 3, sectionCount: 2),
    Course(name: "程序设计基础综合课程设计", location: "", teacher: "王崇",
           day: 3, weeks: [17,18], startSection: 7, sectionCount: 1),
    Course(name: "Linux系统及应用", location: "西区守正楼(1教)419", teacher: "姜翠霞",
           day: 4, weeks: [1,2,3,4,5,6,7,8,9,10,11,12], startSection: 1, sectionCount: 2),
    Course(name: "Linux系统及应用", location: "西二区博才楼(6教)427", teacher: "姜翠霞",
           day: 4, weeks: [13,14,15,16], startSection: 1, sectionCount: 2),
    Course(name: "专业英语", location: "西区守正楼(1教)414", teacher: "杜鹃",
           day: 4, weeks: [1,2,3,4,5,6,7,8,9,10,11,12], startSection: 3, sectionCount: 2),
    Course(name: "Java程序设计", location: "西区守正楼(1教)420", teacher: "王军",
           day: 4, weeks: [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], startSection: 5, sectionCount: 2),
    Course(name: "中国近现代史纲要", location: "西区守正楼(1教)414", teacher: "姜玲玲",
           day: 4, weeks: [4,5,6,7,8,9,10,11,12,13,14,15,16], startSection: 7, sectionCount: 2),
    Course(name: "大学生创新创业导论", location: "西区守正楼(1教)J203", teacher: "程伟东",
           day: 5, weeks: [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16], startSection: 5, sectionCount: 2),
    Course(name: "程序设计基础", location: "西二区博才楼(6教)427", teacher: "王崇",
           day: 5, weeks: [5,6,7,8,9,10,11,12,13,14,15,16], startSection: 7, sectionCount: 2),
    Course(name: "Java程序设计", location: "西二区博才楼(6教)427", teacher: "王军",
           day: 6, weeks: [9,10,11,12,13,14,15,16], startSection: 5, sectionCount: 2),
  ];

  void _changeWeek(int delta) {
    final next = _currentWeek + delta;
    if (next < 1 || next > totalWeeks) return;
    setState(() => _currentWeek = next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            '星课程·第$_currentWeek周',
            // key 随周次变化，AnimatedSwitcher 才识别为换了 child 并播放过渡
            key: ValueKey(_currentWeek),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: _currentWeek > 1 ? () => _changeWeek(-1) : null,
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _currentWeek < totalWeeks ? () => _changeWeek(1) : null,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 几何推导：节次列宽 = 格子宽的一半，表头高 = 格子高的一半
            final double cellW = constraints.maxWidth / (dayCount + 0.5);
            final double gutterW = cellW / 2;
            const double headerH = cellHeight / 2;
            
            return Column(
              children: [
                // 固定表头
                SizedBox(
                  height: headerH,
                  child: _WeekHeader(
                    cellW: cellW,
                    gutterW: gutterW,
                    weekDays: weekDays
                  )
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: _GridBody(
                      courses: _allCourses.where((c) => c.weeks.contains(_currentWeek)).toList(),
                      cellW: cellW,
                      gutterW: gutterW
                    )
                  )
                )
              ]
            );

          },
        ),
      ),
    );
  }
}

/// 固定表头：左侧留出节次列宽的空位，保证与下方列对齐
class _WeekHeader extends StatelessWidget {
  final double cellW;
  final double gutterW;
  final List<String> weekDays;

  const _WeekHeader({
    required this.cellW,
    required this.gutterW,
    required this.weekDays,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: gutterW),
        ...weekDays.map(
          (day) => SizedBox(
            width: cellW,
            child: Center(
              child: Text(day, style: Theme.of(context).textTheme.labelMedium),
            ),
          ),
        ),
      ],
    );
  }
}

/// 滚动主体：网格线 + 节次编号 + 课程卡片
class _GridBody extends StatelessWidget {
  final List<Course> courses;
  final double cellW;
  final double gutterW;

  const _GridBody({
    required this.courses,
    required this.cellW,
    required this.gutterW,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final colors = [
      colorScheme.primaryContainer,
      colorScheme.secondaryContainer,
      colorScheme.tertiaryContainer,
      colorScheme.errorContainer,
    ];
    final double totalH = _CourseGridPageState.sectionCount * _CourseGridPageState.cellHeight;

    return SizedBox(
      height: totalH,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _GridPainter(
                courses: courses,
                dayCount: _CourseGridPageState.dayCount,
                sectionCount: _CourseGridPageState.sectionCount,
                cellW: cellW,
                cellH: _CourseGridPageState.cellHeight,
                gutterW: gutterW,
                headerH: 0, // 表头已移出，网格从 y=0 开始
                lineColor: colorScheme.outlineVariant,
              ),
            ),
          ),
          // 节次编号：top 不再偏移 headerH
          ...List.generate(_CourseGridPageState.sectionCount, (s) {
            return Positioned(
              left: 0,
              top: s * _CourseGridPageState.cellHeight,
              width: gutterW,
              height: _CourseGridPageState.cellHeight,
              child: Center(
                child: Text(
                  '${s + 1}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            );
          }),
          // 课程卡片：同样去掉 headerH 偏移
          ...courses.map((course) {
            final rect = Rect.fromLTWH(
              gutterW + course.colIndex * cellW,
              course.rowIndex * _CourseGridPageState.cellHeight,
              cellW,
              course.sectionCount * _CourseGridPageState.cellHeight,
            ).deflate(_CourseGridPageState.cardInset);

            final bg = colors[course.name.hashCode % colors.length];

            return Positioned.fromRect(
              rect: rect,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius:
                      BorderRadius.circular(_CourseGridPageState.radius),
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
                      course.location,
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
  }
}

// 课程数据模型
class Course {
  final String cid;         // 课程唯一标识符
  final String name;        // 课程名
  final String teacher;     // 任课教师
  final String location;    // 课程所在教室
  final int day;            // 课程列，1-7对应 MON~SUN
  final List<int> weeks;    // 课程周次列表，1开始
  final int startSection;   // 起始节次，1开始
  final int sectionCount;   // 持续节数，默认为1

  Course({
    required this.name,
    required this.location,
    required this.teacher,
    required this.day,
    required this.weeks,
    required this.startSection,
    this.sectionCount = 1,
    String? cid,
  }) : cid = cid ?? _generateCid();

  int get colIndex => day - 1;  // 课程所在列索引，0开始
  int get rowIndex => startSection - 1;  // 课程所在行索引，0开始
  int get endSection => startSection + sectionCount - 1;  // 课程结束节次，1开始

  static String _generateCid() {
    final random = Random();
    return List.generate(6, (_) => random.nextInt(16).toRadixString(16)).join();
  }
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
      if (c.colIndex == day &&
          boundary > c.startSection &&
          boundary < c.rowIndex + c.sectionCount) {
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

    // 横线
    for (int b = 0; b <= sectionCount; b++) {
      final y = gridTop + b * cellH;
      for (int d = 0; d < dayCount; d++) {
        // 跳过被课程覆盖的横线段
        if (_hLineBlocked(d, b)) { continue; }
        final x1 = gutterW + d * cellW;
        canvas.drawLine(Offset(x1, y), Offset(x1 + cellW, y), paint);
      }
    }

    // 竖线
    for (int i = 0; i <= dayCount; i++) {
      final x = gutterW + i * cellW;
      canvas.drawLine(Offset(x, gridTop), Offset(x, gridBottom), paint);
    }

    // 网格顶边线
    canvas.drawLine(Offset(gutterW, gridTop), Offset(gridRight, gridTop), paint);
    // 节次列右边界
    canvas.drawLine(Offset(gutterW, 0), Offset(gutterW, gridBottom), paint);
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      oldDelegate.courses != courses ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.cellW != cellW;
}
