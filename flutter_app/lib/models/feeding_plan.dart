import 'dart:convert';

/// 一条定时喂食计划。
///
/// 计划由 App 本地执行（前台定时器），不写入设备。这样即使云端产品模型
/// 没有"定时"服务也能演示完整流程，同时不虚构设备能力。
class FeedingPlan {
  const FeedingPlan({
    required this.id,
    required this.hour,
    required this.minute,
    required this.portions,
    required this.weekdays,
    this.enabled = true,
  });

  final String id;
  final int hour;
  final int minute;
  final int portions;

  /// 1 = 周一 … 7 = 周日
  final Set<int> weekdays;
  final bool enabled;

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  int get minutesOfDay => hour * 60 + minute;

  /// 每周七天全选时显示「每天」，工作日显示「工作日」，否则列出星期
  String get repeatLabel {
    if (weekdays.length == 7) return '每天';
    if (weekdays.length == 5 &&
        weekdays.containsAll(const {1, 2, 3, 4, 5})) {
      return '工作日';
    }
    if (weekdays.length == 2 && weekdays.containsAll(const {6, 7})) {
      return '周末';
    }
    if (weekdays.isEmpty) return '不重复';
    const names = ['一', '二', '三', '四', '五', '六', '日'];
    final sorted = weekdays.toList()..sort();
    return sorted.map((d) => '周${names[d - 1]}').join(' ');
  }

  FeedingPlan copyWith({
    int? hour,
    int? minute,
    int? portions,
    Set<int>? weekdays,
    bool? enabled,
  }) {
    return FeedingPlan(
      id: id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      portions: portions ?? this.portions,
      weekdays: weekdays ?? this.weekdays,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'portions': portions,
        'weekdays': weekdays.toList()..sort(),
        'enabled': enabled,
      };

  factory FeedingPlan.fromJson(Map<String, dynamic> json) {
    final raw = json['weekdays'];
    return FeedingPlan(
      id: (json['id'] ?? '').toString(),
      hour: _int(json['hour']),
      minute: _int(json['minute']),
      portions: _int(json['portions'], fallback: 1),
      weekdays: raw is List
          ? raw.map(_int).where((d) => d >= 1 && d <= 7).toSet()
          : <int>{1, 2, 3, 4, 5, 6, 7},
      enabled: json['enabled'] != false,
    );
  }

  static int _int(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? fallback;
  }

  static String encodeAll(List<FeedingPlan> plans) =>
      jsonEncode(plans.map((p) => p.toJson()).toList());

  static List<FeedingPlan> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) => FeedingPlan.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
