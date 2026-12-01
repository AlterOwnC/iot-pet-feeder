import 'dart:convert';

/// 事件类型。决定时间线上圆点的颜色与图标。
enum EventKind {
  feedManual,
  feedScheduled,
  dryOn,
  dryOff,
  lowBowl,
  lowWater,
  deviceOnline,
  deviceOffline,
  error;

  String get label {
    switch (this) {
      case EventKind.feedManual:
        return '手动投喂';
      case EventKind.feedScheduled:
        return '定时投喂';
      case EventKind.dryOn:
        return '开始干燥';
      case EventKind.dryOff:
        return '结束干燥';
      case EventKind.lowBowl:
        return '余粮不足';
      case EventKind.lowWater:
        return '水位偏低';
      case EventKind.deviceOnline:
        return '设备上线';
      case EventKind.deviceOffline:
        return '设备离线';
      case EventKind.error:
        return '异常';
    }
  }

  bool get isFeed =>
      this == EventKind.feedManual || this == EventKind.feedScheduled;

  bool get isAlert =>
      this == EventKind.lowBowl ||
      this == EventKind.lowWater ||
      this == EventKind.error ||
      this == EventKind.deviceOffline;

  static EventKind parse(String? name) {
    return EventKind.values.firstWhere(
      (e) => e.name == name,
      orElse: () => EventKind.error,
    );
  }
}

/// 一条喂食/告警记录。
class FeedEvent {
  const FeedEvent({
    required this.id,
    required this.time,
    required this.kind,
    this.portions = 0,
    this.detail = '',
  });

  final String id;
  final DateTime time;
  final EventKind kind;
  final int portions;
  final String detail;

  String get title {
    if (kind.isFeed && portions > 0) {
      return '${kind.label} $portions 份';
    }
    return kind.label;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'time': time.toIso8601String(),
        'kind': kind.name,
        'portions': portions,
        'detail': detail,
      };

  factory FeedEvent.fromJson(Map<String, dynamic> json) {
    return FeedEvent(
      id: (json['id'] ?? '').toString(),
      time: DateTime.tryParse((json['time'] ?? '').toString()) ??
          DateTime.now(),
      kind: EventKind.parse(json['kind']?.toString()),
      portions: json['portions'] is num
          ? (json['portions'] as num).toInt()
          : int.tryParse('${json['portions']}') ?? 0,
      detail: (json['detail'] ?? '').toString(),
    );
  }

  static String encodeAll(List<FeedEvent> events) =>
      jsonEncode(events.take(200).map((e) => e.toJson()).toList());

  static List<FeedEvent> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) => FeedEvent.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.time.compareTo(a.time));
    } catch (_) {
      return const [];
    }
  }
}
