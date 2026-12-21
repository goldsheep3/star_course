# 星课程 (star_course)

> 课程设计实践作业产物，2026/12/21 完工。

一款使用 Flutter 开发的跨平台课程表应用，支持本地 SQLite 持久化、周视图课表管理、作息与学期自定义，以及 JSON 备份导入导出。

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](https://github.com/the-shop/mitnc/blob/main/LICENSE)

## 功能特性

- **周视图课表**：网格化课程表布局，固定周次表头，支持显示日期与作息时间、切换周次及当周高亮。
- **课程管理**：支持编辑模式下的增删改查、非连续周次选择、课程冲突检测与卡片颜色自定义；卡片自动展示课程名、`@地点`（支持教室缩写）与教师信息，空字段自动隐藏。
- **学期与作息设置**：可自定义学期起始日、总周数与作息时间表；保存作息与导入备份时自动校验节次连续性、时间重叠、顺序颠倒与跨天等异常。
- **备份与数据交换**：支持 JSON 格式导入导出，兼容 `AstrbotPluginCourses`；区分移动端与桌面端导出方式，未指定颜色的课程按名称自动分配一致配色，并支持清除与重置。
- **启动容错**：启动时异步加载数据库配置，支持加载指示、超时处理与失败重试。

## 技术栈

- **框架**：Flutter / Dart
- **本地数据库**：Drift (SQLite)
- **文件选择**：`file_picker`
- **已适配平台**：Android、Windows

## 本地开发

```bash
# 获取依赖
flutter pub get

# 运行应用
flutter run

# 运行测试
flutter test
```

## 项目结构

```text
lib/
├── main.dart               # 应用入口与启动加载页 (StartupPage)
├── data/
│   ├── backup.dart         # JSON 备份解析与导出逻辑
│   ├── backup_file.dart    # 跨平台备份文件保存封装
│   ├── config.dart         # 课表配置加载与常量
│   ├── course.dart         # 课程数据模型
│   ├── db.dart             # Drift 数据库定义
│   ├── period_times.dart   # 作息时间格式化与校验
│   └── store.dart          # 数据访问层
└── ui/
    ├── grid.dart           # 课表网格与课程卡片 (CourseCardText)
    ├── home_shell.dart     # 主界面框架
    ├── periods_editor.dart # 作息时间编辑页
    └── settings.dart       # 设置、学期管理与备份导入导出页
test/                       # 启动页、作息校验、备份与卡片组件测试

```

## 仓库地址

https://github.com/goldsheep3/star_course
