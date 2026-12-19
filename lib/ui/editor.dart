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
  late int _color = widget.draft.color;
  late final Set<int> _selectedWeeks = widget.draft.weeks.isNotEmpty
      ? widget.draft.weeks.toSet()
      : {1};

  @override
  void dispose() {
    _name.dispose();
    _teacher.dispose();
    _location.dispose();
    super.dispose();
  }

  bool get _isEdit => widget.existingId != null;

  Future<void> _openColorEditor() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ColorEditorSheet(initial: _color),
    );
    if (picked != null && mounted) setState(() => _color = picked);
  }

  void _applyWeekPreset(String mode) {
    final targets = switch (mode) {
      'odd'  => [for (int w = 1; w <= ScheduleConfig.totalWeeks; w += 2) w],
      'even' => [for (int w = 2; w <= ScheduleConfig.totalWeeks; w += 2) w],
      'all'  => [for (int w = 1; w <= ScheduleConfig.totalWeeks; w++) w],
      _      => <int>[],
    };

    setState(() {
      final allSelected = targets.every((w) => _selectedWeeks.contains(w));
      if (allSelected) {
        // 已全部勾选 → 取消
        _selectedWeeks.removeAll(targets);
      } else {
        // 有未勾选的 → 全部勾选
        _selectedWeeks.addAll(targets);
      }
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('课程名不能为空')));
      return;
    }
    final weeks = _selectedWeeks.toList()..sort();
    if (weeks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请至少选择一个周次')),
      );
      return;
    }
    final result = widget.draft.copyWith(
      name: name, teacher: _teacher.text.trim(), location: _location.text.trim(),
      sectionCount: _sectionCount,
      color: _color,
      weeks: weeks,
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
          // 颜色：12 预设 + 1 自定义
          _SectionTitle('颜色'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final argb in ScheduleConfig.courseColors)
                _ColorSwatch(
                  color: Color(argb),
                  selected: _color == argb,
                  onTap: () => setState(() => _color = argb),
                ),
              _ColorSwatch(
                color: Color(_color),
                isCustom: true,
                selected: !ScheduleConfig.courseColors.contains(_color),
                onTap: _openColorEditor,
              ),
            ],
          ),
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
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('单周'),
                    onPressed: () => _applyWeekPreset('odd'),
                  ),
                  ActionChip(
                    label: const Text('双周'),
                    onPressed: () => _applyWeekPreset('even'),
                  ),
                  ActionChip(
                    label: const Text('全选'),
                    onPressed: () => _applyWeekPreset('all'),
                  ),
                ],
              ),
            ]
          ),
          const SizedBox(height: 8),
          // TODO 未来考虑支持拖拽选择
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (int w = 1; w <= ScheduleConfig.totalWeeks; w++)
                _WeekButton(
                  week: w,
                  selected: _selectedWeeks.contains(w),
                  onTap: () => setState(() {
                    if (_selectedWeeks.contains(w)) {
                      _selectedWeeks.remove(w);
                    } else {
                      _selectedWeeks.add(w);
                    }
                  }),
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

class _WeekButton extends StatelessWidget {
  final int week;
  final bool selected;
  final VoidCallback onTap;

  const _WeekButton({
    required this.week,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? cs.primaryContainer : cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 48, // 数字宽度
          height: 32,
          child: Center(
            child: Text(
              '$week',
              style: TextStyle(
                color: selected ? cs.onPrimaryContainer : cs.onSurface,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                fontSize: 14,
              ),
            ),
          ),
        ),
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

/// 颜色选择块。isCustom=true 显示调色图标；选中态描边加粗并带勾选。
class _ColorSwatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final bool isCustom;
  final VoidCallback onTap;
  const _ColorSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
    this.isCustom = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant,
            width: selected ? 2.5 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: isCustom
            ? Icon(Icons.tune, size: 18, color: cs.onSurface)
            : (selected
                ? const Icon(Icons.check, size: 16, color: Color(ScheduleConfig.cardInk))
                : null),
      ),
    );
  }
}

/// 自定义取色上拉框：仅 HEX / RGB 文本输入 + 实时预览（不做滑条）。
/// 结果以不透明 ARGB int 返回。
class _ColorEditorSheet extends StatefulWidget {
  final int initial;
  const _ColorEditorSheet({required this.initial});
  @override
  State<_ColorEditorSheet> createState() => _ColorEditorSheetState();
}

class _ColorEditorSheetState extends State<_ColorEditorSheet> {
  late int _r = (widget.initial >> 16) & 0xFF;
  late int _g = (widget.initial >> 8) & 0xFF;
  late int _b = widget.initial & 0xFF;

  late final _hexCtrl = TextEditingController(text: _hexOf(_r, _g, _b));
  late final _rCtrl = TextEditingController(text: '$_r');
  late final _gCtrl = TextEditingController(text: '$_g');
  late final _bCtrl = TextEditingController(text: '$_b');

  static String _hexOf(int r, int g, int b) =>
      ((r << 16) | (g << 8) | b).toRadixString(16).padLeft(6, '0').toUpperCase();

  int get _argb => 0xFF000000 | (_r << 16) | (_g << 8) | _b;

  @override
  void dispose() {
    _hexCtrl.dispose();
    _rCtrl.dispose();
    _gCtrl.dispose();
    _bCtrl.dispose();
    super.dispose();
  }

  void _onRgb(int which, String raw) {
    final v = (int.tryParse(raw.trim()) ?? 0).clamp(0, 255);
    setState(() {
      switch (which) {
        case 0: _r = v; break;
        case 1: _g = v; break;
        default: _b = v;
      }
      _hexCtrl.text = _hexOf(_r, _g, _b); // 程序改写不触发 onChanged，无回环
    });
  }

  void _onHex(String raw) {
    final s = raw.replaceAll('#', '').trim();
    final full = s.length == 3
        ? s.split('').map((c) => '$c$c').join()
        : s;
    final parsed = int.tryParse(full.length >= 6 ? full.substring(0, 6) : full, radix: 16);
    if (parsed == null || full.length < 6) return; // 尚不完整，暂不刷新
    setState(() {
      _r = (parsed >> 16) & 0xFF;
      _g = (parsed >> 8) & 0xFF;
      _b = parsed & 0xFF;
      _rCtrl.text = '$_r';
      _gCtrl.text = '$_g';
      _bCtrl.text = '$_b';
    });
  }

  Widget _channel(String label, TextEditingController c, int which) {
    return Expanded(
      child: TextField(
        controller: c,
        keyboardType: TextInputType.number,
        maxLength: 3,
        decoration: InputDecoration(labelText: label, counterText: ''),
        onChanged: (v) => _onRgb(which, v),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('自定义颜色', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          // 实时预览
          Container(
            height: 56,
            decoration: BoxDecoration(
              color: Color(_argb),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            alignment: Alignment.center,
            child: Text(
              '#${_hexOf(_r, _g, _b)}',
              style: theme.textTheme.titleMedium
                  ?.copyWith(color: const Color(ScheduleConfig.cardInk)),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _hexCtrl,
            decoration: const InputDecoration(
              labelText: 'HEX',
              hintText: 'E6F4FF',
              prefixText: '#',
            ),
            onChanged: _onHex,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _channel('R', _rCtrl, 0),
              const SizedBox(width: 8),
              _channel('G', _gCtrl, 1),
              const SizedBox(width: 8),
              _channel('B', _bCtrl, 2),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => Navigator.pop(context, _argb), child: const Text('确定')),
            ],
          ),
        ],
      ),
    );
  }
}
