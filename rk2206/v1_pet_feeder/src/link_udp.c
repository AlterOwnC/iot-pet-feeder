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

#include <sys/socket.h>
#include <netinet/in.h>
#include <sys/time.h>
#include <poll.h>

#include "lwip/sockets.h"
#include "los_task.h"
#include "los_mux.h"

#include "link_udp.h"
#include "app_state.h"
#include "pet_config.h"

/* UDP socket 与最近一次上报的对端地址（仅本模块内部使用） */
static int g_udp_fd = -1;
static struct sockaddr_in g_peer_addr;

/*
 * field_int -- 从 JSON 紧凑串中取整数字段。
 * 用 strstr + sscanf（不用 cJSON），目标为 int 临时变量，避免 int16_t 栈越界写。
 */
static int field_int(const char *buf, const char *key, int *out)
{
    char pat[24];
    const char *p;

    snprintf(pat, sizeof(pat), "\"%s\":", key);
    p = strstr(buf, pat);
    if (p == NULL) {
        return 0;
    }
    return sscanf(p + strlen(pat), "%d", out) == 1;
}

/* 解析一帧上行 JSON，更新快照与对端地址（在互斥量保护下） */
static void link_parse(const char *buf, int len, struct sockaddr_in *peer)
{
    int v = 0, seq = 0, t = 0, h = 0, pr = 0, w = 0, wl = 0;
    int ok = 0;
    int ack = 0, aok = 0;

    if (!field_int(buf, "v", &v) || v != 1) {
        LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
        g_sensor.rx_bad++;
        LOS_MuxPost(g_state_mutex);
        return;
    }

    ok += field_int(buf, "seq", &seq);
    ok += field_int(buf, "temp", &t);
    ok += field_int(buf, "humi", &h);
    ok += field_int(buf, "press", &pr);
    ok += field_int(buf, "weight", &w);
    ok += field_int(buf, "water", &wl);
    if (ok < 3) { /* 至少 3 个有效字段才算一帧 */
        LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
        g_sensor.rx_bad++;
        LOS_MuxPost(g_state_mutex);
        return;
    }

    LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
    /* 丢包统计：uint16 无符号减法，跨回绕正确 */
    if (g_sensor.seq != 0 && (uint16_t)seq != (uint16_t)(g_sensor.seq + 1)) {
        g_sensor.rx_drop += (uint16_t)(seq - g_sensor.seq - 1);
    }
    g_sensor.seq = (uint16_t)seq;
    g_sensor.temp_x10 = (int16_t)t;
    g_sensor.humi_x10 = (uint16_t)h;
    g_sensor.press_x10 = (uint32_t)pr;
    g_sensor.weight_g = (int32_t)w;
    g_sensor.water_pct = (uint8_t)wl;
    g_sensor.last_rx_ms = (uint32_t)LOS_Tick2MS((UINT32)LOS_TickCountGet());
    g_sensor.online = 1;
    g_sensor.rx_ok++;
    g_peer_addr = *peer; /* 下行要用，互斥量内更新 */
    LOS_MuxPost(g_state_mutex);

    /* ACK 帧：{"v":1,"ack":7,"ok":1}（可与周期上报同帧） */
    if (field_int(buf, "ack", &ack)) {
        field_int(buf, "ok", &aok);
        LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
        g_sensor.last_ack_id = (uint16_t)ack;
        g_sensor.last_ack_ok = (uint8_t)aok;
        LOS_MuxPost(g_state_mutex);
        printf("[link] ACK id=%d ok=%d\n", ack, aok);
    }

#if CFG_LOG_LEVEL >= 1
    printf("[udp] RX %d bytes: %s\n", len, buf);
#endif
}

/* 5s 无包 -> online=0（不重建 socket，链路本身可能正常） */
static void link_check_timeout(void)
{
    uint32_t now = (uint32_t)LOS_Tick2MS((UINT32)LOS_TickCountGet());

    LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
    if (g_sensor.online && (now - g_sensor.last_rx_ms >= CFG_LINK_OFFLINE_MS)) {
        g_sensor.online = 0;
        printf("[link] no data for %ums, mark offline\n", CFG_LINK_OFFLINE_MS);
    }
    LOS_MuxPost(g_state_mutex);
}

/* 向 STM32 下行命令帧；对端离线或未就绪返回 -1 */
int link_send_to_stm32(const char *json)
{
    struct sockaddr_in peer;
    int fd;
    int online;
    int n;

    LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
    online = g_sensor.online;
    peer = g_peer_addr;
    fd = g_udp_fd;
    LOS_MuxPost(g_state_mutex);

    if (!online || fd < 0) {
        printf("[link] peer offline, drop cmd\n");
        return -1;
    }

    n = sendto(fd, json, strlen(json), 0, (struct sockaddr *)&peer, sizeof(peer));
    printf("[link] TX %d bytes: %s\n", n, json);
    return (n > 0) ? 0 : -1;
}

void link_task_entry(void *arg)
{
    struct sockaddr_in addr;
    struct timeval tv;
    char buf[CFG_UDP_BUF_SIZE];
    struct sockaddr_in peer;
    socklen_t plen;
    int flag = 1;
    int fd;
    int n;

    (void)arg;

    /* 建 socket + bind，失败 5s 重试 */
    while (1) {
        fd = socket(AF_INET, SOCK_DGRAM, 0);
        if (fd < 0) {
            printf("[udp] socket fail, retry in 5s\n");
            LOS_Msleep(5000);
            continue;
        }

        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &flag, sizeof(flag));

        memset(&addr, 0, sizeof(addr));
        addr.sin_family = AF_INET;
        addr.sin_addr.s_addr = htonl(INADDR_ANY);
        addr.sin_port = htons(CFG_LOCAL_UDP_PORT);

        if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) != 0) {
            printf("[udp] bind :%d fail, retry in 5s\n", CFG_LOCAL_UDP_PORT);
            lwip_close(fd);
            LOS_Msleep(5000);
            continue;
        }
        break;
    }

    g_udp_fd = fd;
    printf("[udp] listening on :%d\n", CFG_LOCAL_UDP_PORT);

    /* recvfrom 超时（必须设，否则永久阻塞） */
    tv.tv_sec = CFG_UDP_RECV_TIMEOUT_MS / 1000;
    tv.tv_usec = (CFG_UDP_RECV_TIMEOUT_MS % 1000) * 1000;
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

    while (1) {
        plen = sizeof(peer);
        n = recvfrom(fd, buf, sizeof(buf) - 1, 0, (struct sockaddr *)&peer, &plen);
        if (n > 0) {
            buf[n] = '\0';
            link_parse(buf, n, &peer);
        } else {
            link_check_timeout(); /* 超时 -> 判定是否离线 */
        }
    }
}
