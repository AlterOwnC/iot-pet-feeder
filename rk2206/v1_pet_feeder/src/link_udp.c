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
#include <stdint.h>

#include "los_task.h"
#include "los_mux.h"

#include "link_udp.h"
#include "app_state.h"
#include "pet_config.h"

#if (CFG_LINK_MODE == CFG_LINK_UDP)
#include <sys/socket.h>
#include <netinet/in.h>
#include <sys/time.h>
#include <poll.h>
#include "lwip/sockets.h"
#elif (CFG_LINK_MODE == CFG_LINK_UART)
#include "iot_uart.h"
#include "iot_errno.h"
#endif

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

/* 记一次坏帧（UDP / UART 共用） */
static void link_count_bad(void)
{
    LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
    g_sensor.rx_bad++;
    LOS_MuxPost(g_state_mutex);
}

/*
 * 解析一帧 JSON 并更新共享快照（UDP / UART 共用）。
 * 返回 1 表示 JSON 有效，0 表示坏帧（已累加 rx_bad）。
 */
static int link_parse_json(const char *buf, int len)
{
    int v = 0, seq = 0, t = 0, h = 0, pr = 0, w = 0, wl = 0;
    int ok = 0;
    int ack = 0, aok = 0;
    uint32_t now_ms;

    (void)len;

    if (buf == NULL) {
        link_count_bad();
        return 0;
    }

    if (!field_int(buf, "v", &v) || v != 1) {
        link_count_bad();
        return 0;
    }

    ok += field_int(buf, "seq", &seq);
    ok += field_int(buf, "temp", &t);
    ok += field_int(buf, "humi", &h);
    ok += field_int(buf, "press", &pr);
    ok += field_int(buf, "weight", &w);
    ok += field_int(buf, "water", &wl);
    if (ok < 3) { /* 至少 3 个有效字段才算一帧 */
        link_count_bad();
        return 0;
    }

    now_ms = (uint32_t)LOS_Tick2MS((UINT32)LOS_TickCountGet());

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
    g_sensor.last_rx_ms = now_ms;
    g_sensor.online = 1;
    g_sensor.rx_ok++;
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

    return 1;
}

/* 5s 无包 -> online=0（不重建 socket/串口，链路本身可能正常） */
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

#if (CFG_LINK_MODE == CFG_LINK_UDP)

/* UDP socket 与最近一次上报的对端地址（仅本模块内部使用） */
static int g_udp_fd = -1;
static struct sockaddr_in g_peer_addr;

static void link_update_peer(const struct sockaddr_in *peer)
{
    LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
    g_peer_addr = *peer;
    LOS_MuxPost(g_state_mutex);
}

