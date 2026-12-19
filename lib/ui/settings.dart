import 'package:material_ui/material_ui.dart';
import '../data/config.dart';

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
                    onTap: () { /* TODO */ },
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.date_range_outlined),
                    title: const Text('总周数'),
                    subtitle: Text('${ScheduleConfig.totalWeeks} 周'),
                    onTap: () { /* TODO */ },
                  )
                ),
                
                const SizedBox(height: 16),
                Text('作息', style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary)),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.date_range_outlined),
                    title: const Text('作息时间'),
                    subtitle: Text('点击修改 [TODO]'),
                    onTap: () { /* TODO */ },
                  )
                ),
                
                const SizedBox(height: 16),
                Text('数据', style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary)),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.file_upload_outlined),
                    title: const Text('备份'),
                    subtitle: const Text('将作息、课程等信息导出为备份文件'),
                    onTap: () { /* TODO */ },
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.file_download_outlined),
                    title: const Text('还原'),
                    subtitle: const Text('从备份文件覆盖还原作息、课程'),
                    onTap: () { /* TODO */ },
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('重置'),
                    subtitle: const Text('删除所有课程数据，保留作息'),
                    onTap: () { /* TODO */ },
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('清除'),
                    subtitle: const Text('将作息、课程等数据全部清除，恢复初始状态'),
                    onTap: () { /* TODO */ },
                  ),
                ),
              ],
            ),
    );
  }
}