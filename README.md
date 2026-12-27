# 智能宠物喂食机（RK2206 + STM32 + Flutter）

毕业设计项目。三部分协同：STM32 采集传感器并驱动执行器，RK2206 做协议转换把数据送上华为云，
手机 App 直接读云端数据并远程下发控制命令。

## 系统架构

```
┌──────────────────┐   UDP:6666    ┌────────────────────┐   MQTT:1883   ┌───────────────┐
│  STM32F103C8T6   │ ────────────► │  RK2206 通晓开发板  │ ────────────► │ 华为云 IoTDA  │
│  AHT20 / BMP280  │               │  OpenHarmony 3.0   │               │ 属性 / 命令    │
│  HX711 / 水位     │ ◄──────────── │  UDP ↔ MQTT 桥      │ ◄──────────── │               │
│  OLED / 执行器    │   UDP:8888    └────────────────────┘  commands/#   └───────┬───────┘
└──────────────────┘                                                           │ HTTPS
                                                                       ┌───────▼───────┐
                                                                       │  Flutter App  │
                                                                       └───────────────┘
```

## 目录

| 目录 | 内容 | 技术栈 |
|---|---|---|
| `rk2206/` | 主控应用：收传感器帧、上报云平台、转发命令、SDK 同步与编译脚本 | C / OpenHarmony 3.0 LTS / liteos_m |
| `stm32/` | 采集与执行：四路传感器 + OLED + ESP8266 | C / FreeRTOS / STM32 HAL |
| `flutter_app/` | 手机端：数据展示与远程控制 | Dart / Flutter 3 |
| `rk2206_sdk/`（仅本地） | OpenHarmony 3.0 LTS 完整编译环境，已在 `.gitignore` 中排除 | Docker 编译 |

## 数据流

1. STM32 每秒把 `{"v":1,"seq":..,"temp":..,"humi":..,"press":..,"weight":..,"water":..}` 用 UDP 发给 RK2206:6666；
2. RK2206 每 6 秒汇总上报华为云 IoTDA 的 `sys/properties/report`；
3. App 通过 IAM 换取 Token 后读取设备属性，展示在仪表盘；
4. App 下发 `CMD` / `FAN` → 云平台 → RK2206 收到 `sys/commands/#` → 转成 UDP `{"cmd":"feed","n":1}` 发到 STM32:8888；
5. RK2206 连续 5 秒收不到数据帧，即把设备标记为离线。

## 快速开始

各子项目的详细步骤（接线表、编译命令、参数标定）见对应目录下的 README：

- [`rk2206/README.md`](rk2206/README.md) —— 需要先获取 OpenHarmony 3.0 LTS SDK（见下方说明）
- [`stm32/README.md`](stm32/README.md) —— Keil MDK 打开 `MDK-ARM/cat_feeder_stm32.uvprojx`
- [`flutter_app/README.md`](flutter_app/README.md) —— `flutter pub get` 后直接运行

## 凭据与本地配置

仓库里没有任何真实账号信息，三处都是占位符，按下面的方式填自己的值：

| 文件 | 需要填什么 | 生效方式 |
|---|---|---|
| `rk2206/v1_pet_feeder/include/pet_secrets.h` | WiFi、华为云设备凭据 | 在 `include/` 下新建 `pet_secrets_local.h`，编译时自动加载 |
| `stm32/App/app_config.h` | WiFi、UDP 目标地址 | 直接改占位符；或写 `App/app_net_local.h` 并在 Keil 的 Define 里加 `APP_NET_LOCAL` |
| `flutter_app/lib/dev_defaults.dart` | IAM 账号、设备 ID、实例域名 | 直接改占位符；或在 App「接入设置」页填一次，加密存进 Keystore |

`pet_secrets_local.h` 与 `app_net_local.h` 已在 `.gitignore` 中，不会误提交。

## 多机协作：只同步其中一个项目

三个项目在同一个仓库里，但日常可以只操作其中一个子目录——`git add` 的路径决定提交范围，
不同目录的改动天然不会冲突。

```bash
git clone https://github.com/<你的账号>/iot-pet-feeder.git

# 只提交 stm32 的改动，rk2206 / flutter_app 的未完成改动不会被带上去
git add stm32/
git commit -m "fix(stm32): HX711 去皮逻辑"
git push
```

如果某台机器只想落地其中一个项目：

```bash
git clone --filter=blob:none --sparse https://github.com/<你的账号>/iot-pet-feeder.git
cd iot-pet-feeder
git sparse-checkout set stm32      # 磁盘上只检出 stm32/
git sparse-checkout add flutter_app # 需要时再加回来
```

## 仓库不包含的内容

- **OpenHarmony 完整 SDK 源码树**（课程方提供，约 3 万个文件、数百 MB）：本仓库只放应用层代码和两个必须改动的 SDK 覆盖文件，
  接入方式见 `rk2206/README.md`。SDK 请自行获取 OpenHarmony 3.0 LTS 与 `vendor/isoftstone/rk2206` 厂商包。
- **编译产物**：Keil 的 `.o/.axf/.hex`、Flutter 的 `build/` 与 `.dart_tool/`，克隆后需重新编译。

## 致谢

RK2206 通晓开发板的 SDK 与示例代码来自 iSoftStone Education，遵循 Apache-2.0 许可。
