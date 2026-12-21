import 'dart:convert';
import 'db.dart';
import 'course.dart';
import 'period_times.dart';

/// 备份 / 还原的数据交换层（纯逻辑，无 IO / 无新依赖）。
///
/// 导出采用「折中骨架」：借外部插件的 snake_case + `schema_version` + `calendar` +
/// `periods.index`，但课程仍是我们扁平模型（单槽：day + start_section + section_count）
/// 内联 `weeks`，并额外带 `color`。
///
/// 导入能同时吃两种来源：
///   1) 本应用导出的扁平课程；
///   2) 外部插件的 course → sessions[] 结构。
/// 二者都在校验通过后才能落库；任何硬错误整单拒绝（见 [BackupException]）。
class BackupException implements Exception {
  final String message;
  BackupException(this.message);
  @override
  String toString() => message;
}

/// 解析 + 校验后的规范化结果，可直接喂给 [AppDatabase.importBackup]。
class ParsedBackup {
  final String startDay;
  final int totalWeeks;
  final List<PeriodRow> periods;
  final List<Course> courses;
  const ParsedBackup({
    required this.startDay,
    required this.totalWeeks,
    required this.periods,
    required this.courses,
  });
}

// ===== 导出 =====

String encodeBackup({
  required String startDay,
  required int totalWeeks,
  required List<PeriodRow> periods,
  required List<Course> courses,
}) {
  final map = <String, dynamic>{
    'schema_version': 1,
    'app': 'star_course',
    'exported_at': DateTime.now().toIso8601String(),
    'calendar': <String, dynamic>{
      'first_monday': startDay,
      'week_count': totalWeeks,
      'week_numbering': '1-based',
      'day_numbering': 'ISO-8601: 1=Mon .. 7=Sun',
    },
    'periods': [
      for (final p in periods)
        {'index': p.idx, 'start': p.startT, 'end': p.endT, 'section': p.section},
    ],
    'courses': [
      for (final c in courses)
        {
          'name': c.name,
          'teacher': c.teacher,
          'color': _colorToHex(c.color),
          'day': c.day,
          'start_section': c.startSection,
          'section_count': c.sectionCount,
          'location': c.location,
          'weeks': c.weeks,
        },
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(map);
}

// ===== 导入（兼容自备份 + 外部插件格式）=====

ParsedBackup parseBackup(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } catch (_) {
    throw BackupException('文件不是合法的 JSON。');
  }
  if (decoded is! Map) throw BackupException('JSON 顶层应为对象。');
  final j = decoded.cast<String, dynamic>();

  // ---- calendar / settings ----
  final cal = (j['calendar'] as Map?)?.cast<String, dynamic>();
  final legacy = (j['settings'] as Map?)?.cast<String, dynamic>();
  final startDay = (cal?['first_monday'] ?? j['startDay'] ?? legacy?['start_day'] ?? '')
      .toString();
  final totalWeeks =
      _asInt(cal?['week_count'] ?? j['totalWeeks'] ?? legacy?['total_weeks']) ?? 0;

  final errors = <String>[];
  final monday = DateTime.tryParse(startDay);
  if (monday == null) {
    errors.add('开学日期无法解析（应为 yyyy-MM-dd）：$startDay');
  } else if (monday.weekday != DateTime.monday) {
    errors.add('开学日期须为周一，当前 $startDay 不是周一。');
  }
  if (totalWeeks < 1 || totalWeeks > 99) {
    errors.add('总周数须在 1~99，当前 $totalWeeks。');
  }

  // ---- periods ----
  final rawPeriods = (j['periods'] as List?) ?? const [];
  final periods = <PeriodRow>[];
  for (var i = 0; i < rawPeriods.length; i++) {
    final e = rawPeriods[i];
    if (e is! Map) {
      errors.add('作息第 ${i + 1} 条应为对象。');
      continue;
    }
    final m = e.cast<String, dynamic>();
    final start = (m['start'] ?? '').toString().trim();
    final end = (m['end'] ?? '').toString().trim();
    final index = int.tryParse((m['index'] ?? m['idx'] ?? (i + 1)).toString().trim());
    if (index == null) {
      errors.add('作息第 ${i + 1} 条的节次编号须为整数。');
      continue;
    }
    periods.add(PeriodRow(
      idx: index,
      startT: start,
      endT: end,
      section: (m['section'] ?? 'morning').toString(),
    ));
    if (_mins(start) == null || _mins(end) == null) {
      errors.add('作息第 ${i + 1} 条时间格式非法（应为 HH:mm）：$start-$end');
    }
  }
  // 数据库按节次读取，允许 JSON 数组乱序，但编号必须从 1 连续排列。
  periods.sort((a, b) => a.idx.compareTo(b.idx));
  for (var i = 0; i < periods.length; i++) {
    if (periods[i].idx != i + 1) {
      errors.add('作息节次须从 1 连续编号且不能重复，应为第${i + 1}节，实际为第${periods[i].idx}节。');
      break;
    }
  }
  if (errors.isEmpty) {
    final error = validatePeriodRanges([
      for (final p in periods)
        (startMin: _mins(p.startT)!, endMin: _mins(p.endT)!),
    ]);
    if (error != null) errors.add(error);
  }
  final periodCount = periods.length;

  // ---- courses（扁平 or sessions[]）----
  final courses = <Course>[];
  final rawCourses = (j['courses'] as List?) ?? const [];
  for (final e in rawCourses) {
    if (e is! Map) continue;
    final c = e.cast<String, dynamic>();
    final name = (c['name'] ?? '未命名课程').toString();
    final sessions = c['sessions'];
    if (sessions is List) {
      for (final s0 in sessions) {
        if (s0 is! Map) continue;
        final s = s0.cast<String, dynamic>();
        _buildFromSession(courses, errors, name, s, c, periodCount, totalWeeks);
      }
    } else {
      final startSection = _asInt(c['start_section'] ?? c['startSection']) ?? 0;
      final count = _asInt(c['section_count'] ?? c['sectionCount']) ?? 1;
      final weeks = _asIntList(c['weeks']);
      final loc = _locationToString(c['location']);
      final teacher = (c['teacher'] ?? _teacherFromCourse(c)).toString();
      final color = _parseColor(c['color']) ?? _presetColor(name);
      _validateSlot(errors, name, _asInt(c['day']), startSection, count, weeks,
          periodCount, totalWeeks);
      courses.add(Course(
        name: name, teacher: teacher, location: loc,
        day: _asInt(c['day']) ?? 1,
        startSection: startSection == 0 ? 1 : startSection,
        sectionCount: count < 1 ? 1 : count,
        weeks: weeks, color: color,
      ));
    }
  }

  if (errors.isNotEmpty) throw BackupException(errors.join('\n'));
  if (periods.isEmpty) throw BackupException('文件内没有作息数据，无法还原。');

  return ParsedBackup(
    startDay: startDay,
    totalWeeks: totalWeeks,
    periods: periods,
    courses: courses,
  );
}

// 外部 sessions[] → 一条扁平 Course（节次必须连续，见第 3 点决策）
void _buildFromSession(
  List<Course> out,
  List<String> errors,
  String name,
  Map<String, dynamic> s,
  Map<String, dynamic> courseObj,
  int periodCount,
  int totalWeeks,
) {
  final day = _asInt(s['day']);
  final periodIdx = _asIntList(s['periods'])..sort();
  final weeks = _asIntList(s['weeks']);
  final loc = _locationToString(s['location']);
  final teacher = _teacherForSession(courseObj, s);
  final color = _parseColor(s['color']) ?? _parseColor(courseObj['color']) ?? _presetColor(name);

  int start = 0, count = 0;
  if (periodIdx.isEmpty) {
    errors.add('课程「$name」有 session 未指定节次。');
  } else {
    start = periodIdx.first;
    count = periodIdx.length;
    for (var i = 1; i < periodIdx.length; i++) {
      if (periodIdx[i] != periodIdx[i - 1] + 1) {
        errors.add('课程「$name」的节次 $periodIdx 不连续，本应用暂不支持。');
        break;
      }
    }
  }
  _validateSlot(errors, name, day, start, count, weeks, periodCount, totalWeeks);
  out.add(Course(
    name: name, teacher: teacher, location: loc,
    day: day ?? 1,
    startSection: start == 0 ? 1 : start,
    sectionCount: count < 1 ? 1 : count,
    weeks: weeks, color: color,
  ));
}

// 每个 slot 的统一合法性校验，错误写入 errors
void _validateSlot(
  List<String> errors,
  String name,
  int? day,
  int startSection,
  int sectionCount,
  List<int> weeks,
  int periodCount,
  int totalWeeks,
) {
  if (day == null || day < 1 || day > 7) {
    errors.add('课程「$name」星期非法（应 1~7）：$day');
  }
  if (startSection < 1) {
    errors.add('课程「$name」起始节次非法。');
  } else if (startSection + sectionCount - 1 > periodCount) {
    errors.add('课程「$name」占用第 $startSection-${startSection + sectionCount - 1} 节，'
        '超出作息总节数 $periodCount。');
  }
  if (weeks.isEmpty) {
    errors.add('课程「$name」未指定周次。');
  } else {
    final bad = weeks.where((w) => w < 1 || w > totalWeeks).toList();
    if (bad.isNotEmpty) {
      errors.add('课程「$name」周次超出 1~$totalWeeks：${bad.toSet().toList()..sort()}');
    }
  }
}

// ===== 工具 =====

int? _asInt(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim());
  return null;
}

