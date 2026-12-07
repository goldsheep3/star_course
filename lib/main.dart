import 'package:material_ui/material_ui.dart';
import 'data/db.dart';
import 'data/course.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

  final AppDatabase _db = AppDatabase();
  List<Course> _courses = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _db.close();
    super.dispose();
  }

  // 刷新课程表：按当前周次查询课程列表
  Future<void> _refresh() async {
    final list = await _db.coursesForWeek(_currentWeek);
    if (!mounted) return;
    setState(() {
      _courses = list;
      _loading = false;
    });
  }

  void _showCourseDetail(Course course) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(course.name,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              _DetailRow(icon: Icons.person_outline, label: '教师', value: course.teacher),
              _DetailRow(
                icon: Icons.room_outlined,
                label: '地点',
                value: course.location.isEmpty ? '待定' : course.location,
              ),
              _DetailRow(
                icon: Icons.schedule,
                label: '时间',
                value: '${weekDays[course.colIndex]} '
                    '第 ${course.startSection}-${course.endSection} 节',
              ),
              _DetailRow(
                icon: Icons.event_repeat,
                label: '周次',
                value: _formatWeeks(course.weeks),
              ),
            ],
          ),
        );
      },
    );
  }

  void _changeWeek(int delta) {
    final next = _currentWeek + delta;
    if (next < 1 || next > totalWeeks) return;
    setState(() => _currentWeek = next);
    _refresh();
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
                  child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                      child: _GridBody(
                        courses: _courses,
                        cellW: cellW,
                        gutterW: gutterW,
                        onTapCourse: _showCourseDetail
                      ),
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
  final void Function(Course) onTapCourse;

  const _GridBody({
    required this.courses,
    required this.cellW,
    required this.gutterW,
    required this.onTapCourse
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
              child: Material(
                color: bg,
                borderRadius: BorderRadius.circular(_CourseGridPageState.radius),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onTapCourse(course),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 能够避免小课程卡的溢出问题
                        Flexible(
                          child: Text(
                            course.name,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(fontWeight: FontWeight.w700)
                          )
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _shortLocation(course.location),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                        )
                      ]
                    )
                  )
                )
              )
            );
          }),
        ],
      ),
    );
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
          boundary > c.rowIndex &&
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

String _shortLocation(String location) {
  final m = RegExp(r'\((.+?)\)(\d+)$').firstMatch(location);
  return m != null ? '${m.group(1)}${m.group(2)}' : location;
}

String _formatWeeks(List<int> weeks) {
  if (weeks.isEmpty) return '—';
  final s = [...weeks]..sort();  // 复制后排序
  final parts = <String>[];
  int start = s.first, prev = s.first;
  for (final w in s.skip(1)) {
    if (w == prev + 1) { prev = w; continue; }
    parts.add(start == prev ? '$start' : '$start-$prev');
    start = prev = w;
  }
  parts.add(start == prev ? '$start' : '$start-$prev');
  return '第 ${parts.join(', ')} 周';
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: cs.primary),
          const SizedBox(width: 12),
          SizedBox(
            width: 40,
            child: Text(label,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: cs.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
