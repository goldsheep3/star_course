import 'db.dart';


class ScheduleConfig {
  ScheduleConfig._(); // 禁止实例化，纯常量容器

  static const kDefaultStartDay = '2026-08-31';
  static const kDefaultTotalWeeks = 20;

  static String startDay = kDefaultStartDay; // 学期开始第一天
  static int totalWeeks = kDefaultTotalWeeks;   // 学期总周数
  static const int dayCount = 7;      // 列数，1=周一 … 7=周日

  static const double cellHeight = 72;  // 单节格子高
  static const double cardInset = 3;    // 卡片相对格子的内缩
  static const double radius = 6;       // 卡片圆角

  /// 编辑态点空白新增时的默认节数
  static const int defaultAddSectionCount = 2;

  /// 数据库校验边界（day/section/week 的合法区间，1 基）
  static const int minDay = 1;
  static const int maxDay = dayCount;
  static const int minSection = 1;

  /// 课程配色：预设调色板（ARGB）+ 默认色 + 浅底卡片固定深色文字。
  static const List<int> courseColors = kCourseColors;
  static const int defaultCourseColor = kDefaultCourseColor;
  static const int cardInk = 0xFF1B1B1F;

  static const List<String> weekDays = [
    '周一', '周二', '周三', '周四', '周五', '周六', '周日',
  ];

  static String weekdayLabel(int day) => weekDays[day - 1];

  // ======

  static Future<void> loadFromDb(AppDatabase db) async {
    startDay = await db.getSetting('start_day') ?? kDefaultStartDay;
    totalWeeks = int.tryParse(await db.getSetting('total_weeks') ?? '') ?? kDefaultTotalWeeks;
  }

  static DateTime get semesterStart => DateTime.parse(startDay);
  static int get todayWeek {
    final diff = DateTime.now().difference(semesterStart).inDays;
    if (diff < 0) return 1;
    return (diff ~/ 7 + 1).clamp(1, totalWeeks);
  }
}