static void link_parse(const char *buf, int len, struct sockaddr_in *peer)
{
    if (link_parse_json(buf, len) != 0) {
        link_update_peer(peer); /* UDP 下行要回给最近一次有效上报对端 */
#if CFG_LOG_LEVEL >= 1
        printf("[udp] RX %d bytes: %s\n", len, buf);
#endif
    }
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

#elif (CFG_LINK_MODE == CFG_LINK_UART)

/* 有线 UART：EUART0_M0（GPIO0_PB6=RX, GPIO0_PB7=TX），38400 8N1 */
#define LINK_UART_PORT          EUART0_M0
#define LINK_UART_RX_CHUNK      32

static unsigned int g_uart_tx_mutex = 0;
static volatile int g_uart_tx_mutex_ok = 0;
static volatile int g_uart_ready = 0;

/* CRC-8: polynomial 0x07, init 0x00, MSB-first, covers JSON bytes only. */
static uint8_t calc_crc8(const char *data, uint16_t len)
{
    uint8_t crc = 0x00u;
    uint16_t i;
    uint8_t b;

    for (i = 0; i < len; i++) {
        crc ^= (uint8_t)data[i];
        for (b = 0; b < 8u; b++) {
            if ((crc & 0x80u) != 0u) {
                crc = (uint8_t)((crc << 1) ^ 0x07u);
            } else {
                crc = (uint8_t)(crc << 1);
            }
        }
    }
    return crc;
}

static int link_hex_nibble(char c)
{
    if (c >= '0' && c <= '9') {
        return (int)(c - '0');
    }
    if (c >= 'A' && c <= 'F') {
        return (int)(c - 'A' + 10);
    }
    if (c >= 'a' && c <= 'f') {
        return (int)(c - 'a' + 10);
    }
    return -1;
}

/*
 * 解析完整行（已去掉行尾换行）：<JSON>*<HH>
 * 成功返回 0 并回填 json_len，同时把 '*' 改成 '\0'；失败返回 -1。
 */
static int uart_parse_frame(char *line, unsigned int len, unsigned int *json_len)
{
    char *star;
    unsigned int body_len;
    int hi;
    int lo;
    uint8_t crc;
    uint8_t recv_crc;

    *json_len = 0u;

    while (len > 0u && line[len - 1u] == '\r') {
        line[len - 1u] = '\0';
        len--;
    }
    if (len == 0u) {
        return -1;
    }

    star = strrchr(line, '*');
    if (star == NULL) {
        return -1;
    }
    body_len = (unsigned int)(star - line);
    if (body_len == 0u || strlen(star + 1) != 2u) {
        return -1;
    }

    hi = link_hex_nibble(star[1]);
    lo = link_hex_nibble(star[2]);
    if (hi < 0 || lo < 0) {
        return -1;
    }

    crc = calc_crc8(line, (uint16_t)body_len);
    recv_crc = (uint8_t)(((uint8_t)hi << 4) | (uint8_t)lo);
    if (crc != recv_crc) {
        return -1;
    }

    *star = '\0';
    *json_len = body_len;
    return 0;
}

/*
 * 发送一帧：<JSON>*<HH>\n。
 * 用独立发送互斥锁保护 IoTUartWrite，避免 cloud_task 命令与 link_task 心跳交错。
 * 注意：RK2206 SDK 的 IoTUartWrite 成功返回 IOT_SUCCESS (0)。
 */
static int uart_send_framed(const char *json)
{
    char frame[CFG_LINK_UART_BUF_SIZE + 8];
    uint16_t json_len;
    uint8_t crc;
    int len;
    int ret;

    if (json == NULL) {
        return -1;
    }
    json_len = (uint16_t)strlen(json);
    if (json_len == 0u || (unsigned int)json_len + 5u > sizeof(frame)) {
        return -1;
    }

    crc = calc_crc8(json, json_len);
    len = snprintf(frame, sizeof(frame), "%s*%02X\n", json, (unsigned)crc);
    if (len <= 0 || (unsigned int)len >= sizeof(frame)) {
        return -1;
    }

    if (g_uart_tx_mutex_ok == 0) {
        return -1;
    }

    LOS_MuxPend(g_uart_tx_mutex, LOS_WAIT_FOREVER);
    ret = IoTUartWrite(LINK_UART_PORT, (const unsigned char *)frame, (unsigned int)len);
    LOS_MuxPost(g_uart_tx_mutex);

    return (ret == IOT_SUCCESS) ? 0 : -1;
}

/* 向 STM32 下行命令帧；串口未就绪或对端离线返回 -1 */
int link_send_to_stm32(const char *json)
{
    int online;

    if (g_uart_ready == 0 || json == NULL) {
        printf("[link] peer offline, drop cmd\n");
        return -1;
    }

    LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
    online = g_sensor.online;
    LOS_MuxPost(g_state_mutex);

    if (!online) {
        printf("[link] peer offline, drop cmd\n");
        return -1;
    }

    if (uart_send_framed(json) != 0) {
        printf("[link] uart TX fail\n");
        return -1;
    }

    printf("[link] uart TX: %s\n", json);
    return 0;
}

static void uart_handle_line(char *line, unsigned int len, int discard)
{
    unsigned int json_len;

    if (discard != 0) {
        return;
    }

    line[len] = '\0';
    if (len == 0u) {
        return;
    }

    if (uart_parse_frame(line, len, &json_len) != 0) {
        link_count_bad();
        printf("[uart] bad crc\n");
        return;
    }

    if (link_parse_json(line, (int)json_len) != 0) {
#if CFG_LOG_LEVEL >= 1
        printf("[uart] RX %u bytes: %s\n", json_len, line);
#endif
    }
}

static void uart_rx_byte(unsigned char byte, char *line,
                         unsigned int *len, int *discard)
{
    if (byte == (unsigned char)'\n') {
        uart_handle_line(line, *len, *discard);
        *len = 0u;
        *discard = 0;
        return;
    }

    if (*discard != 0) {
        return;
    }

    if (*len < (CFG_LINK_UART_BUF_SIZE - 1u)) {
        line[*len] = (char)byte;
        (*len)++;
    } else {
        /* 超长行：丢弃到下一个 '\n'，防止溢出和残帧误解析 */
        *len = 0u;
        *discard = 1;
        link_count_bad();
        printf("[uart] rx overflow\n");
    }
}

void link_task_entry(void *arg)
{
    IotUartAttribute attr;
    unsigned char chunk[LINK_UART_RX_CHUNK];
    char line[CFG_LINK_UART_BUF_SIZE];
    char hb[48];
    unsigned int rx_len = 0;
    unsigned int i;
    unsigned int hb_len;
    unsigned int ret;
    int discard = 0;
    int n;
    uint32_t last_hb;
    uint32_t now_ms;

    (void)arg;

    while (LOS_MuxCreate(&g_uart_tx_mutex) != LOS_OK) {
        printf("[link] uart tx mutex create fail, retry in 1s\n");
        LOS_Msleep(1000);
    }
    g_uart_tx_mutex_ok = 1;

    while (1) {
        /* hal_iot_uart.c 会原地修改 attr.parity，每次重试前必须重填 */
        attr.baudRate = (unsigned int)CFG_LINK_UART_BAUD;
        attr.dataBits = IOT_UART_DATA_BIT_8;
        attr.stopBits = IOT_UART_STOP_BIT_1;
        attr.parity = IOT_UART_PARITY_NONE;
        attr.rxBlock = IOT_UART_BLOCK_STATE_NONE_BLOCK;
        attr.txBlock = IOT_UART_BLOCK_STATE_NONE_BLOCK;
        attr.pad = IOT_FLOW_CTRL_NONE;

        (void)IoTUartDeinit(EUART0_M0);
        ret = IoTUartInit(EUART0_M0, &attr);
        if (ret == IOT_SUCCESS) {
            break;
        }
        printf("[link] uart init fail %u, retry in 1s\n", ret);
        LOS_Msleep(1000);
    }

    g_uart_ready = 1;
    printf("[link] uart EUART0_M0 (B6=RX, B7=TX) @%d ready\n", CFG_LINK_UART_BAUD);

    last_hb = (uint32_t)LOS_Tick2MS((UINT32)LOS_TickCountGet());

    while (1) {
        n = IoTUartRead(EUART0_M0, chunk, (unsigned int)sizeof(chunk));
        if (n > 0) {
            for (i = 0; i < (unsigned int)n; i++) {
                uart_rx_byte(chunk[i], line, &rx_len, &discard);
            }
        } else {
            LOS_Msleep(5);
        }

        link_check_timeout();

        now_ms = (uint32_t)LOS_Tick2MS((UINT32)LOS_TickCountGet());
        if ((uint32_t)(now_ms - last_hb) >= (uint32_t)CFG_LINK_HB_MS) {
            last_hb = now_ms;
            hb_len = (unsigned int)snprintf(hb, sizeof(hb),
                                            "{\"cmd\":\"hb\",\"cloud\":%u}",
                                            (g_mqtt_ok != 0u) ? 1u : 0u);
            if (hb_len > 0u && hb_len < (unsigned int)sizeof(hb)) {
                if (uart_send_framed(hb) != 0) {
                    printf("[link] uart HB fail\n");
                }
            }
        }
    }
}

#endif /* CFG_LINK_MODE */
