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

#include <stdio.h>

#include "los_task.h"
#include "los_mux.h"
#include "ohos_init.h"
#include "iot_watchdog.h"

#include "pet_config.h"
#include "pet_secrets.h"
#include "app_state.h"
#include "net_wifi.h"
#include "link_udp.h"
#include "cloud_mqtt.h"

/* 主循环：看门狗喂狗 + 60s 心跳日志（禁止在中断里喂狗） */
static void main_loop(void *arg)
{
    uint32_t last_hb = 0;

    (void)arg;

    printf("[main] pet feeder v1.0 boot\n");
#if (CFG_LINK_MODE == CFG_LINK_UART)
    printf("[main] link=UART(EUART0_M0@%d)\n", CFG_LINK_UART_BAUD);
#else
    printf("[main] link=UDP(%d)\n", CFG_LOCAL_UDP_PORT);
#endif
    printf("[main] host=%s dev=%.8s...\n", CFG_IOTDA_HOST, CFG_DEVICE_ID);

    while (1) {
        IoTWatchDogKick();

        uint32_t now = (uint32_t)LOS_Tick2MS((UINT32)LOS_TickCountGet());
        if (now - last_hb >= CFG_HEARTBEAT_MS) {
            sensor_state_t s;
            last_hb = now;
            LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
            s = g_sensor;
            LOS_MuxPost(g_state_mutex);
            printf("[main] rx=%u drop=%u bad=%u online=%d wifi=%u mqtt=%u\n",
                   s.rx_ok, s.rx_drop, s.rx_bad, s.online,
                   g_wifi_ready, g_mqtt_ok);
        }

        LOS_Msleep(1000);
    }
}

/* 创建线程（失败只打印，不阻塞） */
static void create_task(char *name, void (*entry)(void *), UINT32 stack, UINT16 prio)
{
    UINT32 id = 0;
    TSK_INIT_PARAM_S task = {0};
    UINT32 ret;

    task.pfnTaskEntry = (TSK_ENTRY_FUNC)entry;
    task.uwStackSize = stack;
    task.pcName = name;
    task.usTaskPrio = prio;

    ret = LOS_TaskCreate(&id, &task);
    if (ret != LOS_OK) {
        printf("[main] create %s fail 0x%x\n", name, ret);
    }
}

void pet_feeder_entry(void)
{
    app_state_init();
    IoTWatchDogEnable(CFG_WATCHDOG_SEC);

    create_task("wifi_task", wifi_task_entry, CFG_WIFI_STACK_SIZE, CFG_WIFI_PRIO);
    create_task("link_task", link_task_entry, CFG_LINK_STACK_SIZE, CFG_LINK_PRIO);
    create_task("cloud_task", cloud_task_entry, CFG_CLOUD_STACK_SIZE, CFG_CLOUD_PRIO);
    create_task("main_task", main_loop, CFG_MAIN_STACK_SIZE, CFG_MAIN_PRIO);
}

APP_FEATURE_INIT(pet_feeder_entry);
