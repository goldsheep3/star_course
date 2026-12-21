import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:star_course/data/backup.dart';
import 'package:star_course/data/backup_file.dart';
import 'package:star_course/data/course.dart';
import 'package:star_course/data/db.dart';

class TestPicker extends Fake implements FilePicker {
  TestPicker(this.result);
  final String? result;
  Uint8List? received;

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    expect(fileName, endsWith('.json'));
    expect(allowedExtensions, ['json']);
    received = bytes;
    return result;
  }
}

void main() {
  final json = encodeBackup(
    startDay: '2026-08-31',
    totalWeeks: 20,
    periods: kDefaultPeriods,
    courses: [
      Course(
        name: '高等数学',
        location: '教学楼',
        teacher: '张老师',
        day: 1,
        weeks: [1, 2],
        startSection: 1,
      ),
    ],
  );

  test('移动端传递完整 UTF-8 备份，不重复写入返回的 URI', () async {
    final picker = TestPicker('content://documents/backup.json');
    expect(
      await saveBackupFile(json, picker: picker, mobile: true),
      picker.result,
    );
    final decoded = parseBackup(utf8.decode(picker.received!));
    expect(decoded.courses.single.name, '高等数学');
    expect(decoded.periods.length, kDefaultPeriods.length);
  });

  test('取消保存不创建文件', () async {
    for (final mobile in [true, false]) {
      expect(
        await saveBackupFile(json, picker: TestPicker(null), mobile: mobile),
        isNull,
      );
    }
  });

  test('桌面端将完整备份写入所选路径', () async {
    final dir = await Directory.systemTemp.createTemp('star_course_export_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File.fromUri(dir.uri.resolve('backup.json'));
    await saveBackupFile(json, picker: TestPicker(file.path), mobile: false);
    expect(await file.readAsString(), json);
  });
}
