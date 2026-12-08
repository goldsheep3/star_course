import 'dart:math';

// 课程数据模型
class Course {
  final String cid;         // 课程唯一标识符
  final String name;        // 课程名
  final String teacher;     // 任课教师
  final String location;    // 课程所在教室
  final int day;            // 课程列，1-7对应 MON~SUN
  final List<int> weeks;    // 课程周次列表，1开始
  final int startSection;   // 起始节次，1开始
  final int sectionCount;   // 持续节数，默认为1

  Course({
    required this.name,
    required this.location,
    required this.teacher,
    required this.day,
    required this.weeks,
    required this.startSection,
    this.sectionCount = 1,
    String? cid,
  }) : cid = cid ?? _generateCid();

  int get colIndex => day - 1;  // 课程所在列索引，0开始
  int get rowIndex => startSection - 1;  // 课程所在行索引，0开始
  int get endSection => startSection + sectionCount - 1;  // 课程结束节次，1开始

  static String _generateCid() {
    final random = Random();
    return List.generate(6, (_) => random.nextInt(16).toRadixString(16)).join();
  }

  Course copyWith({
    String? name,
    String? teacher,
    String? location,
    int? day,
    List<int>? weeks,
    int? startSection,
    int? sectionCount,
    String? cid,
  }) {
    return Course(
      name: name ?? this.name,
      teacher: teacher ?? this.teacher,
      location: location ?? this.location,
      day: day ?? this.day,
      weeks: weeks ?? this.weeks,
      startSection: startSection ?? this.startSection,
      sectionCount: sectionCount ?? this.sectionCount,
      cid: cid ?? this.cid,
    );
  }

}