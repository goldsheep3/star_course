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
///   section_count INTEGER NOT NULL DEFAULT 1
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

@DriftDatabase(tables: [Courses, CourseWeeks])
class AppDatabase extends _$AppDatabase {
  // driftDatabase() 会自动按平台选驱动：Android 用原生，Windows 用 sqlite3_flutter_libs
  AppDatabase() : super(driftDatabase(name: 'star_course'));

  @override
  int get schemaVersion => 1;

  // 版本演进留口子：以后加字段就在这写 ALTER TABLE，M5 演示用
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        // onUpgrade: (m, from, to) {
        //   // 例：if (from < 2) { await m.addColumn(courses, courses.colorIndex); }
        // },
      );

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

}