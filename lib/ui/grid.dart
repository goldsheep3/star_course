import 'package:material_ui/material_ui.dart';
import '../data/config.dart';
import '../data/db.dart';
import '../data/course.dart';
import '../data/store.dart';
import 'editor.dart';


class CourseGridPage extends StatefulWidget {
  const CourseGridPage({super.key});

  @override
  State<CourseGridPage> createState() => _CourseGridPageState();
}

class _CourseGridPageState extends State<CourseGridPage> {
  int _currentWeek = ScheduleConfig.todayWeek;
  bool _editMode = false;

  List<Course> _courses = const [];
  bool _loading = true;

  // 作息来自全局 periodStore（改作息后自动刷新），不再本地缓存

  void _onPeriodsChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _init() async {
    await periodStore.init(); // 建库 seed + 载入作息
    await _refresh();
  }

  @override
  void initState() {
    super.initState();
    periodStore.addListener(_onPeriodsChanged);
    dataVersion.addListener(_onDataChanged); // 跨页课程变更（如重置/清除）后刷新课表
    _init();
  }

  @override
  void dispose() {
    periodStore.removeListener(_onPeriodsChanged);
    dataVersion.removeListener(_onDataChanged);
    super.dispose();
  }

  // 数据变更后刷新：清除若使总周数变小、当前周越界，则回到第一周。
  void _onDataChanged() {
    if (_currentWeek > ScheduleConfig.totalWeeks) _currentWeek = 1;
    _refresh();
  }

  // 刷新课程表：按当前周次查询课程列表
  Future<void> _refresh() async {
    final list = await db.coursesForWeek(_currentWeek);
    if (!mounted) return;
    setState(() {
      _courses = list;
      _loading = false;
    });
  }

  // 课程卡片点击
  void _onCardTap(Course c) {
    if (_editMode) {
      _openEditor(c, existingId: int.tryParse(c.cid));
    } else {
      _showCourseDetail(c);
    }
  }

  // 空白格点击
  void _onEmptyTap(int day, int startSection) {
    if (!_editMode) return;
    final draft = Course(
      name: '', teacher: '', location: '',
      day: day, startSection: startSection,
      sectionCount: ScheduleConfig.defaultAddSectionCount,
      weeks: [_currentWeek],
    );
    _openEditor(draft, existingId: null);
  }

