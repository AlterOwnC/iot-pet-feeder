# flutter_app — 手机端 App

Flutter 客户端，直接调华为云 IoTDA 的应用侧 API（IAM 鉴权 → X-Auth-Token），
读取设备属性并在仪表盘展示，同时可以下发命令远程控制喂食机执行器，不经过 RK2206 中转。

## 功能

- 仪表盘：温湿度、大气压、料桶重量、水位、在线状态，支持下拉刷新
- 远程控制：下发 `CMD` 服务、`FAN` 参数驱动执行器
- 接入设置：填写华为云 IAM 账号、设备 ID、实例域名，保存后加密存进系统 Keystore
- 凭据自动续期：Token 距过期不足 10 分钟时主动重新鉴权

## 环境

- Flutter 3.x（`environment: sdk ^3.14.0`）
- 依赖：`http`、`flutter_secure_storage`

```bash
flutter pub get
flutter run
```

首次启动会进入「接入设置」页，需要填：

| 字段 | 取值位置 |
|---|---|
| IAM 域名 / 用户名 / 密码 | 华为云「我的凭证 → API 凭证」 |
| 设备 ID | IoTDA 控制台 → 设备详情 |
| 应用侧域名 | 独立实例为 `{实例ID}.st1.iotda-app.{region}.myhuaweicloud.com` |

密码只存在本机 Keystore，不写进代码，也不随仓库分发。

## 产品模型

App 里的字段名必须和云平台产品模型完全一致，定义集中在 `lib/config.dart`：

- 服务 ID：`data`
- 属性：`humi`、`temp`、`bmp`
- 命令：`CMD`，参数 `FAN`

改产品模型时同步改 `config.dart` 即可。

## 代码结构

```
lib/
├── main.dart              入口与路由
├── config.dart            云平台参数与产品模型字段名（非敏感）
├── dev_defaults.dart      默认凭据模板（只有占位符）
├── models/                credentials / device_status / shadow_snapshot
├── pages/                 dashboard_page / settings_page
└── services/
    ├── iam_auth.dart          IAM 换 Token
    ├── iotda_api.dart         属性查询与命令下发
    ├── credential_store.dart  Keystore 读写
    ├── endpoint_resolver.dart 域名推导
    └── api_exception.dart     错误封装
```

## 备注

- 命令超时设为 35 秒：平台同步命令实测约 20 秒才返回，客户端先超时会把"设备未回执"误报成网络异常。
- 独立实例需要 `Instance-Id` 请求头，共享实例不要带（带了会返回 403 IOTDA.000021）。
