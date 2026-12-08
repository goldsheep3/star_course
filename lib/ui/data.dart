import 'package:material_ui/material_ui.dart';

class DataPage extends StatelessWidget {
  const DataPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('数据')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.file_upload_outlined),
              title: const Text('导出 JSON'),
              subtitle: const Text('课程 + 周次 + 作息，存为可读的交换文件'),
              onTap: () {/* 下一步实现 */},
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.file_download_outlined),
              title: const Text('导入 JSON'),
              subtitle: const Text('从 JSON 文件恢复/合并课表数据'),
              onTap: () {/* 下一步实现 */},
            ),
          ),
        ],
      ),
    );
  }
}