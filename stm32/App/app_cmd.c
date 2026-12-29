#include "app_cmd.h"
#include "bsp_uart1.h"
#include "cmsis_os.h"
#include <stdio.h>
#include <string.h>

/*=====================================================================================
 *  app_cmd.c -- parse downlink feed command, de-dup, stage ACK.
 *
 *  NOTE: the feeder motor is NOT wired yet. This phase only verifies that the
 *  command frame arrives (printed on USART1) and that the ACK loops back to RK2206.
 *  TODO: call the real motor driver here once the actuator is connected.
 *===================================================================================*/

static uint32_t s_last_cmd_tick = 0;   /* tick of last received downlink command */
static int      s_last_id = -1;        /* last command id (for de-dup) */
static uint8_t  s_ack_pending = 0;     /* ACK waiting to be merged into uplink */
static int      s_ack_id = 0;
static int      s_ack_ok = 0;

/* Extract an integer field from a compact JSON: "key":value */
static int cmd_field_int(const char *buf, const char *key, int *out)
{
    char pat[24];
    const char *p;

    (void)snprintf(pat, sizeof(pat), "\"%s\":", key);
    p = strstr(buf, pat);
    if (p == NULL)
    {
        return 0;
    }
    return (sscanf(p + strlen(pat), "%d", out) == 1) ? 1 : 0;
}

void AppCmd_Parse(const char *payload, uint16_t len)
{
    int n = 0;
    int on = 0;
    int id = 0;
    int is_feed;
    int is_fan;

    (void)len;

    is_feed = (strstr(payload, "\"cmd\":\"feed\"") != NULL) ? 1 : 0;
    is_fan = (strstr(payload, "\"cmd\":\"fan\"") != NULL) ? 1 : 0;
    if ((is_feed == 0) && (is_fan == 0))
    {
        BSP_UART1_Printf("[cmd] unknown: %s\r\n", payload);
        return;
    }

    /* Only valid feed/fan frames refresh the link indicator on OLED. */
    s_last_cmd_tick = osKernelGetTickCount();

    if (is_feed != 0)
    {
        (void)cmd_field_int(payload, "n", &n);
        (void)cmd_field_int(payload, "id", &id);

        /* De-dup: same id executes only once (id==0 means no id, always run) */
        if ((id != 0) && (id == s_last_id))
        {
            BSP_UART1_Printf("[cmd] dup id=%d, skip\r\n", id);
            return;
        }
        s_last_id = id;

        if (n < 1) { n = 1; }
        if (n > 5) { n = 5; }

        BSP_UART1_Printf("[cmd] feed n=%d id=%d\r\n", n, id);

        /* TODO: drive the feeder motor for n portions (actuator not wired yet) */

        /* Stage ACK: {"v":1,"ack":<id>,"ok":1}, merged into next uplink frame */
        s_ack_pending = 1u;
        s_ack_id = id;
        s_ack_ok = 1;
        return;
    }

    (void)cmd_field_int(payload, "on", &on);
    (void)cmd_field_int(payload, "id", &id);

    if ((id != 0) && (id == s_last_id))
    {
        BSP_UART1_Printf("[cmd] dup id=%d, skip\r\n", id);
        return;
    }
    s_last_id = id;

    on = (on != 0) ? 1 : 0;
    BSP_UART1_Printf("[cmd] fan on=%d id=%d\r\n", on, id);

    /* TODO: drive the dryer fan here once the actuator is wired. */
    s_ack_pending = 1u;
    s_ack_id = id;
    s_ack_ok = 1;
}

uint8_t AppCmd_LinkActive(void)
{
    uint32_t now = osKernelGetTickCount();

    if (s_last_cmd_tick == 0u)
    {
        return 0u;
    }
    return ((now - s_last_cmd_tick) < 3000u) ? 1u : 0u;
}

uint8_t AppCmd_TakeAck(int *out_id, int *out_ok)
{
    if (s_ack_pending == 0u)
    {
        return 0u;
    }
    *out_id = s_ack_id;
    *out_ok = s_ack_ok;
    s_ack_pending = 0u;
    return 1u;
}
