import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';

Future<String?> saveBackupFile(
  String json, {
  FilePicker? picker,
  bool? mobile,
}) async {
  // Android/iOS 由系统文件选择器写入，返回值不一定是可访问的文件路径。
  final writesBytes = mobile ?? (Platform.isAndroid || Platform.isIOS);
  final date = DateTime.now().toIso8601String().substring(0, 10);
  final bytes = utf8.encode(json);
  final path = await (picker ?? FilePicker.platform).saveFile(
    dialogTitle: '导出备份',
    fileName: 'star_course_$date.json',
    type: FileType.custom,
    allowedExtensions: const ['json'],
    bytes: writesBytes ? bytes : null,
  );
  if (path != null && !writesBytes) {
    await File(path).writeAsBytes(bytes, flush: true);
  }
  return path;
}
