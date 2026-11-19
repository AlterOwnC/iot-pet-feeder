// 影子数据解析的单元测试。
//
// 这类解析最容易出错（字段类型可能是数字/字符串/布尔混杂），
// 用真实接口返回的结构做断言，比保留模板里的计数器测试更有价值。

import 'package:flutter_test/flutter_test.dart';
import 'package:pet_feeder_flutter_app/models/shadow_snapshot.dart';

void main() {
  group('ShadowSnapshot.fromJson', () {
    test('解析 data 服务下的三个属性与风扇期望值', () {
      final json = {
        'device_id': 'demo_device',
        'shadow': [
          {
            'service_id': 'data',
            'desired': {
              'properties': {'FAN': true},
              'event_time': '20261118T012000Z',
            },
            'reported': {
              'properties': {'humi': 45, 'temp': 23.5, 'bmp': '101.3'},
              'event_time': '20261118T011500Z',
            },
            'version': 7,
          }
        ],
      };

      final snapshot = ShadowSnapshot.fromJson(json);

      expect(snapshot.humi, 45);
      expect(snapshot.temp, 23.5);
      expect(snapshot.bmp, 101.3);
      expect(snapshot.fanDesired, isTrue);
      expect(snapshot.fanState, isTrue);
      expect(snapshot.version, 7);
      expect(snapshot.hasSensorData, isTrue);
    });

    test('属性为字符串、布尔为 1 时也能解析', () {
      final json = {
        'shadow': [
          {
            'service_id': 'data',
            'desired': {
              'properties': {'FAN': '1'},
            },
            'reported': {
              'properties': {'humi': '60', 'temp': '18', 'bmp': 1000},
            },
          }
        ],
      };

      final snapshot = ShadowSnapshot.fromJson(json);

      expect(snapshot.humi, 60);
      expect(snapshot.temp, 18);
      expect(snapshot.fanDesired, isTrue);
      expect(snapshot.fanState, isTrue);
    });

    test('影子为空时返回空快照且不抛异常', () {
      final snapshot = ShadowSnapshot.fromJson({'shadow': []});

      expect(snapshot.hasSensorData, isFalse);
      expect(snapshot.fanState, isFalse);
      expect(snapshot.humi, isNull);
    });

    test('服务名不匹配时退化为第一条，避免整页空白', () {
      final json = {
        'shadow': [
          {
            'service_id': 'other',
            'reported': {
              'properties': {'temp': 30},
            },
          }
        ],
      };

      final snapshot = ShadowSnapshot.fromJson(json);
      expect(snapshot.temp, 30);
    });
  });
}
