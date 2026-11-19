/*
 * Copyright (c) 2024 iSoftStone Education Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

#ifndef __APP_STATE_H
#define __APP_STATE_H

#include <stdint.h>

/*
 * 共享快照与跨模块状态（单向依赖：其余模块 -> app_state）。
 * 读写 g_sensor / 对端地址时必须在 g_state_mutex 保护下进行。
 */

typedef struct {
    uint16_t seq;           /* 上行帧序号（回绕，用于丢包统计） */
    int16_t  temp_x10;      /* 温度，0.1℃ */
    uint16_t humi_x10;      /* 湿度，0.1%RH */
    uint32_t press_x10;     /* 气压，0.1hPa */
    int32_t  weight_g;      /* 余粮净重，g */
    uint8_t  water_pct;     /* 水位百分比 0~100 */
    uint8_t  valid_mask;    /* 本次有效字段掩码（预留） */
    uint32_t last_rx_ms;    /* 最后一次收包时刻（tick->ms） */
    uint8_t  online;        /* 板间链路在线标志 */
    uint32_t rx_ok;         /* 累计收包 */
    uint32_t rx_drop;       /* 累计丢包（seq 差值） */
    uint32_t rx_bad;        /* 累计坏包 */
    uint16_t last_ack_id;   /* 最近一次 ACK 的命令 id */
    uint8_t  last_ack_ok;   /* 最近一次 ACK 结果 */
} sensor_state_t;

extern sensor_state_t g_sensor;
extern unsigned int    g_state_mutex;

/* 跨模块全局标志/计数 */
extern unsigned int g_wifi_ready;    /* WiFi 已连并拿到 IP */
extern int          g_rssi;          /* WiFi 信号强度 */
extern unsigned int g_mqtt_ok;       /* MQTT 已连接 */
extern unsigned int g_feed_count;    /* 今日投喂次数 */
extern unsigned int g_cmd_id;        /* 下行命令自增 id */

void app_state_init(void);

#endif /* __APP_STATE_H */
