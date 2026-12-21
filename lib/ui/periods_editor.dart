import 'package:material_ui/material_ui.dart';
import '../data/db.dart';
import '../data/period_times.dart';
import '../data/store.dart';
import '../data/course.dart';

/// 作息编辑器：独立页面，全程内存草稿，不落库。
/// 顶部返回 / 系统返回若已改动则提示放弃；底部「保存」才整表覆盖落库。
class PeriodsEditorPage extends StatefulWidget {
  const PeriodsEditorPage({super.key});
  @override
  State<PeriodsEditorPage> createState() => _PeriodsEditorPageState();
}

/// 单节课的草稿单元。时间用「距零点分钟数」存储，避免字符串比较。
/// originIdx：进入页面时该节的 DB idx；[+] 新建为 null。仅用于漂移判定。
class PeriodDraft {
  final int? originIdx;
  String section; // morning / afternoon / evening
  int startMin;
  int endMin;
  PeriodDraft({
    required this.originIdx,
    required this.section,
    required this.startMin,
    required this.endMin,
  });
}

/// Sheet 回吐结果：delete=true 表示删除；否则携带新的起止。
class _SheetResult {
  final int startMin;
  final int endMin;
  final bool delete;
  const _SheetResult({required this.startMin, required this.endMin, this.delete = false});
}

// ===== 时间 / 序号工具（顶层，页面与 Sheet 共用）=====
int _parseMin(String t) {
  final p = t.split(':');
  return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
}
String? validatePeriodTimes(List<PeriodDraft> periods) => validatePeriodRanges([
  for (final p in periods) (startMin: p.startMin, endMin: p.endMin),
]);

class _PeriodsEditorPageState extends State<PeriodsEditorPage> {
  static const _sections = ['morning', 'afternoon', 'evening'];
  static int _rank(String s) => switch (s) {
    'morning' => 0, 'afternoon' => 1, 'evening' => 2, _ => 3,
  };

  List<PeriodDraft> _draft = [];
  List<int?> _initialByIdx = []; // 进入快照：初始第 i 位对应的 DB idx
  List<Course> _courses = const [];
  bool _loading = true;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ps = await db.allPeriods();
    final cs = await db.allCourses();
    final list = [
      for (final p in ps)
        PeriodDraft(
          originIdx: p.idx,
          section: p.section,
          startMin: _parseMin(p.startT),
          endMin: _parseMin(p.endT),
        ),
    ]; // allPeriods 已按 idx 升序 = 分组有序，无需再排序
    if (!mounted) return;
    setState(() {
      _draft = list;
      _initialByIdx = [for (final d in list) d.originIdx];
      _courses = cs;
      _loading = false;
    });
  }

  /// 全天连续级联：从 [from] 之后，凡与前一节重叠则紧贴前节结束、保持时长顺延。
  void _cascadeAll(int from) {
    for (int i = from + 1; i < _draft.length; i++) {
      if (_draft[i].startMin < _draft[i - 1].endMin) {
        final dur = _draft[i].endMin - _draft[i].startMin;
        _draft[i].startMin = _draft[i - 1].endMin;
        _draft[i].endMin = _draft[i].startMin + dur;
      } else {
        break; // 已无重叠，后面更早/相等，提前结束
      }
    }
  }

  /// 某 section 的最后一节结束时间，用作 [+ 新建] 的建议开始。
  int _suggestStart(String section) {
    int? last;
    for (final d in _draft) {
      if (d.section == section) last = d.endMin;
    }
    return last ?? 8 * 60;
  }

  int _insertPosFor(String section) {
    int pos = 0;
    for (final d in _draft) {
      if (_rank(d.section) <= _rank(section)) pos++;
    }
    return pos; // 该组末尾
  }

  // ===== Sheet =====
  Future<void> _openEdit(int index) async {
    final d = _draft[index];
    final res = await showModalBottomSheet<_SheetResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PeriodSheet(
        startMin: d.startMin,
        endMin: d.endMin,
        canDelete: true,
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _dirty = true;
      if (res.delete) {
        _draft.removeAt(index);
      } else {
        d.startMin = res.startMin;
        d.endMin = res.endMin;
        _cascadeAll(index);
      }
    });
  }

  Future<void> _openAdd(String section) async {
    final start = _suggestStart(section);
    final res = await showModalBottomSheet<_SheetResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PeriodSheet(
        startMin: start,
        endMin: start + 45,
        canDelete: false,
      ),
    );
    if (res == null || res.delete || !mounted) return; // 新建取消 = 直接丢弃
    setState(() {
      _dirty = true;
      final idx = _insertPosFor(section);
      _draft.insert(
        idx,
        PeriodDraft(originIdx: null, section: section, startMin: res.startMin, endMin: res.endMin),
      );
      _cascadeAll(idx);
    });
  }

  // ===== 保存 =====
  Future<void> _save() async {
    final error = validatePeriodTimes(_draft);
    if (error != null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('无法保存'),
          content: Text(error),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('返回修改'),
            ),
          ],
        ),
      );
      return;
    }

    final newTotal = _draft.length;

    // a. 越界硬性阻止：有课程引用了将被砍掉的节次
    final maxEnd = await db.maxCourseEndSection();
    if (newTotal < maxEnd) {
      if (!mounted) return;
      final affected = _courses.where((c) => c.endSection > newTotal).toList();
      final lines = affected
          .map((c) => '· ${c.name}（第 ${c.startSection}-${c.endSection} 节）')
          .join('\n');
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('无法保存'),
          content: Text('总节数缩减到 $newTotal 后，以下课程占用的节次将超出范围，请先调整课程：\n$lines'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('知道了'))],
        ),
      );
      return;
    }

    // b. 漂移提示：仅课程序号位移才算（纯改时长不会触发）
    final newByIdx = [for (final d in _draft) d.originIdx];
    int drift = 0;
    for (final c in _courses) {
      bool hit = false;
      for (int s = c.startSection; s <= c.endSection && !hit; s++) {
        final o = s - 1 < _initialByIdx.length ? _initialByIdx[s - 1] : null;
        final n = s - 1 < newByIdx.length ? newByIdx[s - 1] : null;
        if (o != n) hit = true;
      }
      if (hit) drift++;
    }
    if (drift > 0) {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('节次序号已变化'),
          content: Text('增删作息使节次序号发生位移，$drift 门课程的上课节次会随之改变。是否继续保存？'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('返回检查')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('继续保存')),
          ],
        ),
      );
      if (ok != true) return;
    }

    if (!mounted) return;

    // c. 落库 + 刷新全局作息
    final rows = [
      for (var i = 0; i < _draft.length; i++)
        PeriodRow(
          idx: i + 1,
          startT: formatPeriodTime(_draft[i].startMin),
          endT: formatPeriodTime(_draft[i].endMin),
          section: _draft[i].section,
        ),
    ];
    await db.replaceAllPeriods(rows);
    await periodStore.reload();
    if (mounted) Navigator.pop(context);
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('放弃修改？'),
        content: const Text('当前作息改动尚未保存，离开将丢弃这些改动。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('继续编辑')),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('放弃'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  Widget _buildSectionGroup(BuildContext ctx, String section) {
    final theme = Theme.of(ctx);
    final cs = theme.colorScheme;
    final label = switch (section) {
      'morning' => '上午', 'afternoon' => '下午', 'evening' => '晚上', _ => section,
    };
    // 全局序号 = 在 _draft 中的位置 + 1（_draft 始终按组有序）
    final entries = <(int, PeriodDraft)>[];
    for (var i = 0; i < _draft.length; i++) {
      if (_draft[i].section == section) entries.add((i, _draft[i]));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
          child: Text(label, style: theme.textTheme.labelLarge
              ?.copyWith(color: cs.primary)),
        ),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Text('（暂无，点击下方 + 添加）',
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ),
        for (final e in entries)
          ListTile(
            dense: true,
            leading: SizedBox(
              width: 56,
              child: Text('第${e.$1 + 1}节', style: theme.textTheme.bodyMedium),
            ),
            title: Text('${formatPeriodTime(e.$2.startMin)} - ${formatPeriodTime(e.$2.endMin)}',
                style: theme.textTheme.bodyLarge),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openEdit(e.$1),
          ),
        ListTile(
          dense: true,
          leading: Icon(Icons.add_circle_outline, color: cs.primary),
          title: Text('添加一节', style: theme.textTheme.bodyMedium
              ?.copyWith(color: cs.primary)),
          onTap: () => _openAdd(section),
        ),
        const Divider(height: 24),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmDiscard();
        if (!mounted) return;
        if (leave) Navigator.pop(this.context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('作息时间'),
          actions: [
            TextButton(onPressed: _loading ? null : _save, child: const Text('保存')),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [for (final s in _sections) _buildSectionGroup(context, s)],
              ),
      ),
    );
  }
}

