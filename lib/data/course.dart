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
  final int color;          // 课程底色，ARGB int（如 0xFFE6F4FF）

  Course({
    required this.name,
    required this.location,
    required this.teacher,
    required this.day,
    required this.weeks,
    required this.startSection,
    this.sectionCount = 1,
    this.color = 0xFFE6F4FF,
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
    int? color,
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
      color: color ?? this.color,
      cid: cid ?? this.cid,
    );
  }

  // 与另一门课是否「时间冲突」：同一天 + 节次区间相交 + 周次有交集。
  bool conflictsWith(Course o) {
    if (day != o.day) return false;
    final sectionHit = startSection <= o.endSection && o.startSection <= endSection;
    if (!sectionHit) return false;
    return conflictWeeksWith(o).isNotEmpty;
  }

  // 冲突的具体周次，用于给用户提示「第 3、7 周撞了」。
  Set<int> conflictWeeksWith(Course o) => weeks.toSet().intersection(o.weeks.toSet());

}