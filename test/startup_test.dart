import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:star_course/main.dart';

void main() {
  testWidgets('读取配置超时后可以重试，读取失败时显示提示', (tester) async {
    var attempts = 0;
    Future<void> load() {
      attempts++;
      if (attempts == 1) return Completer<void>().future;
      return Future.error(StateError('database unavailable'));
    }

    await tester.pumpWidget(MaterialApp(home: StartupPage(load: load)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pump();
    await tester.pump();
    expect(attempts, 2);
    expect(find.text('暂时无法读取课表，请重试'), findsOneWidget);
  });
}
