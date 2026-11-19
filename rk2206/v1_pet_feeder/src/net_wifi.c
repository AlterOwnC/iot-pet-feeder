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
#include <string.h>

#include "los_task.h"
#include "config_network.h"
#include "lwip/inet.h"

#include "net_wifi.h"
#include "app_state.h"
#include "pet_config.h"
#include "pet_secrets.h"

/*
 * wifi_task_entry -- WiFi STA 联网 + 掉线重连（状态机在循环内，不重建线程）。
 * 注意：VendorSet 的长度用 strlen+1（写 KV 要含 '\0'），不要用 sizeof(char[32])。
 */
void wifi_task_entry(void *arg)
{
    uint8_t mac[6] = {0x00, 0xdc, 0xb6, 0x90, 0x00, 0x01}; /* 每人不同 */
    unsigned int fail_cnt = 0;

    (void)arg;

    FlashInit();
    VendorSet(VENDOR_ID_WIFI_MODE, (unsigned char *)"STA", 3);
    VendorSet(VENDOR_ID_MAC, mac, 6);
    VendorSet(VENDOR_ID_WIFI_ROUTE_SSID, (unsigned char *)CFG_WIFI_SSID,
              strlen(CFG_WIFI_SSID) + 1);
    VendorSet(VENDOR_ID_WIFI_ROUTE_PASSWD, (unsigned char *)CFG_WIFI_PASSWD,
              strlen(CFG_WIFI_PASSWD) + 1);

    SetWifiModeOff();
    SetWifiModeOn();
    printf("[wifi] ssid=%s\n", CFG_WIFI_SSID);

    while (1) {
        WifiLinkedInfo info;
        memset(&info, 0, sizeof(info));

        if (GetLinkedInfo(&info) == WIFI_SUCCESS &&
            info.connState == WIFI_CONNECTED && info.ipAddress != 0) {
            if (!g_wifi_ready) {
                g_wifi_ready = 1;
                g_rssi = (int)info.rssi;
                printf("[wifi] IP=%s rssi=%d\n", inet_ntoa(info.ipAddress), g_rssi);
            } else {
                g_rssi = (int)info.rssi;
            }
            fail_cnt = 0;
        } else if (g_wifi_ready) {
            /* 之前在线，现在掉线 -> 重启 WiFi */
            g_wifi_ready = 0;
            g_mqtt_ok = 0;
            printf("[wifi] lost, reconnecting...\n");
            SetWifiModeOff();
            LOS_Msleep(1000);
            SetWifiModeOn();
        } else {
            /* 一直没连上：每 5s 重试，60s 打印一次排查提示，不重启系统 */
            fail_cnt++;
            if (fail_cnt == 12) {
                printf("[wifi] still no IP after ~60s, check SSID/passwd (2.4G only)\n");
            } else if ((fail_cnt % 5) == 0) {
                printf("[wifi] connecting...\n");
            }
        }

        LOS_Msleep(1000); /* 顺带刷新 RSSI */
    }
}
