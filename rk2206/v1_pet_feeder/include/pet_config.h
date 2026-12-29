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

#ifndef __PET_CONFIG_H
#define __PET_CONFIG_H

/* ==================== 板间通信模式 ==================== */
#define CFG_LINK_UDP             1
#define CFG_LINK_UART            2
#define CFG_LINK_MODE            CFG_LINK_UART
#define CFG_LINK_UART_BAUD       38400
#define CFG_LINK_HB_MS           2000
#define CFG_LINK_UART_BUF_SIZE   257

/* ==================== 板间 UDP（STM32 -> RK2206） ==================== */
#define CFG_LOCAL_UDP_PORT         6666    /* RK2206 UDP 监听端口 */
#define CFG_UDP_BUF_SIZE           257     /* 单包 <=256 字节 + '\0' */
#define CFG_UDP_RECV_TIMEOUT_MS    1000    /* recvfrom 超时，避免永久阻塞 */

/* ==================== 链路健康判定 ==================== */
#define CFG_LINK_OFFLINE_MS        5000    /* 5s 无包 -> online=0 */

/* ==================== 云端 MQTT（华为云 IoTDA） ==================== */
#define CFG_CLOUD_PERIOD_MS        6000    /* 属性上报周期 */
#define CFG_CLOUD_PORT             1883    /* 明文（实验环境） */
#define CFG_CLOUD_KEEPALIVE        60      /* MQTT keepalive 秒 */

/* MQTT 断线重连退避（ms） */
#define CFG_MQTT_BACKOFF_MIN_MS    2000
#define CFG_MQTT_BACKOFF_MAX_MS    8000

/* ==================== 线程栈（字节） ==================== */
#define CFG_WIFI_STACK_SIZE        4096
#define CFG_LINK_STACK_SIZE        8192
#define CFG_CLOUD_STACK_SIZE       12288   /* paho 调用较深，<8KB 会栈溢出 */
#define CFG_MAIN_STACK_SIZE        4096

/* ==================== 线程优先级 ==================== */
#define CFG_WIFI_PRIO              20
#define CFG_LINK_PRIO              22
#define CFG_CLOUD_PRIO             24
#define CFG_MAIN_PRIO              26

/* ==================== 看门狗 / 心跳 ==================== */
#define CFG_WATCHDOG_SEC           20
#define CFG_HEARTBEAT_MS           60000   /* 60s 打印一次统计 */

/* ==================== 日志级别：0=ERR 1=INFO 2=DEBUG ==================== */
#define CFG_LOG_LEVEL              1

#endif /* __PET_CONFIG_H */
