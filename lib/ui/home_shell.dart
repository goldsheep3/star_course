import 'package:material_ui/material_ui.dart';
import 'grid.dart';
import 'data.dart';
import 'settings.dart';


class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack：三个页面都保持构建状态，切 tab 不丢滚动位置/编辑模式
      body: IndexedStack(
        index: _tab,
        children: const [
          CourseGridPage(),
          SettingsPage(),
          DataPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: '课表'),
          NavigationDestination(icon: Icon(Icons.tune_outlined), label: '设置'),
          NavigationDestination(icon: Icon(Icons.swap_vert_outlined), label: '数据'),
        ],
      ),
    );
  }
}
