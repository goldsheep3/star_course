import 'dart:math';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'course.dart';

part 'db.g.dart'; // build_runner 生成的代码

/// 课程主表
///
/// ```sql
/// CREATE TABLE courses (
///   id            INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
///   name          TEXT    NOT NULL,
///   teacher       TEXT    NOT NULL DEFAULT '',
///   location      TEXT    NOT NULL DEFAULT '',
///   day           INTEGER NOT NULL,          -- 1..7，沿用模型层 1 基约定
///   start_section INTEGER NOT NULL,          -- 1 起
///   section_count INTEGER NOT NULL DEFAULT 1,
///   color         INTEGER NOT NULL DEFAULT 0xFFE6F4FF  -- ARGB 课程底色
/// );
/// ```
/// 注意：Dart 里的 startSection/sectionCount，drift 默认转成下划线列名 start_section/section_count。
@DataClassName('CourseRow') // 给生成的行类起别名，避免和你现有的领域模型 Course 撞名
class Courses extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get teacher => text().withDefault(const Constant(''))();
  TextColumn get location => text().withDefault(const Constant(''))();
  IntColumn get day => integer()();
  IntColumn get startSection => integer()();
  IntColumn get sectionCount => integer().withDefault(const Constant(1))();
  IntColumn get color => integer().withDefault(const Constant(kDefaultCourseColor))();
}

/// 周次关联表：一门课 ↔ 多个周次（一对多）。
///
/// ```sql
/// CREATE TABLE course_weeks (
///   course_id INTEGER NOT NULL,
///   week      INTEGER NOT NULL,
///   PRIMARY KEY (course_id, week),                                   -- 复合主键，天然去重
///   FOREIGN KEY (course_id) REFERENCES courses (id) ON DELETE CASCADE
/// );
/// ```
@DataClassName('CourseWeekRow')
class CourseWeeks extends Table {
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();
  IntColumn get week => integer()();

  @override
  Set<Column> get primaryKey => {courseId, week};
}

/// 配置表
/// ```sql
/// CREATE TABLE settings (
///   key   TEXT NOT NULL PRIMARY KEY,
///   value TEXT NOT NULL
/// );
/// ```
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// 作息时间表：每节课的起止时间与时段归属。
/// index 与 1 基节次对应，即 Course.startSection / rowIndex 的语义来源。
/// ```sql
/// CREATE TABLE periods (
///   idx     INTEGER NOT NULL PRIMARY KEY,  -- 1..N 语义序号
///   start_t TEXT    NOT NULL,              -- "08:00"
///   end_t   TEXT    NOT NULL,              -- "08:45"
///   section TEXT    NOT NULL               -- morning / afternoon / evening
/// );
/// ```
@DataClassName('PeriodRow')
class Periods extends Table {
  IntColumn get idx => integer()();          // 列名别用 index，避开 SQL 关键字困惑
  TextColumn get startT => text()();         // drift 会转成 start_t
  TextColumn get endT => text()();
  TextColumn get section => text()();

  @override
  Set<Column> get primaryKey => {idx};
}

// 课程预设调色板（ARGB，12 色）。定义在数据层，UI 与迁移共用，
// 避免 config/course 反向 import db 造成循环依赖。
const List<int> kCourseColors = [
  0xFFE6F4FF, 0xFFFDEBDD, 0xFFDEFBF7, 0xFFEEEDFF, 0xFFFCEBCD, 0xFFFFEFF0,
  0xFFEAF2FF, 0xFFFFEEF8, 0xFFE2F8F3, 0xFFFFF9C9, 0xFFFAEDFF, 0xFFF4F2FD,
];
const int kDefaultCourseColor = 0xFFE6F4FF; // 浅底卡片用固定深色文字（见 grid）

// 学期设置默认值（迁移与「清除」共用，单一来源）
const List<SettingRow> kDefaultSettings = [
  SettingRow(key: 'start_day', value: '2026-08-31'),
  SettingRow(key: 'total_weeks', value: '20'),
];

