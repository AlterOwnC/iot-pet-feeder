#include "app_net.h"
#include "app_data.h"
#include "bsp_uart3.h"
#include "bsp_uart1.h"
#include "cmsis_os.h"
#include "FreeRTOS.h"
#include "task.h"
#include <stdio.h>
#include <string.h>
#include <stddef.h>
#include <stdlib.h>

#include "app_cmd.h"

/*=====================================================================================
 *  板间通信任务（由 APP_LINK_MODE 选择实现）
 *
 *  1) APP_LINK_ESP8266：原 ESP8266-01S（AT 固件）+ UDP 方案，完整保留。
 *  2) APP_LINK_UART   ：USART3 直连 RK2206 EUART0_M0，38400 8N1，
 *                        <JSON>*<HH>\n 行帧，CRC-8（0x07 / 初值 0x00 / MSB-first）。
 *
 *  两种模式共用 net_build_payload() 生成同一份 JSON 载荷（含可选 ack/ok）。
 *===================================================================================*/

static volatile uint8_t s_online;

#if (APP_NET_ENABLE != 0)

static uint32_t s_seq;

static uint64_t     s_net_stack[APP_STACK_NET_BYTES / 8u];
static StaticTask_t s_net_tcb;

static const osThreadAttr_t s_net_attr =
{
    .name       = "netTask",
    .cb_mem     = &s_net_tcb,
    .cb_size    = sizeof(s_net_tcb),
    .stack_mem  = s_net_stack,
    .stack_size = sizeof(s_net_stack),
    .priority   = (osPriority_t)osPriorityBelowNormal,
};

/*------------------------- 公共 JSON 载荷组装 ------------------------------------*/

static uint16_t net_build_payload(char *buf, uint16_t size, const app_measure_t *m)
{
    int32_t  t = 0;
    uint32_t h = 0;
    uint32_t pr = 0;
    int32_t  w = 0;
    uint32_t wl = 0;
    int      ack_id = 0;
    int      ack_ok = 0;

    if ((m->status & APP_ST_ENV_OK) != 0u)
    {
        t = m->temp_x10;
        h = m->hum_x10;
    }

    if ((m->status & APP_ST_PRESS_OK) != 0u)
    {
        pr = m->press_pa / 10u;           /* 0.1hPa 为单位 */
    }

    if ((m->status & APP_ST_WEIGHT_OK) != 0u)
    {
        w = m->weight_g;
    }

    if ((m->status & APP_ST_WATER_OK) != 0u)
    {
        wl = m->water_pct;
    }

    if (AppCmd_TakeAck(&ack_id, &ack_ok) != 0u)
    {
        return (uint16_t)snprintf(buf, size,
            "{\"v\":1,\"seq\":%u,\"temp\":%d,\"humi\":%u,\"press\":%u,\"weight\":%d,\"water\":%u,\"ack\":%d,\"ok\":%d}",
            (unsigned)(s_seq & 0xFFFFu), (int)t, (unsigned)h,
            (unsigned)pr, (int)w, (unsigned)wl, ack_id, ack_ok);
    }

    return (uint16_t)snprintf(buf, size,
        "{\"v\":1,\"seq\":%u,\"temp\":%d,\"humi\":%u,\"press\":%u,\"weight\":%d,\"water\":%u}",
        (unsigned)(s_seq & 0xFFFFu), (int)t, (unsigned)h,
        (unsigned)pr, (int)w, (unsigned)wl);
}

#if (APP_LINK_MODE == APP_LINK_ESP8266)

/*=====================================================================================
 *  ESP8266-01S + AT 固件 + UDP 上传
 *
 *  1) 全部由 netTask 顺序执行"发一条、等一条"的 AT 逻辑，简单、可排查；
 *  2) 任何一步失败都回到外层重连，不断重试；
 *  3) 上传数据取 AppData 最新快照，1 秒一帧，不受采集周期影响。
 *===================================================================================*/

#define NET_WIN_SIZE        192u        /* AT 响应窗口大小 */
#define NET_SLIDE_STEP      64u

static char            s_win[NET_WIN_SIZE];
static uint16_t        s_win_len;

/*------------------------- AT 响应窗口 -----------------------------------------*/

static void win_reset(void)
{
    s_win_len = 0;
    s_win[0] = '\0';
}

