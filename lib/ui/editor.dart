import 'package:material_ui/material_ui.dart';
import '../data/config.dart';
import '../data/course.dart';

/// 编辑/新增共用的课程表单。
/// day、startSection 由进入时的格子决定，页内只读。
/// 结果通过 Navigator.pop 回吐给调用方，由调用方决定 insert/update/delete。
class CourseEditor extends StatefulWidget {
  final Course draft;   // 已含 day / startSection（新增时是草稿，编辑时是库里的课）
  final int? existingId; // null → 新增；非空 → 编辑
  final int sectionCountMax; // 用于「节数」上限 = sectionCount - startSection + 1
  final Future<List<Course>> Function(Course)? findConflicts;  // 冲突校验

  const CourseEditor({
    super.key,
    required this.draft,
    required this.existingId,
    required this.sectionCountMax,
    required this.findConflicts,
  });

  @override
  State<CourseEditor> createState() => _CourseEditorState();
}

class _CourseEditorState extends State<CourseEditor> {
  late final TextEditingController _name =
      TextEditingController(text: widget.draft.name);
  late final TextEditingController _teacher =
      TextEditingController(text: widget.draft.teacher);
  late final TextEditingController _location =
      TextEditingController(text: widget.draft.location);

  late int _sectionCount = widget.draft.sectionCount;
  late int _weekFrom = widget.draft.weeks.isEmpty ? 1 : widget.draft.weeks.reduce((a, b) => a < b ? a : b);
  late int _weekTo = widget.draft.weeks.isEmpty ? 1 : widget.draft.weeks.reduce((a, b) => a > b ? a : b);

  @override
  void dispose() {
    _name.dispose();
    _teacher.dispose();
    _location.dispose();
    super.dispose();
  }

  bool get _isEdit => widget.existingId != null;

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('课程名不能为空')));
      return;
    }
    final from = _weekFrom, to = _weekTo > _weekFrom ? _weekTo : _weekFrom;
    final result = widget.draft.copyWith(
      name: name, teacher: _teacher.text.trim(), location: _location.text.trim(),
      sectionCount: _sectionCount,
      weeks: List.generate(to - from + 1, (i) => from + i),
    );

    // 冲突判定：命中则提示并留在本页，让用户改周次/节数/时间
    final conflicts = await widget.findConflicts?.call(result) ?? const [];
    if (!mounted) return;
    if (conflicts.isNotEmpty) {
      await _showConflictDialog(conflicts, result);
      return; // 不 pop，用户可继续调整
    }
    Navigator.pop(context, CourseEditResult(course: result, deleted: false));
  }

  Future<void> _showConflictDialog(List<Course> conflicts, Course mine) async {
    final lines = conflicts.map((c) {
      final wk = c.conflictWeeksWith(mine);
      final wkText = wk.isEmpty ? '' : '（撞在第 ${[...wk]..sort()} 周）';
      return '· ${c.name} 第 ${c.startSection}-${c.endSection} 节$wkText';
    }).join('\n');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('时间冲突'),
        content: Text('该时段已有课程：\n$lines'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('返回修改'))],
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除课程'),
        content: Text('确定删除「${widget.draft.name}」吗？此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton.tonal(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
        ],
      ),
    );
    if (ok == true && mounted) {
      Navigator.pop(context, CourseEditResult(course: widget.draft, deleted: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? '编辑课程' : '添加课程')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // 定位信息：由入口格子决定，只读
          _SectionTitle('上课时间'),
          _InfoChip(
            label: '${ScheduleConfig.weekdayLabel(widget.draft.day)} · 第 ${widget.draft.startSection} 节起',
          ),
          const SizedBox(height: 16),
          _SectionTitle('课程信息'),
          TextField(controller: _name, decoration: const InputDecoration(labelText: '课程名称')),
          const SizedBox(height: 12),
          TextField(controller: _teacher, decoration: const InputDecoration(labelText: '任课教师')),
          const SizedBox(height: 12),
          TextField(controller: _location, decoration: const InputDecoration(labelText: '上课地点')),
          const SizedBox(height: 16),
          // 节数
          Row(
            children: [
              Expanded(child: Text('持续节数', style: theme.textTheme.bodyLarge)),
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: _sectionCount > 1 ? () => setState(() => _sectionCount--) : null,
              ),
              Text('$_sectionCount', style: theme.textTheme.titleMedium),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: _sectionCount < widget.sectionCountMax
                    ? () => setState(() => _sectionCount++)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 周次区间
          Row(
            children: [
              Expanded(child: Text('周次范围', style: theme.textTheme.bodyLarge)),
              _WeekDropdown(
                value: _weekFrom,
                onChanged: (v) => setState(() => _weekFrom = v),
              ),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('到')),
              _WeekDropdown(
                value: _weekTo,
                onChanged: (v) => setState(() => _weekTo = v),
              ),
            ],
          ),
          const SizedBox(height: 28),
          FilledButton(onPressed: _save, child: Text(_isEdit ? '保存修改' : '添加课程')),
          if (_isEdit) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
              onPressed: _confirmDelete,
              child: const Text('删除课程'),
            ),
          ],
        ],
      ),
    );
  }
}

/// 编辑器回吐给调用方的结果
class CourseEditResult {
  final Course course;
  final bool deleted; // true → 删除该课；false → 保存（新增或更新）
  const CourseEditResult({required this.course, required this.deleted});
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text,
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(color: Theme.of(context).colorScheme.primary)),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  const _InfoChip({required this.label});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.push_pin_outlined, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: 8),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _WeekDropdown extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _WeekDropdown({required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    return DropdownButton<int>(
      value: value.clamp(1, ScheduleConfig.totalWeeks),
      items: [
        for (int w = 1; w <= ScheduleConfig.totalWeeks; w++)
          DropdownMenuItem(value: w, child: Text('第$w周')),
      ],
      onChanged: (v) { if (v != null) onChanged(v); }
    );
  }
}