List<int> _asIntList(Object? v) {
  if (v is List) return v.map(_asInt).whereType<int>().toList();
  return const [];
}

int? _mins(String t) {
  final m = RegExp(r'^(\d{1,2}):(\d{1,2})$').firstMatch(t.trim());
  if (m == null) return null;
  final h = int.parse(m.group(1)!), mi = int.parse(m.group(2)!);
  if (h > 23 || mi > 59) return null;
  return h * 60 + mi;
}

// location：字符串 或 {raw,campus,building,room} 对象 → 字符串
String _locationToString(Object? loc) {
  if (loc == null) return '';
  if (loc is String) return loc;
  if (loc is Map) {
    final m = loc.cast<String, dynamic>();
    final raw = m['raw'];
    if (raw != null && raw.toString().isNotEmpty) return raw.toString();
    final parts = ['campus', 'building', 'room']
        .map((k) => (m[k] ?? '').toString())
        .where((s) => s.isNotEmpty)
        .join();
    return parts;
  }
  return loc.toString();
}

// 老师：session.teachers[]（id 引用）→ course.teachers[]（index→name）→ 名字顿号拼接
String _teacherForSession(Map<String, dynamic> courseObj, Map<String, dynamic> session) {
  final refs = session['teachers'];
  final tList = (courseObj['teachers'] as List?) ?? const [];
  final idToName = <String, String>{};
  for (final t in tList) {
    if (t is Map) {
      final idx = (t['index'] ?? '').toString();
      final nm = (t['name'] ?? '').toString();
      if (idx.isNotEmpty) idToName[idx] = nm;
    }
  }
  if (refs is List && refs.isNotEmpty) {
    final names = refs.map((r) => idToName['$r'] ?? '$r').where((s) => s.isNotEmpty).toList();
    if (names.isNotEmpty) return names.join('、');
  }
  return _teacherFromCourse(courseObj);
}

