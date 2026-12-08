class ScheduleConfig {
  ScheduleConfig._(); // 禁止实例化，纯常量容器

  static const int totalWeeks = 20;   // 学期总周数
  static const int dayCount = 7;      // 列数，1=周一 … 7=周日
  static const int sectionCount = 12; // 每天节次数

  static const double cellHeight = 72;  // 单节格子高
  static const double cardInset = 3;    // 卡片相对格子的内缩
  static const double radius = 6;       // 卡片圆角

  /// 编辑态点空白新增时的默认节数
  static const int defaultAddSectionCount = 2;

  /// 数据库校验边界（day/section/week 的合法区间，1 基）
  static const int minDay = 1;
  static const int maxDay = dayCount;
  static const int minSection = 1;
  static const int maxSection = sectionCount;

  static const List<String> weekDays = [
    '周一', '周二', '周三', '周四', '周五', '周六', '周日',
  ];

  static String weekdayLabel(int day) => weekDays[day - 1];
}