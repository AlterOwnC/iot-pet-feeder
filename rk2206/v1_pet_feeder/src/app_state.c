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

#include "app_state.h"
#include "los_mux.h"

sensor_state_t g_sensor = {0};
unsigned int    g_state_mutex = 0;

unsigned int g_wifi_ready = 0;
int          g_rssi = 0;
unsigned int g_mqtt_ok = 0;
unsigned int g_feed_count = 0;
unsigned int g_cmd_id = 0;

void app_state_init(void)
{
    UINT32 ret = LOS_MuxCreate(&g_state_mutex);
    if (ret != LOS_OK) {
        printf("[main] mutex create fail 0x%x\n", ret);
    }
}
