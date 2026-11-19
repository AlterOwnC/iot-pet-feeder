// 域名推导逻辑的单元测试。
//
// 推导错了会直接导致 404/401，而且很难从报错里看出来，所以单独覆盖。

import 'package:flutter_test/flutter_test.dart';
import 'package:pet_feeder_flutter_app/services/endpoint_resolver.dart';

void main() {
  group('EndpointResolver 独立实例', () {
    const deviceHost =
        'a7d8836066.st1.iotda-device.cn-south-1.myhuaweicloud.com';

    test('设备侧域名换成应用侧域名', () {
      expect(
        EndpointResolver.deriveAppEndpoint(deviceHost),
        'a7d8836066.st1.iotda-app.cn-south-1.myhuaweicloud.com',
      );
    });

    test('前缀即 Instance-Id', () {
      expect(EndpointResolver.deriveInstanceId(deviceHost), 'a7d8836066');
    });
  });

  group('EndpointResolver 基础版', () {
    const deviceHost = 'iotda-device.cn-south-1.myhuaweicloud.com';

    test('设备侧换成 iotda 域名（不是 iotda-app）', () {
      expect(
        EndpointResolver.deriveAppEndpoint(deviceHost),
        'iotda.cn-south-1.myhuaweicloud.com',
      );
    });

    test('基础版不需要 Instance-Id', () {
      expect(EndpointResolver.deriveInstanceId(deviceHost), isNull);
    });
  });

  group('EndpointResolver 输入清洗', () {
    test('带协议、端口、路径、大小写、空格都能处理', () {
      const messy =
          '  HTTPS://A7D8836066.ST1.IOTDA-DEVICE.CN-SOUTH-1.MYHUAWEICLOUD.COM:8883/foo  ';
      expect(
        EndpointResolver.deriveAppEndpoint(messy),
        'a7d8836066.st1.iotda-app.cn-south-1.myhuaweicloud.com',
      );
      expect(EndpointResolver.deriveInstanceId(messy), 'a7d8836066');
    });

    test('空值与非法值返回 null 而不是抛异常', () {
      expect(EndpointResolver.deriveAppEndpoint(''), isNull);
      expect(EndpointResolver.deriveAppEndpoint(null), isNull);
      expect(EndpointResolver.deriveAppEndpoint('example.com'), isNull);
      expect(EndpointResolver.deriveInstanceId(''), isNull);
    });
  });
}
