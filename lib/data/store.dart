import 'package:material_ui/material_ui.dart';
import 'db.dart';

/// 跨页共享的作息缓存（DB 是事实源，这里只做内存镜像 + 变更通知）。
///
/// - grid 页、settings 页都从这里读作息，并在 `addListener` 后随作息编辑自动重建；
/// - 作息编辑器退出「保存」写库后调用 [reload]，全端刷新。
/// - 与全局单例 `db` 同风格，切勿在页面 dispose 里销毁。
class PeriodStore extends ChangeNotifier {
  List<PeriodRow> _periods = const [];

  /// 当前作息（按 idx 升序）。渲染顺序即节次序号（1 基）。
  List<PeriodRow> get periods => _periods;

  int get count => _periods.length;

  bool _inited = false;

  /// 建库 seed + 载入。可重复调用（内部只在首次 seed）。
  Future<void> init() async {
    if (!_inited) {
      await db.seedPeriodsIfEmpty();
      _inited = true;
    }
    await reload();
  }

  /// 从库重读并通知监听者。
  Future<void> reload() async {
    _periods = await db.allPeriods();
    notifyListeners();
  }
}

// 全局作息单例，所有页面引用后统一读写
final PeriodStore periodStore = PeriodStore();

/// 全局数据版本：课程等数据发生「跨页变更」（如设置页重置）时 +1，
/// 课表页监听并重新查询当前周课程，避免 IndexedStack 常驻 State 显示陈旧数据。
final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);