String _teacherFromCourse(Map<String, dynamic> courseObj) {
  final direct = courseObj['teacher'];
  if (direct is String && direct.isNotEmpty) return direct;
  final tList = (courseObj['teachers'] as List?) ?? const [];
  final names = <String>[];
  for (final t in tList) {
    if (t is Map && (t['name'] ?? '').toString().isNotEmpty) names.add(t['name'].toString());
  }
  return names.join('、');
}

/// 固定的 32 位 FNV-1a，使同名课程在不同设备和导入批次中配色一致。
int _presetColor(String name) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(name.trim())) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return kCourseColors[hash % kCourseColors.length];
}

// 颜色：'E6F4FF' / '#FFE6F4FF' / int → ARGB int
int? _parseColor(Object? v) {
  if (v is int) return v;
  if (v is String) {
    final s = v.replaceAll('#', '').trim();
    if (s.length == 6) return int.tryParse('FF$s', radix: 16);
    if (s.length == 8) return int.tryParse(s, radix: 16);
  }
  return null;
}

// ARGB int → 六位 RRGGBB（我们恒为不透明 FF；若带 alpha 则输出八位）
String _colorToHex(int argb) {
  final a = (argb >> 24) & 0xFF;
  final rgb = argb & 0xFFFFFF;
  return a == 0xFF
      ? rgb.toRadixString(16).padLeft(6, '0').toUpperCase()
      : argb.toRadixString(16).padLeft(8, '0').toUpperCase();
}