/// 时间编辑上拉框：开始 / 结束 / 时长 三字段联动，以开始时间为基准。
class _PeriodSheet extends StatefulWidget {
  final int startMin;
  final int endMin;
  final bool canDelete;
  const _PeriodSheet({
    required this.startMin,
    required this.endMin,
    required this.canDelete,
  });
  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late int _start = widget.startMin;
  late int _end = widget.endMin;
  late final _durCtrl = TextEditingController(text: '${_end - _start}');

  @override
  void dispose() {
    _durCtrl.dispose();
    super.dispose();
  }

  void _syncDur() => _durCtrl.text = '${_end - _start}';

  Future<void> _pick({required bool isStart}) async {
    final minutes = (isStart ? _start : _end).clamp(0, 1439);
    final init = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    final picked = await showTimePicker(context: context, initialTime: init);
    if (picked == null || !mounted) return;
    final v = picked.hour * 60 + picked.minute;
    setState(() {
      if (isStart) {
        final dur = _end - _start;
        _start = v;
        _end = v + dur;
      } else {
        if (v <= _start) {
          _warn('结束时间需晚于开始时间');
          return;
        }
        _end = v;
      }
      _syncDur();
    });
  }

  void _warn(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _onDurationChanged(String raw) {
    final d = int.tryParse(raw.trim());
    if (d == null || d < 1 || d > 240) return; // 非法时暂不顺算，等用户改对
    setState(() => _end = _start + d);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除该节？'),
        content: const Text('删除后其后的节次序号会前移，可能影响已排课程。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton.tonal(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
        ],
      ),
    );
    if (ok == true && mounted) {
      Navigator.pop(context, const _SheetResult(startMin: 0, endMin: 0, delete: true));
    }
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
          Text('设置节次时间', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('开始时间'),
            trailing: Text(formatPeriodTime(_start), style: theme.textTheme.titleMedium),
            onTap: () => _pick(isStart: true),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('结束时间'),
            trailing: Text(formatPeriodTime(_end), style: theme.textTheme.titleMedium),
            onTap: () => _pick(isStart: false),
          ),
          TextField(
            controller: _durCtrl,
            keyboardType: TextInputType.number,
            onChanged: _onDurationChanged,
            decoration: const InputDecoration(
              labelText: '当节课时长',
              suffixText: '分钟',
              helperText: '1 ~ 240；改时长即以开始为基准重算结束',
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              if (widget.canDelete)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
                  onPressed: _delete,
                  child: const Text('删除'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(context, _SheetResult(startMin: _start, endMin: _end)),
                child: const Text('确定'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
