import 'package:material_ui/material_ui.dart';

import 'data/db.dart';
import 'data/config.dart';
import 'ui/home_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '星课程',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
        ),
      ),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
      home: StartupPage(load: _loadSettings),
    );
  }
}

Future<void> _loadSettings() async {
  await ScheduleConfig.loadFromDb(db);
}

class StartupPage extends StatefulWidget {
  const StartupPage({super.key, required this.load});
  final Future<void> Function() load;

  @override
  State<StartupPage> createState() => _StartupPageState();
}

class _StartupPageState extends State<StartupPage> {
  late Future<bool> _loading = _load();

  Future<bool> _load() async {
    try {
      await widget.load().timeout(const Duration(seconds: 15));
      return true;
    } catch (error, stack) {
      debugPrint('加载课表配置失败: $error\n$stack');
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.data == true) return const HomeShell();
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('暂时无法读取课表，请重试'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => setState(() {
                    _loading = _load();
                  }),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
