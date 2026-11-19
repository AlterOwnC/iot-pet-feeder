#ifndef __APP_CMD_H
#define __APP_CMD_H

#include <stdint.h>

/*=====================================================================================
 *  app_cmd.h -- downlink command handling (RK2206 -> ESP8266 -> STM32)
 *
 *  Downlink frame format (JSON, UTF-8, no spaces):
 *      {"cmd":"feed","n":2,"id":7}
 *  ACK frame (merged into the next periodic uplink frame):
 *      {"v":1,"ack":7,"ok":1}
 *===================================================================================*/

/* Parse a downlink command JSON frame. Drives the actuator and stages an ACK. */
void AppCmd_Parse(const char *payload, uint16_t len);

/* Link indicator: returns 1 if a downlink command was received within 3s. */
uint8_t AppCmd_LinkActive(void);

/* Fetch and clear the pending ACK. Returns 1 if pending, fills id/ok. */
uint8_t AppCmd_TakeAck(int *out_id, int *out_ok);

#endif /* __APP_CMD_H */