  // 编辑页
  Future<void> _openEditor(Course draft, {int? existingId}) async {
    final maxSections = periodStore.count - draft.startSection + 1;
    final r = await Navigator.push<CourseEditResult>(
      context,
      MaterialPageRoute(
        builder: (_) => CourseEditor(
          draft: draft,
          existingId: existingId,
          sectionCountMax: maxSections,
          findConflicts: (c) =>
            db.findConflicts(c, excludeId: existingId)
        ),
      ),
    );
    if (r == null) return; // 用户直接返回 = 取消，不落库
    if (r.deleted) {
      if (existingId != null) await db.deleteCourse(existingId);
    } else if (existingId == null) {
      await db.insertCourse(r.course);
    } else {
      await db.updateCourse(existingId, r.course);
    }
    _refresh();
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
                value: '${ScheduleConfig.weekDays[course.colIndex]} '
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
    if (next < 1 || next > ScheduleConfig.totalWeeks) return;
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
            _editMode
            ? '编辑中 · 第$_currentWeek周'
            : '第$_currentWeek周',
            // key 随周次与编辑态变化，AnimatedSwitcher 才识别为换了 child 并播放过渡
            key: ValueKey('$_currentWeek-$_editMode'),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.today_outlined),
            tooltip: '回到本周',
            onPressed: _currentWeek != ScheduleConfig.todayWeek
                ? () => setState(() => _currentWeek = ScheduleConfig.todayWeek)
                : null,
          ),
          IconButton(
            icon: Icon(_editMode ? Icons.done : Icons.edit_outlined),
            tooltip: _editMode ? '完成' : '编辑',
            onPressed: () => setState(() => _editMode = !_editMode),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: _currentWeek > 1 ? () => _changeWeek(-1) : null,
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _currentWeek < ScheduleConfig.totalWeeks ? () => _changeWeek(1) : null,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 几何推导：节次列宽 = 格子宽的一半，表头高 = 格子高的一半
            final double cellW = constraints.maxWidth / (ScheduleConfig.dayCount + 0.5);
            final double gutterW = cellW / 2;
            const double headerH = ScheduleConfig.cellHeight / 2;
            
            return Column(
              children: [
                // 固定表头
                SizedBox(
                  height: headerH,
                  child: _WeekHeader(
                    cellW: cellW,
                    gutterW: gutterW,
                    weekDays: ScheduleConfig.weekDays,
                    week: _currentWeek,
                  )
                ),
                Expanded(
                  child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                      child: _GridBody(
                        courses: _courses,
                        periods: periodStore.periods,
                        cellW: cellW,
                        gutterW: gutterW,
                        isCurrentWeek: _currentWeek == ScheduleConfig.todayWeek,
                        onTapCourse: _onCardTap,
                        onTapEmptyCell: _onEmptyTap,
                        editing: _editMode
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
  final int week;

  const _WeekHeader({
    required this.cellW,
    required this.gutterW,
    required this.weekDays,
    required this.week,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final today = DateTime.now();
    final dateStyle = theme.textTheme.labelSmall
        ?.copyWith(fontSize: 10, color: cs.onSurfaceVariant);

    return Row(
      children: [
        SizedBox(width: gutterW),
        ...List.generate(weekDays.length, (i) {
          // 该列对应的真实日期：学期起始 + (周次-1)*7 + 列偏移
          final d = ScheduleConfig.semesterStart
              .add(Duration(days: (week - 1) * 7 + i));
          final isToday = d.year == today.year &&
              d.month == today.month && d.day == today.day;
          return SizedBox(
            width: cellW,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(weekDays[i], style: theme.textTheme.labelMedium
                    ?.copyWith(color: isToday ? cs.primary : null)),
                Text('${d.month}/${d.day}', style: dateStyle
                    ?.copyWith(color: isToday ? cs.primary : null)),
              ],
            ),
          );
        }),
      ],
    );
  }
}

/// 滚动主体：网格线 + 节次编号 + 课程卡片
class _GridBody extends StatelessWidget {
  final List<Course> courses;
  final List<PeriodRow> periods;  // cache
  final double cellW;
  final double gutterW;
  final bool isCurrentWeek;
  final void Function(Course) onTapCourse;
  final void Function(int day, int startSection) onTapEmptyCell;
  final bool editing;  // 编辑模式

  const _GridBody({
    required this.courses,
    required this.periods,
    required this.cellW,
    required this.gutterW,
    required this.isCurrentWeek,
    required this.onTapCourse,
    required this.onTapEmptyCell,
    required this.editing
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final double totalH = periods.length * ScheduleConfig.cellHeight;

    return SizedBox(
      height: totalH,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _GridPainter(
                courses: courses,
                dayCount: ScheduleConfig.dayCount,
                sectionCount: periods.length,
                cellW: cellW,
                cellH: ScheduleConfig.cellHeight,
                gutterW: gutterW,
                headerH: 0,
                lineColor: colorScheme.outlineVariant,
                todayCol: isCurrentWeek
                    ? DateTime.now().weekday - 1
                    : null,
                todayColor: colorScheme.primary.withValues(alpha: 0.12),
              ),
            ),
          ),
          // 编辑模式填充层
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !editing,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  final col = ((d.localPosition.dx - gutterW) / cellW).floor();
                  final row =
                      (d.localPosition.dy / ScheduleConfig.cellHeight).floor();
                  if (col < 0 || col >= ScheduleConfig.dayCount) return;
                  if (row < 0 || row >= periods.length) return;

                  // 对课程卡片边缘空白格进行课程匹配
                  final hit = _courseAt(col, row);
                  if (hit != null) {
                    onTapCourse(hit);
                    return;
                  }
                  onTapEmptyCell(col + 1, row + 1);
                },
                child: const SizedBox.expand(),
              ),
            ),
          ),
          // 节次编号
          ...List.generate(periods.length, (s) {
            final p = periods[s];
            final sub = Theme.of(context).textTheme.labelSmall
                ?.copyWith(fontSize: 9, color: Theme.of(context).colorScheme.onSurfaceVariant);
            final tiny = Theme.of(context).textTheme.labelSmall
                ?.copyWith(fontSize: 7.5, color: Theme.of(context).colorScheme.onSurfaceVariant);
            return Positioned(
              left: 0,
              top: s * ScheduleConfig.cellHeight,
              width: gutterW,
              height: ScheduleConfig.cellHeight,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${s + 1}', style: sub),  // 1
                    Text(p.startT, style: tiny), // 8:00
                    Text(p.endT, style: tiny), // 8:45
                  ],
                ),
              ),
            );
          }),
          // 课程卡片
          ...courses.map((course) {
            final rect = Rect.fromLTWH(
              gutterW + course.colIndex * cellW,
              course.rowIndex * ScheduleConfig.cellHeight,
              cellW,
              course.sectionCount * ScheduleConfig.cellHeight,
            ).deflate(ScheduleConfig.cardInset);

            final bg = Color(course.color);


            return Positioned.fromRect(
              rect: rect,
              child: Material(
                color: bg,
                borderRadius: BorderRadius.circular(ScheduleConfig.radius),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onTapCourse(course),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: CourseCardText(course: course),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Course? _courseAt(int col, int row) {
    for (final c in courses) {
      if (c.colIndex == col &&
          row >= c.rowIndex &&
          row < c.rowIndex + c.sectionCount) {
        return c;
      }
    }
    return null;
  }
}


class _GridPainter extends CustomPainter {
  final List<Course> courses;
  final int dayCount;
  final int sectionCount;
  final double cellW, cellH, gutterW, headerH;
  final Color lineColor;
  final int? todayCol;  // 0~6
  final Color? todayColor;

  _GridPainter({
    required this.courses,
    required this.dayCount,
    required this.sectionCount,
    required this.cellW,
    required this.cellH,
    required this.gutterW,
    required this.headerH,
    required this.lineColor,
    required this.todayCol,
    required this.todayColor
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
    final gridTop = headerH;
    final gridBottom = headerH + sectionCount * cellH;
    final gridRight = gutterW + dayCount * cellW;

    if (todayCol != null && todayColor != null) {
      canvas.drawRect(
        Rect.fromLTWH(gutterW + todayCol! * cellW, gridTop, cellW,
            sectionCount * cellH),
        Paint()..color = todayColor!,
      );
    }
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.5; // 高 dpi 屏上约 1 物理像素的细线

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
      oldDelegate.todayCol != todayCol ||
      oldDelegate.courses != courses ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.cellW != cellW ||
      oldDelegate.todayCol != todayCol;
}

class CourseCardText extends StatelessWidget {
  const CourseCardText({super.key, required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final location = _shortLocation(course.location.trim()).trim();
    final teacher = course.teacher.trim();
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: const Color(ScheduleConfig.cardInk),
      height: 1.2,
    );

    Widget field(String value, {bool bold = false}) => Flexible(
      child: Text(
        value,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: bold ? style?.copyWith(fontWeight: FontWeight.w700) : style,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        field(course.name, bold: true),
        if (location.isNotEmpty) ...[
          const SizedBox(height: 2),
          field(location.startsWith('@') ? location : '@$location'),
        ],
        if (teacher.isNotEmpty) ...[
          const SizedBox(height: 2),
          field(teacher),
        ],
      ],
    );
  }
}

String _shortLocation(String location) {
  final m = RegExp(r'\((.+?)\)(\d+)$').firstMatch(location);
  return m != null ? '${m.group(1)}${m.group(2)}' : location;
}

String _formatWeeks(List<int> weeks) {
  if (weeks.isEmpty) return '—';
  final s = weeks.toSet().toList()..sort();

  final parts = <String>[];
  int i = 0;
  while (i < s.length) {
    if (i + 1 >= s.length) {
      parts.add('${s[i]}周');
      break;
    }

    final gap = s[i + 1] - s[i];
    if (gap == 1 || gap == 2) {
      int j = i + 2;
      while (j < s.length && s[j] - s[j - 1] == gap) {
        j++;
      }
      final end = j - 1;
      if (gap == 1) {
        parts.add('${s[i]}-${s[end]}周');
      } else {
        final label = s[i].isOdd ? '单周' : '双周';
        parts.add('${s[i]}-${s[end]}$label');
      }
      i = j;
    } else {
      parts.add('${s[i]}周');
      i++;
    }
  }
  return parts.join('，');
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
