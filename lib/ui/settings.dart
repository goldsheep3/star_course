import 'package:material_ui/material_ui.dart';
import '../data/db.dart';
import '../data/config.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  List<PeriodRow> _periods = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final p = await db.allPeriods();
    if (!mounted) return;
    setState(() { _periods = p; _loading = false; });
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
                    // TODO: 改成存 DB 后可编辑
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.date_range_outlined),
                  title: const Text('总周数'),
                  subtitle: Text('${ScheduleConfig.totalWeeks} 周'),
                ),
                const SizedBox(height: 16),
                Text('作息时间表', style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary)),
                // 每节一行：节次 + 起止时间 + 时段
                for (final p in _periods)
                  ListTile(
                    dense: true,
                    leading: Text('${p.idx}', style: theme.textTheme.labelLarge),
                    title: Text('${p.startT} - ${p.endT}'),
                    subtitle: Text(_sectionLabel(p.section)),
                    onTap: () => _editPeriod(p),
                  ),
              ],
            ),
    );
  }

  String _sectionLabel(String s) => switch (s) {
    'morning' => '上午', 'afternoon' => '下午', 'evening' => '晚上', _ => s,
  };

  Future<void> _editPeriod(PeriodRow p) async {
    // 第一版：弹两个时间选择器改起止，直接 UPDATE
    // TODO: 时间选择器 + UPDATE periods SET start_t=?, end_t=? WHERE idx=?
  }
}