// 默认作息表数据
const List<PeriodRow> kDefaultPeriods = [
  PeriodRow(idx: 1,  startT: '08:00', endT: '08:45', section: 'morning'),
  PeriodRow(idx: 2,  startT: '08:55', endT: '09:40', section: 'morning'),
  PeriodRow(idx: 3,  startT: '09:50', endT: '10:35', section: 'morning'),
  PeriodRow(idx: 4,  startT: '10:45', endT: '11:30', section: 'morning'),
  PeriodRow(idx: 5,  startT: '14:00', endT: '14:45', section: 'afternoon'),
  PeriodRow(idx: 6,  startT: '14:55', endT: '15:40', section: 'afternoon'),
  PeriodRow(idx: 7,  startT: '15:50', endT: '16:35', section: 'afternoon'),
  PeriodRow(idx: 8,  startT: '16:45', endT: '17:30', section: 'afternoon'),
  PeriodRow(idx: 9,  startT: '19:00', endT: '19:45', section: 'evening'),
  PeriodRow(idx: 10, startT: '19:55', endT: '20:40', section: 'evening'),
  PeriodRow(idx: 11, startT: '20:50', endT: '21:35', section: 'evening'),
  PeriodRow(idx: 12, startT: '21:45', endT: '22:30', section: 'evening'),
];

@DriftDatabase(tables: [Courses, CourseWeeks, Periods, Settings])
class AppDatabase extends _$AppDatabase {
  // driftDatabase() 会自动按平台选驱动：Android 用原生，Windows 用 sqlite3_flutter_libs
  AppDatabase() : super(driftDatabase(name: 'star_course'));

  @override
  int get schemaVersion => 4;

