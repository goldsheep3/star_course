import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../data/backup.dart';
import '../data/config.dart';
import '../data/db.dart';
import '../data/store.dart';
import 'periods_editor.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() { _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('学期', style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary)),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.event_outlined),
                    title: const Text('开学日期'),
                    subtitle: Text(ScheduleConfig.startDay),
                    onTap: () { _showSemesterSheet(); },
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.date_range_outlined),
                    title: const Text('总周数'),
                    subtitle: Text('${ScheduleConfig.totalWeeks} 周'),
                    onTap: () { _showSemesterSheet(); },
                  )
                ),
                
                const SizedBox(height: 16),
                Text('作息', style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary)),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.schedule),
                    title: const Text('作息时间'),
                    subtitle: AnimatedBuilder(
                      animation: periodStore,
                      builder: (_, _) =>
                          Text('${periodStore.count} 节 · 点击编辑'),
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PeriodsEditorPage()),
                    ),
                  ),
                ),
                
                const SizedBox(height: 16),
                Text('数据', style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary)),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.file_upload_outlined),
                    title: const Text('备份'),
                    subtitle: const Text('将作息、课程等信息导出为备份文件'),
                    onTap: _exportBackup,
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.file_download_outlined),
                    title: const Text('还原'),
                    subtitle: const Text('从备份文件覆盖还原作息、课程'),
                    onTap: _importBackup,
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('重置'),
                    subtitle: const Text('删除所有课程数据，保留作息'),
                    onTap: _confirmReset,
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('清除'),
                    subtitle: const Text('将作息、课程等数据全部清除，恢复初始状态'),
                    onTap: _confirmClear,
                  ),
                ),
              ],
            ),
    );
  }

  void _showSemesterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SemesterSheet(
        currentStartDay: ScheduleConfig.startDay,
        currentTotalWeeks: ScheduleConfig.totalWeeks,
        onSaved: (day, weeks) async {
          await db.setSetting('start_day', day);
          await db.setSetting('total_weeks', '$weeks');
          await ScheduleConfig.loadFromDb(db);
          if (mounted) setState(() {});
        },
      ),
    );
  }

  /// 重置课程：二次确认 → 删除全部课程（保留作息/设置）→ 通知课表刷新。
  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重置课程数据'),
        content: const Text('将删除全部课程（作息与学期设置保留），此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('重置'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await db.resetCourses();
    dataVersion.value++; // 让课表页重取当前周（此前为空则无变化）
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已删除全部课程')));
    }
  }

  /// 清除：二次确认 → 清空并恢复初始（课程/作息/学期设置）→ 全端刷新。
  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: Theme.of(ctx).colorScheme.error),
        title: const Text('清除全部数据'),
        content: const Text('将删除所有课程、作息与学期设置，恢复到初始状态。此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认清除'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await db.clearAllData();
    await ScheduleConfig.loadFromDb(db); // 开学日期 / 总周数回默认
    await periodStore.reload();          // 作息重seed刷新
    dataVersion.value++;                 // 课表重取（此时已无课程）
    if (mounted) {
      setState(() {}); // 刷新本页显示的学期信息
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已恢复初始状态')));
    }
  }

  // ===== 备份 / 还原 =====

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _showError(String title, String detail) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(detail)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('知道了'))],
      ),
    );
  }

  Future<void> _exportBackup() async {
    final periods = await db.allPeriods();
    final courses = await db.allCourses();
    final json = encodeBackup(
      startDay: ScheduleConfig.startDay,
      totalWeeks: ScheduleConfig.totalWeeks,
      periods: periods,
      courses: courses,
    );
    final name = 'star_course_${DateTime.now().toIso8601String().substring(0, 10)}.json';
    final path = await FilePicker.platform.saveFile(
      dialogTitle: '导出备份',
      fileName: name,
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (path == null) return; // 取消
    try {
      await File(path).writeAsString(json);
      if (mounted) _toast('已导出：$path');
    } catch (e) {
      if (mounted) await _showError('导出失败', '$e');
    }
  }

  Future<void> _importBackup() async {
    FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(
        dialogTitle: '选择备份文件',
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
    } catch (e) {
      if (mounted) await _showError('打开文件失败', '$e');
      return;
    }
    final files = picked?.files;
    final bytes = (files != null && files.isNotEmpty) ? files.first.bytes : null;
    if (bytes == null) return; // 取消 / 无内容

    final ParsedBackup parsed;
    try {
      parsed = parseBackup(utf8.decode(bytes));
    } on BackupException catch (e) {
      if (mounted) await _showError('还原校验未通过', e.message);
      return;
    } catch (e) {
      if (mounted) await _showError('解析失败', '$e');
      return;
    }

    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('覆盖还原'),
        content: Text('将用备份覆盖当前全部数据：${parsed.courses.length} 门课、'
            '${parsed.periods.length} 节课，学期 ${parsed.startDay} / ${parsed.totalWeeks} 周。\n'
            '此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确认覆盖')),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await db.importBackup(
        startDay: parsed.startDay,
        totalWeeks: parsed.totalWeeks,
        periodRows: parsed.periods,
        courseList: parsed.courses,
      );
    } catch (e) {
      if (mounted) await _showError('写入失败（已回滚，数据未改动）', '$e');
      return;
    }
    await ScheduleConfig.loadFromDb(db);
    await periodStore.reload();
    dataVersion.value++;
    if (mounted) {
      setState(() {});
      _toast('已还原：${parsed.courses.length} 门课');
    }
  }
}


class _SemesterSheet extends StatefulWidget {
  final String currentStartDay;
  final int currentTotalWeeks;
  final Future<void> Function(String day, int weeks) onSaved;

  const _SemesterSheet({
    required this.currentStartDay,
    required this.currentTotalWeeks,
    required this.onSaved,
  });

  @override
  State<_SemesterSheet> createState() => _SemesterSheetState();
}

class _SemesterSheetState extends State<_SemesterSheet> {
  late String _startDay = widget.currentStartDay;
  late final _weeksCtrl = TextEditingController(text: '${widget.currentTotalWeeks}');

  @override
  void dispose() { _weeksCtrl.dispose(); super.dispose(); }

  Future<void> _pickDate() async {
    final initial = DateTime.parse(_startDay);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    if (!mounted) return;

    if (picked.weekday != DateTime.monday) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请选择周一（学期从周一开始）')),
      );
      return;
    }

    setState(() {
      _startDay = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _save() async {
    final weeks = int.tryParse(_weeksCtrl.text.trim());
    if (weeks == null || weeks < 1 || weeks > 99) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('总周数须为 1~99')),
      );
      return;
    }

    if (weeks < ScheduleConfig.totalWeeks) {
      final overflow = await db.coursesBeyondWeek(weeks);
      if (!mounted) return;
      if (overflow.isNotEmpty) {
        final lines = overflow.entries
            .map((e) => '· ${e.key}（第 ${e.value.join(',')} 周）')
            .join('\n');
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('无法缩减'),
            content: Text('以下课程超出第 $weeks 周，请先调整其周次：\n$lines'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('知道了'),
              ),
            ],
          ),
        );
        return; // 阻止保存
      }
    }

    await widget.onSaved(_startDay, weeks);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('学期设置', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),

          // 开学日期
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: const Text('开学日期'),
            subtitle: Text(_startDay),
            trailing: const Icon(Icons.edit_outlined, size: 18),
            onTap: _pickDate,
          ),

          const Divider(height: 24),

          // 总周数
          TextField(
            controller: _weeksCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: '总周数',
              suffixText: '周',
            ),
          ),

          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('保存')),
        ],
      ),
    );
  }
}