static void win_push(char c)
{
    if (s_win_len >= (NET_WIN_SIZE - 1u))
    {
        /* 窗口满了丢掉最老的 64 个字符，保留尾部的 OK/ERROR 判定 */
        memmove(s_win, s_win + NET_SLIDE_STEP, s_win_len - NET_SLIDE_STEP);
        s_win_len = (uint16_t)(s_win_len - NET_SLIDE_STEP);
    }

    s_win[s_win_len] = c;
    s_win_len++;
    s_win[s_win_len] = '\0';
}

/* Detect and extract complete "+IPD,<len>:<payload>" frames from the RX window.
 * Handles the case where a downlink +IPD is interleaved with AT responses. */
static void net_handle_ipd(void)
{
    char *ipd;
    char *colon;
    int   len;
    int   received;
    int   consumed;
    int   skip;
    char  payload[96];

    ipd = strstr(s_win, "+IPD,");
    while (ipd != NULL)
    {
        colon = strchr(ipd + 5, ':');
        if (colon == NULL)
        {
            return; /* frame not complete yet, wait for more bytes */
        }

        len = atoi(ipd + 5);
        if ((len < 0) || (len > (int)sizeof(payload) - 1))
        {
            /* malformed length, drop the prefix and keep scanning */
            skip = (int)(colon + 1 - s_win);
            memmove(s_win, colon + 1, s_win_len - skip);
            s_win_len -= (uint16_t)skip;
            s_win[s_win_len] = '\0';
            ipd = strstr(s_win, "+IPD,");
            continue;
        }

        received = (int)((s_win + s_win_len) - (colon + 1));
        if (received < len)
        {
            return; /* payload not fully received yet */
        }

        memcpy(payload, colon + 1, len);
        payload[len] = '\0';

        /* remove the whole +IPD frame from the window */
        consumed = (int)((colon + 1 + len) - ipd);
        memmove(ipd, colon + 1 + len, s_win_len - consumed);
        s_win_len -= (uint16_t)consumed;
        s_win[s_win_len] = '\0';

        BSP_UART1_Printf("[net] +IPD %d: %s\r\n", len, payload);
        AppCmd_Parse(payload, (uint16_t)len);

        ipd = strstr(s_win, "+IPD,");
    }
}

static uint8_t at_wait(const char *ok_token, uint32_t timeout_ms)
{
    uint32_t start = osKernelGetTickCount();
    uint8_t  byte;

    for (;;)
    {
        if (BSP_UART3_ReadByte(&byte, 20u) == 0u)
        {
            win_push((char)byte);
            net_handle_ipd();

            if ((ok_token != NULL) && (strstr(s_win, ok_token) != NULL))
            {
                return 0;
            }
            if ((strstr(s_win, "ERROR") != NULL) || (strstr(s_win, "FAIL") != NULL))
            {
                return 1;
            }
            continue;
        }

        if ((osKernelGetTickCount() - start) >= timeout_ms)
        {
            return 2;
        }
    }
}

static uint8_t at_cmd(const char *cmd, const char *ok_token, uint32_t timeout_ms)
{
    uint8_t result;

    /* 常用的 AT 指令和结果都打到 USART1，窗口不够时便于排查 */
    if (strncmp(cmd, "AT+CWJAP", 8u) == 0)
    {
        BSP_UART1_Printf("[net] -> AT+CWJAP=\"%s\",\"****\"\r\n", APP_WIFI_SSID);
    }
    else
    {
        BSP_UART1_Printf("[net] -> %s\r\n", cmd);
    }

    win_reset();
    BSP_UART3_WriteString(cmd);
    BSP_UART3_WriteString("\r\n");

    result = at_wait(ok_token, timeout_ms);

    if (result == 0u)
    {
        BSP_UART1_Printf("[net] <- OK\r\n");
    }
    else if (result == 1u)
    {
        BSP_UART1_Printf("[net] <- ERROR/FAIL\r\n");
    }
    else
    {
        BSP_UART1_Printf("[net] <- TIMEOUT\r\n");
    }

    return result;
}

/*------------------------- 连接阶段 -----------------------------------------------*/

/* ESP 启动需要时间；连续探测几次，全失败说明模块没插/接线不对 */
static uint8_t net_probe(void)
{
    uint8_t i;

    for (i = 0; i < 5u; i++)
    {
        if (at_cmd("AT", "OK", APP_NET_AT_TIMEOUT_MS) == 0u)
        {
            return 1;
        }
        osDelay(300);
    }

    return 0;
}

