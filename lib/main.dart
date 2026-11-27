import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "星课程·课程表",
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark
        ),
      ),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
      home: const CourseGridPage()
    );
  }
}

class CourseGridPage extends StatelessWidget {
  const CourseGridPage({super.key});

  static const int rowCount = 12;
  static const int columnCount = 7;
  static const List<String> weekDays = [
    "周一", "周二", "周三", "周四", "周五", "周六", "周日"
  ];
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("星课程·课程表"),),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 32),
                ...weekDays.map((day) => Expanded(
                  child: Center(child: Text(day, style: Theme.of(context).textTheme.labelMedium))
                ))
              ]
            ),
            ...List.generate(rowCount, (rowIndex) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 32,
                      child: Center(
                        child: Text(
                          "${rowIndex + 1}",
                          style: Theme.of(context).textTheme.labelSmall
                        )
                      )
                    ),
                    ...List.generate(columnCount, (columnIndex) {
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _CourseCell(row: rowIndex, column: columnIndex)
                        )
                      );
                    })
                  ]
                )
              );
            })
          ]
        )
      )
    );
  }
}

class _CourseCell extends StatelessWidget {
  final int row;
  final int column;

  const _CourseCell({
    required this.row,
    required this.column,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      height: 72,
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        '${row + 1}-${column + 1}',
        style: TextStyle(
          color: colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}