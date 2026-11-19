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
 *  ESP8266-01S + AT �̼� + UDP �ϴ�
 *
 *  ���Ҫ�㣺
 *  1) ȫ����һ����������"��һ������һ��"�ķ�ʽ���� AT���߼��򵥡����Ų飻
 *  2) �κ�һ��ʧ�ܶ��˻�������������ѭ����ס���������� OLED �ڱ���������ճ��ܣ���
 *  3) �ϴ����� AppData ������¿��գ�1 ��һ֡���Ͳ������ڽ��
 *===================================================================================*/

static volatile uint8_t s_online;

#if (APP_NET_ENABLE != 0)

#define NET_WIN_SIZE        192u        /* AT ��Ӧ�������� */
#define NET_SLIDE_STEP      64u

static char            s_win[NET_WIN_SIZE];
static uint16_t        s_win_len;
static uint32_t        s_seq;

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

/*------------------------- AT ��Ӧ���� -----------------------------------------*/

static void win_reset(void)
{
    s_win_len = 0;
    s_win[0] = '\0';
}

static void win_push(char c)
{
    if (s_win_len >= (NET_WIN_SIZE - 1u))
    {
        /* �������˶����ϵ� 64 ���ַ�������β����OK/ERROR һ������� */
        memmove(s_win, s_win + NET_SLIDE_STEP, s_win_len - NET_SLIDE_STEP);
        s_win_len = (uint16_t)(s_win_len - NET_SLIDE_STEP);
    }

    s_win[s_win_len] = c;
    s_win_len++;
    s_win[s_win_len] = '\0';
}

/* ��ĳ���ؼ��ֳ��֣�0 = �ȵ���1 = �յ� ERROR/FAIL��2 = ��ʱ */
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

    /* ���õ��� AT ָ��ͽ���� USART1�����벻���� */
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

/*------------------------- ���׶� -----------------------------------------------*/

/* ESP �ϵ����Ҫʱ�䣻������Լ��Σ�ȫʧ��˵��ģ��û����/�����ʲ��� */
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
    /* 1 = Station ģʽ�����ֻ��ȵ㣩 */
    (void)at_cmd("AT+CWMODE=1", "OK", 1000u);
    (void)at_cmd("AT+CIPMUX=0", "OK", 1000u);      /* �����ӣ�CIPSEND ��� */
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

    /* �ȹ�һ�Σ�STM32 ������λ��ESP û�ϵ磩ʱģ������ܻ����ž����ӣ�
       ��ʱ CIPSTART ��� ALREADY CONNECTED������һֱ�����ϡ�û����ʱ���
       ֻ��� ERROR�����Ǻ��Լ��ɡ� */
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

/* ��һ֡��CIPSEND Ҫ���� -> �� '>' -> ������ -> �� SEND OK */
static uint8_t net_send(const char *payload)
{
    char     cmd[32];
    uint16_t len = (uint16_t)strlen(payload);

    (void)snprintf(cmd, sizeof(cmd), "AT+CIPSEND=%u", (unsigned)len);

    /* ������ⲻ���� at_cmd��ÿ��һ�����ô���ˢ�������ͽ���������ͳһ��ӡ */
    win_reset();
    BSP_UART3_WriteString(cmd);
    BSP_UART3_WriteString("\r\n");

    if (at_wait(">", 2000u) != 0u)
    {
        return 0;
    }

    win_reset();                                   /* ����ֻ�� SEND OK */
    (void)BSP_UART3_Write((const uint8_t *)payload, len, 500u);

    return (at_wait("SEND OK", APP_NET_SEND_TIMEOUT_MS) == 0u) ? 1u : 0u;
}

/*------------------------- ֡��װ -----------------------------------------------*/

/* һ�� CSV�����,�¶�,ʪ��,����ѹ,����,ˮλ */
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
        pr = m->press_pa / 10u;           /* 0.1hPa Ϊ��λ */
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

/*------------------------- �������� ---------------------------------------------*/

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
        /* 1. ģ���ڲ��� */
        if (net_probe() == 0u)
        {
            s_online = 0;
            BSP_UART1_Printf("[net] ESP no response, retry in 5s\r\n");
            osDelay(5000);
            continue;
        }

        net_echo_off();
        net_set_mode();

        /* 2. ���ȵ㣨ʧ�� 5 ������ԣ��ȵ�û��ʱ��һֱͣ����һ���� */
        if (net_join() == 0u)
        {
            s_online = 0;
            BSP_UART1_Printf("[net] join wifi failed, retry in 5s\r\n");
            osDelay(5000);
            continue;
        }
        BSP_UART1_Printf("[net] wifi joined: %s\r\n", APP_WIFI_SSID);

        /* 3. ���� UDP "����"����ʵ����ģ���סĿ���ַ�� */
        if (net_open_udp() == 0u)
        {
            s_online = 0;
            BSP_UART1_Printf("[net] udp link failed, retry in 3s\r\n");
            osDelay(3000);
            continue;
        }
        BSP_UART1_Printf("[net] udp link ready -> %s:%u\r\n",
                         APP_UDP_TARGET_IP, (unsigned)APP_UDP_TARGET_PORT);

        /* 4. 1Hz �ϴ� */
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
                    net_close();       /* ����ʧ�ܣ��ص����ӣ���ȥ���� */
                    break;
                }
            }

            /* ������ʱ�̶��룬���ⷢ�ͺ�ʱ�ۻ���Ư�� */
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
