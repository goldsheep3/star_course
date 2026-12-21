String formatPeriodTime(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

/// 按全天节次顺序检查，前一节结束时可以立即开始下一节。
String? validatePeriodRanges(List<({int startMin, int endMin})> periods) {
  for (var i = 0; i < periods.length; i++) {
    final current = periods[i];
    if (current.startMin < 0 ||
        current.endMin >= 24 * 60 ||
        current.startMin >= current.endMin) {
      return '第${i + 1}节时间无效，请确保开始和结束在同一天，且结束晚于开始。';
    }
    if (i == 0) continue;
    final previous = periods[i - 1];
    if (current.startMin < previous.endMin) {
      final reason = current.endMin <= previous.startMin ? '时间顺序颠倒' : '时间重叠';
      return '第$i节（${formatPeriodTime(previous.startMin)}–${formatPeriodTime(previous.endMin)}）与'
          '第${i + 1}节（${formatPeriodTime(current.startMin)}–${formatPeriodTime(current.endMin)}）'
          '$reason，请将第${i + 1}节的开始时间调整至 ${formatPeriodTime(previous.endMin)} 或之后。';
    }
  }
  return null;
}
