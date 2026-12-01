/// 展示层格式化工具，集中放这里避免各页面各写一套。
class Fmt {
  Fmt._();

  /// 数值：整数不带小数点，小数保留一位；null 显示 --
  static String num0(double? value) {
    if (value == null) return '--';
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  static String num1(double? value) {
    if (value == null) return '--';
    return value.toStringAsFixed(1);
  }

  static String clock(DateTime? time) {
    if (time == null) return '--';
    return '${_two(time.hour)}:${_two(time.minute)}';
  }

  static String clockSec(DateTime? time) {
    if (time == null) return '--';
    return '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';
  }

  static String monthDay(DateTime time) => '${time.month}月${time.day}日';

  static String weekday(DateTime time) {
    const names = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return names[time.weekday - 1];
  }

  /// 相对日期：今天 / 昨天 / 8月12日
  static String dayLabel(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(time.year, time.month, time.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return '今天';
    if (diff == 1) return '昨天';
    if (diff == 2) return '前天';
    return monthDay(time);
  }

  /// 倒计时：2h 14m / 8m / 已到点
  static String countdown(Duration d) {
    if (d.isNegative || d.inSeconds <= 0) return '已到点';
    if (d.inHours >= 1) {
      return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    }
    if (d.inMinutes >= 1) return '${d.inMinutes}m';
    return '${d.inSeconds}s';
  }

  /// 距今多久：刚刚 / 3 分钟前 / 2 小时前
  static String ago(DateTime? time) {
    if (time == null) return '尚未同步';
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 30) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    return '${diff.inDays} 天前';
  }

  /// 按小时给问候语
  static String greeting([DateTime? now]) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 5) return '夜深了';
    if (hour < 11) return '早上好';
    if (hour < 13) return '中午好';
    if (hour < 18) return '下午好';
    return '晚上好';
  }

  /// 生日转月龄描述：4 个月 / 1 岁 2 个月
  static String ageLabel(DateTime? birth) {
    if (birth == null) return '未填写';
    final now = DateTime.now();
    var months = (now.year - birth.year) * 12 + now.month - birth.month;
    if (now.day < birth.day) months -= 1;
    if (months < 0) return '未填写';
    if (months < 12) return '$months 个月';
    final years = months ~/ 12;
    final rest = months % 12;
    return rest == 0 ? '$years 岁' : '$years 岁 $rest 个月';
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