static void net_echo_off(void)
{
    (void)at_cmd("ATE0", "OK", APP_NET_AT_TIMEOUT_MS);
}

static void net_set_mode(void)
{
    /* 1 = Station 模式（连手机热点） */
    (void)at_cmd("AT+CWMODE=1", "OK", 1000u);
    (void)at_cmd("AT+CIPMUX=0", "OK", 1000u);      /* 单连接，CIPSEND 最简单 */
}

static uint8_t net_join(void)
{
    char cmd[128];

    (void)snprintf(cmd, sizeof(cmd), "AT+CWJAP=\"%s\",\"%s\"",
                   APP_WIFI_SSID, APP_WIFI_PASSWORD);

    return (at_cmd(cmd, "OK", APP_NET_JOIN_TIMEOUT_MS) == 0u) ? 1u : 0u;
}

static uint8_t net_open_udp(void)
{
    char cmd[96];

    /* 先关一次：STM32 单独复位（ESP 没断电）时模块里可能留着旧连接，
       这时 CIPSTART 会报 ALREADY CONNECTED，先清掉旧连接。 */
    (void)at_cmd("AT+CIPCLOSE", "OK", 1000u);

    (void)snprintf(cmd, sizeof(cmd), "AT+CIPSTART=\"UDP\",\"%s\",%u,%u,0",
                   APP_UDP_TARGET_IP, (unsigned)APP_UDP_TARGET_PORT,
                   (unsigned)APP_UDP_LOCAL_PORT);

    return (at_cmd(cmd, "OK", APP_NET_LINK_TIMEOUT_MS) == 0u) ? 1u : 0u;
}

static void net_close(void)
{
    (void)at_cmd("AT+CIPCLOSE", "OK", 1000u);
}

/* 发一帧：CIPSEND 要长度 -> 等 '>' -> 发数据 -> 等 SEND OK */
static uint8_t net_send(const char *payload)
{
    char     cmd[32];
    uint16_t len = (uint16_t)strlen(payload);

    (void)snprintf(cmd, sizeof(cmd), "AT+CIPSEND=%u", (unsigned)len);

    win_reset();
    BSP_UART3_WriteString(cmd);
    BSP_UART3_WriteString("\r\n");

    if (at_wait(">", 2000u) != 0u)
    {
        return 0;
    }

    win_reset();                                   /* 后面只看 SEND OK */
    (void)BSP_UART3_Write((const uint8_t *)payload, len, 500u);

    return (at_wait("SEND OK", APP_NET_SEND_TIMEOUT_MS) == 0u) ? 1u : 0u;
}

/*------------------------- 网络任务 ---------------------------------------------*/

static void app_net_task(void *argument)
{
    app_measure_t m;
    char          payload[160];
    uint8_t       send_fail = 0;
    uint32_t      next_tick;
    int32_t       wait_ms;

    (void)argument;

    osDelay(APP_NET_POWERON_WAIT_MS);

    BSP_UART1_Printf("\r\n[net] ===== ESP8266 UDP uploader =====\r\n");
    BSP_UART1_Printf("[net] ssid=%s  target=%s:%u  period=%ums\r\n",
                     APP_WIFI_SSID, APP_UDP_TARGET_IP,
                     (unsigned)APP_UDP_TARGET_PORT, (unsigned)APP_NET_UPLOAD_MS);

    for (;;)
    {
        /* 1. 模块在线探测 */
        if (net_probe() == 0u)
        {
            s_online = 0;
            BSP_UART1_Printf("[net] ESP no response, retry in 5s\r\n");
            osDelay(5000);
            continue;
        }

        net_echo_off();
        net_set_mode();

        /* 2. 连热点（失败 5 秒后重试，热点没开时一直停在这一步） */
        if (net_join() == 0u)
        {
            s_online = 0;
            BSP_UART1_Printf("[net] join wifi failed, retry in 5s\r\n");
            osDelay(5000);
            continue;
        }
        BSP_UART1_Printf("[net] wifi joined: %s\r\n", APP_WIFI_SSID);

        /* 3. 建立 UDP "连接"（实际只是模块记住目标地址） */
        if (net_open_udp() == 0u)
        {
            s_online = 0;
            BSP_UART1_Printf("[net] udp link failed, retry in 3s\r\n");
            osDelay(3000);
            continue;
        }
        BSP_UART1_Printf("[net] udp link ready -> %s:%u\r\n",
                         APP_UDP_TARGET_IP, (unsigned)APP_UDP_TARGET_PORT);

        /* 4. 1Hz 上传 */
        s_online  = 1;
        send_fail = 0;
        next_tick = osKernelGetTickCount();

        for (;;)
        {
            AppData_Get(&m);
            (void)net_build_payload(payload, sizeof(payload), &m);

            if (net_send(payload) != 0u)
            {
                BSP_UART1_Printf("[net] #%lu ok\r\n", (unsigned long)s_seq);
                s_seq++;
                send_fail = 0;
                s_online  = 1;
            }
            else
            {
                BSP_UART1_Printf("[net] #%lu FAIL\r\n", (unsigned long)s_seq);
                send_fail++;
                s_online = 0;

                if (send_fail >= 3u)
                {
                    BSP_UART1_Printf("[net] 3 send failures, reconnecting\r\n");
                    net_close();       /* 连续失败，清连接，回外层重连 */
                    break;
                }
            }

            /* 按绝对时刻对齐，避免发送耗时累积漂移 */
            next_tick += APP_NET_UPLOAD_MS;
            wait_ms = (int32_t)(next_tick - osKernelGetTickCount());
            if (wait_ms < 0)
            {
                next_tick = osKernelGetTickCount() + APP_NET_UPLOAD_MS;
                wait_ms = (int32_t)APP_NET_UPLOAD_MS;
            }
            osDelay((uint32_t)wait_ms);
        }
    }
}