  // 版本演进
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      /**
       * v1 -> v2
       * 新增作息表独立支持
       */
      if (from < 2) {
        await m.createTable(periods);
      }
      /**
       * v2 -> v3
       * 新增配置表支持
       */
      if (from < 3) {
        await m.createTable(settings);
        // 迁移默认值
        await batch((b) => b.insertAll(settings, kDefaultSettings));
      }
      /**
       * v3 -> v4
       * courses 新增 color 列（ARGB）。既有课程按 name.hashCode 回填预设色，
       * 保留此前「按课程名派生多色」的观感（等价于把旧逻辑固化进库）。
       */
      if (from < 4) {
        await m.addColumn(courses, courses.color);
        final old = await select(courses).get();
        for (final c in old) {
          final argb = kCourseColors[c.name.hashCode % kCourseColors.length];
          await (update(courses)..where((t) => t.id.equals(c.id)))
              .write(CoursesCompanion(color: Value(argb)));
        }
      }
    },
  );

    // 读写
  Future<String?> getSetting(String key) async {
    final row = await (select(settings)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) =>
      into(settings).insertOnConflictUpdate(SettingRow(key: key, value: value));

  // 作息表默认数据填充
  // SELECT COUNT(idx) FROM periods;
  // 如果为空，则插入默认数据
  // INSERT INTO periods (idx, start_t, end_t, section) VALUES (?, ?, ?, ?), ...;
  Future<void> seedPeriodsIfEmpty() async {
    final cnt = periods.idx.count();
    final row = await (selectOnly(periods)..addColumns([cnt])).getSingle();
    if ((row.read(cnt) ?? 0) > 0) return;
    await batch((b) => b.insertAll(periods, kDefaultPeriods));
  }

  // 查询所有作息表数据，按 idx 升序
  // SELECT * FROM periods ORDER BY idx ASC;
  Future<List<PeriodRow>> allPeriods() =>
      (select(periods)..orderBy([(p) => OrderingTerm.asc(p.idx)])).get();

  /// 写入：1课程+N周次
  /// ```sql
  /// INSERT INTO courses (name, teacher, location, day, start_section, section_count)
  ///   VALUES (?, ?, ?, ?, ?, ?);
  /// INSERT INTO course_weeks (course_id, week) VALUES (?, ?), (?, ?), ...;
  /// ```
  Future<int> insertCourse(Course c) => transaction(() async {
    final id = await into(courses).insert(CoursesCompanion.insert(
      name: c.name,
      teacher: Value(c.teacher),
      location: Value(c.location),
      day: c.day,
      startSection: c.startSection,
      sectionCount: Value(c.sectionCount),
      color: Value(c.color),
    ));
    await batch((b) => b.insertAll(
      courseWeeks,
      c.weeks.map((w) => CourseWeekRow(courseId: id, week: w)),
    ));
    return id;
  });

  /// 查询
  /// ```sql
  /// SELECT course_id FROM course_weeks WHERE week = ?;         -- step1
  /// SELECT * FROM courses WHERE id IN (?, ?, ...);             -- step2
  /// SELECT * FROM course_weeks WHERE course_id IN (?, ?, ...);  -- step3
  /// ```
  Future<List<Course>> coursesForWeek(int week) async {
    // step1 本周有哪些课有课
    final idRows = await (selectOnly(courseWeeks)
          ..addColumns([courseWeeks.courseId])
          ..where(courseWeeks.week.equals(week)))
        .get();
    final ids = idRows.map((r) => r.read(courseWeeks.courseId)!).toSet();
    if (ids.isEmpty) return const [];
    // step2 取这些课的详情行
    //   
    final courseRows = await (select(courses)..where((t) => t.id.isIn(ids))).get();
    // step3 取这些课的周次信息，用于详情页显示
    final weekRows =
        await (select(courseWeeks)..where((t) => t.courseId.isIn(ids))).get();
    return [
      for (final row in courseRows)
        Course(
          cid: '${row.id}',
          name: row.name,
          teacher: row.teacher,
          location: row.location,
          day: row.day,
          startSection: row.startSection,
          sectionCount: row.sectionCount,
          color: row.color,
          weeks: (weekRows
                .where((w) => w.courseId == row.id)
                .map((w) => w.week)
                .toList())
            ..sort(),
        ),
    ];
  }

  /// 更新
  /// ```sql
  /// UPDATE courses
  ///   SET name=?, teacher=?, location=?, day=?, start_section=?, section_count=?
  ///   WHERE id = ?;
  /// DELETE FROM course_weeks WHERE course_id = ?;
  /// INSERT INTO course_weeks (course_id, week) VALUES (?, ?), (?, ?), ...;
  /// ```
  Future<void> updateCourse(int id, Course c) => transaction(() async {
    await (update(courses)..where((t) => t.id.equals(id))).write(CoursesCompanion(
      name: Value(c.name),
      teacher: Value(c.teacher),
      location: Value(c.location),
      day: Value(c.day),
      startSection: Value(c.startSection),
      sectionCount: Value(c.sectionCount),
      color: Value(c.color),
    ));
    await (delete(courseWeeks)..where((w) => w.courseId.equals(id))).go();
    await batch((b) => b.insertAll(
      courseWeeks,
      c.weeks.map((w) => CourseWeekRow(courseId: id, week: w)),
    ));
  });

  /// 删除：子表通过 CASCADE 自动删除
  /// ```sql
  /// DELETE FROM courses WHERE id = ?;
  /// ```
  Future<void> deleteCourse(int id) =>
      (delete(courses)..where((t) => t.id.equals(id))).go();

  /// 重置：删除全部课程（含周次关联），保留作息表与学期设置。
  /// ```sql
  /// DELETE FROM course_weeks;
  /// DELETE FROM courses;
  /// ```
  Future<void> resetCourses() => transaction(() async {
    await delete(courseWeeks).go();
    await delete(courses).go();
  });

  /// 清除：全部业务数据清空并恢复初始状态——
  /// 课程 / 周次清空，作息重填默认，学期设置回写默认值。
  /// ```sql
  /// DELETE FROM course_weeks;
  /// DELETE FROM courses;
  /// DELETE FROM periods;   INSERT INTO periods ...;          -- 重seed
  /// DELETE FROM settings;  INSERT INTO settings ...;         -- 回默认
  /// ```
  Future<void> clearAllData() => transaction(() async {
    await delete(courseWeeks).go();
    await delete(courses).go();
    await delete(periods).go();
    await delete(settings).go();
    await batch((b) => b.insertAll(periods, kDefaultPeriods));
    await batch((b) => b.insertAll(settings, kDefaultSettings));
  });

  /// 还原导入：整体覆盖式替换（课程 + 周次 + 作息 + 学期设置），全程一个事务。
  /// 任一步抛错即回滚，库保持原样——配合 backup 的「先校验后写」实现原子还原。
  /// ```sql
  /// DELETE FROM course_weeks/courses/periods/settings;
  /// INSERT INTO settings/periods ...;
  /// 逐门课 INSERT courses → id; INSERT course_weeks;
  /// ```
  Future<void> importBackup({
    required String startDay,
    required int totalWeeks,
    required List<PeriodRow> periodRows,
    required List<Course> courseList,
  }) => transaction(() async {
    await delete(courseWeeks).go();
    await delete(courses).go();
    await delete(periods).go();
    await delete(settings).go();
    await batch((b) => b.insertAll(settings, [
      SettingRow(key: 'start_day', value: startDay),
      SettingRow(key: 'total_weeks', value: '$totalWeeks'),
    ]));
    await batch((b) => b.insertAll(periods, periodRows));
    for (final c in courseList) {
      final id = await into(courses).insert(CoursesCompanion.insert(
        name: c.name, teacher: Value(c.teacher), location: Value(c.location),
        day: c.day, startSection: c.startSection,
        sectionCount: Value(c.sectionCount), color: Value(c.color),
      ));
      if (c.weeks.isNotEmpty) {
        await batch((b) => b.insertAll(
          courseWeeks, {for (final w in c.weeks.toSet()) CourseWeekRow(courseId: id, week: w)},
        ));
      }
    }
  });

  /// 提取完整课程数据
  /// ```sql
  /// SELECT * FROM courses WHERE id IN (...);
  /// SELECT * FROM course_weeks WHERE course_id IN (...);
  /// ```
  Future<List<Course>> _assemble(Set<int> ids) async {
    if (ids.isEmpty) return const [];
    final courseRows = await (select(courses)..where((t) => t.id.isIn(ids))).get();
    final weekRows = await (select(courseWeeks)..where((t) => t.courseId.isIn(ids))).get();
    return [
      for (final row in courseRows)
        Course(
          cid: '${row.id}', name: row.name, teacher: row.teacher,
          location: row.location, day: row.day,
          startSection: row.startSection, sectionCount: row.sectionCount,
          color: row.color,
          weeks: (weekRows.where((w) => w.courseId == row.id).map((w) => w.week).toList())..sort(),
        ),
    ];
  }

  /// 冲突查询（排除自身）
  Future<List<Course>> findConflicts(Course c, {int? excludeId}) async {
    final ph = List.generate(c.weeks.length, (_) => '?').join(',');
    final found = await customSelect(
      'SELECT DISTINCT c.id FROM courses c '
        'JOIN course_weeks cw ON cw.course_id = c.id '
        'WHERE c.day = ? AND cw.week IN ($ph) '
          'AND c.start_section <= ? '
          'AND c.start_section + c.section_count - 1 >= ?'
        '${excludeId != null ? ' AND c.id <> ?' : ''}',
      variables: [
        Variable<int>(c.day),
        ...c.weeks.map((w) => Variable<int>(w)),
        Variable<int>(c.endSection),
        Variable<int>(c.startSection),
        if (excludeId != null) Variable<int>(excludeId),
      ],
      readsFrom: {courses, courseWeeks},
    ).get();
    if (found.isEmpty) return const [];
    return _assemble(found.map((r) => r.read<int>('id')).toSet());
  }

  /// 周次越界查询：返回所有课程名及其越界周次列表
  Future<Map<String, List<int>>> coursesBeyondWeek(int maxWeek) async {
    final rows = await customSelect(
      'SELECT c.name AS name, cw.week AS week '
        'FROM course_weeks cw JOIN courses c ON c.id = cw.course_id '
        'WHERE cw.week > ? ORDER BY c.name, cw.week',
      variables: [Variable<int>(maxWeek)],
      readsFrom: {courses, courseWeeks},
    ).get();
    final map = <String, List<int>>{};
    for (final r in rows) {
      map.putIfAbsent(r.read<String>('name'), () => []).add(r.read<int>('week'));
    }
    return map;
  }

  /// 所有课程占用的最大结束节次（1 基）：缩减总节数时的越界校验。
  /// 等价 SQL：SELECT MAX(start_section + section_count - 1) FROM courses;
  Future<int> maxCourseEndSection() async {
    final rows = await select(courses).get();
    return rows.fold<int>(0, (m, c) => max<int>(m, c.startSection + c.sectionCount - 1));
  }

  /// 全量覆盖作息表：编辑页不落库，仅在退出「保存」时整表重写。
  /// ```sql
  /// DELETE FROM periods;
  /// INSERT INTO periods (idx, start_t, end_t, section) VALUES (?, ?, ?, ?), ...;
  /// ```
  Future<void> replaceAllPeriods(List<PeriodRow> rows) => transaction(() async {
    await delete(periods).go();
    await batch((b) => b.insertAll(periods, rows));
  });

  /// 载入全部课程，供作息编辑器的越界 / 漂移比对。
  Future<List<Course>> allCourses() async {
    final courseRows = await select(courses).get();
    if (courseRows.isEmpty) return const [];
    return _assemble(courseRows.map((r) => r.id).toSet());
  }

}

// 全局数据库实例
// 所有文件引用后直接使用 db 统一执行
final AppDatabase db = AppDatabase();
