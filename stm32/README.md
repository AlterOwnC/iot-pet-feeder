# stm32 — 传感器采集与执行器控制（STM32F103C8T6）

FreeRTOS + 三路传感器 + 0.96" OLED + ESP8266-01S（AT 固件）。采集温湿度、大气压、料桶重量、水位，
通过 ESP8266 以 **UDP** 每秒上报一帧给 RK2206，同时接收 RK2206 下发的指令开关执行器。

编译状态：Keil MDK V5.06（ARMCC），0 Error / 0 Warning，Code 约 23.2KB，RAM 15.6KB / 20KB。

## 接线

| 模块 | 模块引脚 | 接到 STM32 | 备注 |
|---|---|---|---|
| AHT20 + BMP280 | VCC | **3.3V** | 不要接 5V：模块上拉电阻会把 PB6/PB7 拉到 5V，OLED 也挂在这条总线上 |
| AHT20 + BMP280 | SCL / SDA | **PB6 / PB7** | 与 OLED 共用 I2C |
| HX711 | VCC | **5V** | 5V 激励，信号幅度更大 |
| HX711 | SCK / DOUT | **PB12 / PB13** | PB13 是 5V 容忍（FT）引脚，5V 输出不会烧 MCU |
| 水位传感器 | VCC | **3.3V** | PA0 不耐 5V，必须 3.3V 供电 |
| 水位传感器 | AO | **PA0** | ADC1_IN0 |
| ESP8266-01S | TXD / RXD | **PB11 / PB10** | 交叉连接（USART3） |
| ESP8266-01S | CH_PD (EN) | **3.3V**（串 10kΩ） | 不拉高模块不工作，最容易漏的一根 |
| ESP8266-01S | GPIO0 | 悬空或 3.3V | 接 GND 会进下载模式 |

HX711 与 ESP8266 都必须和单片机**共地**。ESP8266 峰值电流 300mA 以上，建议单独 3.3V 供电。

## 目录结构

```
App/          应用层：app_init / app_sensor / app_data / app_display / app_net / app_cmd
BSP/          板级驱动：AHT20、BMP280、HX711、水位 ADC、I2C、USART1、USART3
OLED/         0.96" OLED 驱动（中景园库）
Core/         CubeMX 生成的 HAL 初始化与中断
Drivers/      STM32F1 HAL 与 CMSIS
Middlewares/  FreeRTOS
MDK-ARM/      Keil 工程（.uvprojx / .uvoptx / 启动文件）
py/           联调脚本：udp_receiver.py（PC 端收 STM32 数据）、udp_sender.py（模拟 RK2206 下发）
```

## 编译与烧录

1. Keil 打开 `MDK-ARM/cat_feeder_stm32.uvprojx`；
2. 编译（F7），下载（F8）；
3. 调试串口 USART1（PA9 / 115200），可看到 ESP8266 的 AT 交互全过程。

编译产物（`.o/.axf/.hex` 等）已在 `.gitignore` 中排除，克隆后需重新编译。

## 网络配置

WiFi 与 UDP 目标地址不在 `app_config.h` 的默认值里写死，有两种填法：

**方式一（最简单）**：直接改 `App/app_config.h` 第 7 节的 `APP_WIFI_SSID` / `APP_WIFI_PASSWORD` /
`APP_UDP_TARGET_IP`，把 `YOUR_WIFI_SSID` 这类占位符替换掉。

**方式二（保持主配置干净）**：把真值写进 `App/app_net_local.h`（已在 `.gitignore` 中），
再在 Keil 的 `Options for Target → C/C++ → Define` 里加上 `APP_NET_LOCAL`。

> 注意：ARMCC 5 不支持 `__has_include`，所以只能用 `#ifdef APP_NET_LOCAL` 这种宏开关判定，
> 不能靠"文件是否存在"自动切换。不定义该宏时一律使用占位符，工程照样能编译通过。

`APP_UDP_TARGET_IP` 填运行 `py/udp_receiver.py` 那台电脑的 IPv4 地址（手机热点下通常是 `x.x.x.1`）。

## 标定

- **重量**：`APP_HX711_COUNTS_PER_GRAM` 默认 430。放已知重物，读 OLED 显示值，
  新系数 = 原系数 × 显示值 ÷ 真实值。
- **水位**：`APP_WATER_ADC_DRY`（探头离水）/ `APP_WATER_ADC_WET`（完全浸没）两个端点值，
  把 `APP_WATER_SHOW_RAW` 设为 1 可同时显示原始 ADC 便于读数。

所有可调项都在 `App/app_config.h`。

## 联调脚本

```bash
python py/udp_receiver.py --bind 192.168.x.x   # PC 端接收 STM32 上报
python py/udp_sender.py 192.168.x.x 10         # 模拟 RK2206 下发 10 条指令
```