#elif (APP_LINK_MODE == APP_LINK_UART)

/*=====================================================================================
 *  有线 UART：STM32 USART3（PB10=TX / PB11=RX）<-> RK2206 EUART0_M0
 *  38400 8N1，帧格式 <JSON>*<HH>\n，CRC-8 多项式 0x07、初值 0x00、MSB-first。
 *===================================================================================*/

#define LINK_RX_BUF_SIZE    192u
#define LINK_TX_BUF_SIZE    192u

static char     s_rx_buf[LINK_RX_BUF_SIZE];
static uint16_t s_rx_len;
static uint8_t  s_rx_discard;
static uint32_t s_last_rx_tick;

/* CRC-8: polynomial 0x07, init 0x00, MSB-first, covers JSON bytes only. */
static uint8_t calc_crc8(const char *data, uint16_t len)
{
    uint8_t crc = 0x00u;
    uint16_t i;
    uint8_t b;

    for (i = 0; i < len; i++)
    {
        crc ^= (uint8_t)data[i];
        for (b = 0; b < 8u; b++)
        {
            if ((crc & 0x80u) != 0u)
            {
                crc = (uint8_t)((crc << 1) ^ 0x07u);
            }
            else
            {
                crc = (uint8_t)(crc << 1);
            }
        }
    }
    return crc;
}

static uint8_t link_hex_nibble(char c)
{
    if ((c >= '0') && (c <= '9'))
    {
        return (uint8_t)(c - '0');
    }
    if ((c >= 'A') && (c <= 'F'))
    {
        return (uint8_t)(c - 'A' + 10);
    }
    if ((c >= 'a') && (c <= 'f'))
    {
        return (uint8_t)(c - 'a' + 10);
    }
    return 0xFFu;
}

/* 校验并拆分 "<JSON>*<HH>"；成功返回 JSON 长度并把 '*' 改成 '\0'，失败返回 0。 */
static uint16_t uart_parse_frame(char *line, uint16_t len)
{
    char    *star;
    uint16_t json_len;
    uint8_t  hi;
    uint8_t  lo;
    uint8_t  crc;
    uint8_t  recv_crc;

    while ((len > 0u) && (line[len - 1u] == '\r'))
    {
        line[len - 1u] = '\0';
        len--;
    }

    if (len == 0u)
    {
        return 0u;
    }

    star = strrchr(line, '*');
    if (star == NULL)
    {
        BSP_UART1_Printf("[link] rx bad crc\r\n");
        return 0u;
    }

    json_len = (uint16_t)(star - line);
    if ((json_len == 0u) || (strlen(star + 1) != 2u))
    {
        BSP_UART1_Printf("[link] rx bad crc\r\n");
        return 0u;
    }

    hi = link_hex_nibble(star[1]);
    lo = link_hex_nibble(star[2]);
    if ((hi == 0xFFu) || (lo == 0xFFu))
    {
        BSP_UART1_Printf("[link] rx bad crc\r\n");
        return 0u;
    }

    crc = calc_crc8(line, json_len);
    recv_crc = (uint8_t)((hi << 4) | lo);
    if (crc != recv_crc)
    {
        BSP_UART1_Printf("[link] rx bad crc\r\n");
        return 0u;
    }

    *star = '\0';
    return json_len;
}

static void uart_handle_line(void)
{
    uint16_t len;
    uint16_t json_len;

    if (s_rx_discard != 0u)
    {
        s_rx_discard = 0u;
        s_rx_len = 0u;
        return;
    }

    s_rx_buf[s_rx_len] = '\0';
    len = s_rx_len;
    s_rx_len = 0u;

    if (len == 0u)
    {
        return;
    }

    json_len = uart_parse_frame(s_rx_buf, len);
    if (json_len == 0u)
    {
        return;
    }

    s_last_rx_tick = osKernelGetTickCount();
    s_online = 1u;

    if (strstr(s_rx_buf, "\"cmd\":\"hb\"") != NULL)
    {
        return;                 /* 心跳只刷新在线状态，不当作控制命令 */
    }

    AppCmd_Parse(s_rx_buf, json_len);
}

static void uart_rx_byte(uint8_t byte)
{
    if (byte == (uint8_t)'\n')
    {
        uart_handle_line();
        return;
    }

    if (s_rx_discard != 0u)
    {
        return;
    }

    if (s_rx_len < (LINK_RX_BUF_SIZE - 1u))
    {
        s_rx_buf[s_rx_len] = (char)byte;
        s_rx_len++;
    }
    else
    {
        BSP_UART1_Printf("[link] rx overflow\r\n");
        s_rx_len = 0u;
        s_rx_discard = 1u;
    }
}

/*------------------------- 收发任务 ---------------------------------------------*/

static void app_net_task(void *argument)
{
    app_measure_t m;
    char          payload[160];
    char          frame[LINK_TX_BUF_SIZE];
    uint8_t       byte;
    uint8_t       burst;
    uint16_t      json_len;
    uint8_t       crc;
    uint32_t      now;
    uint32_t      next_tick;

    (void)argument;

    osDelay(300u);

    BSP_UART1_Printf("[link] ===== Wired UART link (USART3 PB10/PB11 @%u) =====\r\n",
                     (unsigned)APP_LINK_UART_BAUD);

    next_tick = osKernelGetTickCount();

    for (;;)
    {
        if (BSP_UART3_ReadByte(&byte, 10u) == 0u)
        {
            uart_rx_byte(byte);
            burst = 0u;
            while ((burst < 64u) && (BSP_UART3_Available() > 0u))
            {
                if (BSP_UART3_ReadByte(&byte, 0u) != 0u)
                {
                    break;
                }
                uart_rx_byte(byte);
                burst++;
            }
        }

        now = osKernelGetTickCount();

        if ((s_online != 0u) && ((now - s_last_rx_tick) >= APP_LINK_UART_OFFLINE_MS))
        {
            s_online = 0u;
        }

        if ((int32_t)(now - next_tick) >= 0)
        {
            AppData_Get(&m);
            json_len = net_build_payload(payload, (uint16_t)sizeof(payload), &m);
            if (json_len >= (uint16_t)sizeof(payload))
            {
                json_len = (uint16_t)(sizeof(payload) - 1u);
            }
            crc = calc_crc8(payload, json_len);
            (void)snprintf(frame, sizeof(frame), "%s*%02X\n", payload, (unsigned)crc);

            BSP_UART3_WriteString(frame);
            BSP_UART1_Printf("[link] tx #%lu ok (online=%u)\r\n",
                             (unsigned long)(s_seq & 0xFFFFu), (unsigned)s_online);
            s_seq++;

            next_tick += APP_NET_UPLOAD_MS;
            if ((int32_t)(now - next_tick) >= 0)
            {
                next_tick = now + APP_NET_UPLOAD_MS;
            }
        }
    }
}

#endif /* APP_LINK_MODE */

void AppNet_CreateTask(void)
{
    (void)osThreadNew(app_net_task, NULL, &s_net_attr);
}

#else

void AppNet_CreateTask(void)
{
}

#endif /* APP_NET_ENABLE */

uint8_t AppNet_IsOnline(void)
{
    return s_online;
}
