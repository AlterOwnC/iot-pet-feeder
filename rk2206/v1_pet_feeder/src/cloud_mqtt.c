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

#include <poll.h>

#include "MQTTClient.h"
#include "cJSON.h"
#include "los_task.h"
#include "los_mux.h"

#include "cloud_mqtt.h"
#include "link_udp.h"
#include "app_state.h"
#include "pet_config.h"
#include "pet_secrets.h"

#define MQTT_BUF_LEN 1024

static unsigned char sendBuf[MQTT_BUF_LEN];
static unsigned char readBuf[MQTT_BUF_LEN];

static Network network;
static MQTTClient client;

static char topic_report[128];
static char topic_cmd[128];

/* 应答命令（先回，不等执行结果） */
static void mqtt_reply(const char *request_id, int result_code)
{
    char rsptopic[160];
    char payload[160];
    MQTTMessage message;

    snprintf(rsptopic, sizeof(rsptopic),
             "$oc/devices/%s/sys/commands/response/request_id=%s",
             CFG_DEVICE_ID, request_id);
    snprintf(payload, sizeof(payload),
             "{\"result_code\":%d,\"response_name\":\"COMMAND_RESPONSE\","
             "\"paras\":{\"result\":\"%s\"}}",
             result_code, (result_code == 0) ? "success" : "failed");

    memset(&message, 0, sizeof(message));
    message.qos = 0;
    message.retained = 0;
    message.payload = payload;
    message.payloadlen = strlen(payload);

    if (MQTTPublish(&client, rsptopic, &message) != 0) {
        printf("[cloud] reply publish fail\n");
        g_mqtt_ok = 0;
    }
}

/* 属性上报（cJSON 组包，即用即释放） */
static void publish_props(void)
{
    sensor_state_t s;
    cJSON *root;
    cJSON *arr;
    cJSON *item;
    cJSON *props;
    char *out;

    LOS_MuxPend(g_state_mutex, LOS_WAIT_FOREVER);
    s = g_sensor;
    LOS_MuxPost(g_state_mutex);

    root = cJSON_CreateObject();
    if (root == NULL) {
        return;
    }
    arr = cJSON_AddArrayToObject(root, "services");
    item = cJSON_CreateObject();
    cJSON_AddStringToObject(item, "service_id", "data");
    props = cJSON_CreateObject();
    cJSON_AddItemToObject(item, "properties", props);

    /* 华为云 data 服务，decimal 属性：temp(温度)/humi(湿度)/bmp(气压) */
    cJSON_AddNumberToObject(props, "temp", s.temp_x10 / 10.0);
    cJSON_AddNumberToObject(props, "humi", s.humi_x10 / 10.0);
    cJSON_AddNumberToObject(props, "bmp", s.press_x10 / 10.0);

    cJSON_AddItemToArray(arr, item);

    out = cJSON_PrintUnformatted(root);
    if (out != NULL) {
        MQTTMessage msg;
        memset(&msg, 0, sizeof(msg));
        msg.qos = 0;
        msg.retained = 0;
        msg.payload = out;
        msg.payloadlen = strlen(out);
        if (MQTTPublish(&client, topic_report, &msg) != 0) {
            printf("[cloud] props publish fail\n");
            g_mqtt_ok = 0;
        } else {
            printf("[cloud] props ok\n");
        }
        cJSON_free(out);
    }
    cJSON_Delete(root);
}

/* 命令回调：先应答，再解析并转发 */
static void mqtt_message_arrived(MessageData *data)
{
    char rid[40] = {0};
    const char *p;
    cJSON *root;
    const char *name;
    cJSON *paras;

    /* 1. 取 request_id 并立刻应答 */
    p = strstr(data->topicName->lenstring.data, "request_id=");
    if (p != NULL) {
        strncpy(rid, p + 11, sizeof(rid) - 1);
        mqtt_reply(rid, 0);
    }

    /* 2. 解析命令 */
    root = cJSON_ParseWithLength((const char *)data->message->payload,
                                 data->message->payloadlen);
    if (root == NULL) {
        return;
    }

    name = cJSON_GetStringValue(cJSON_GetObjectItem(root, "command_name"));
    paras = cJSON_GetObjectItem(root, "paras");

    if (name != NULL && strcmp(name, "feed") == 0) {
        cJSON *portions = (paras != NULL) ? cJSON_GetObjectItem(paras, "portions") : NULL;
        int n = (portions != NULL) ? (int)cJSON_GetNumberValue(portions) : 1;
        char frame[64];
        int id;

        if (n < 1) {
            n = 1;
        }
        if (n > 5) {
            n = 5;
        }

        id = (int)(++g_cmd_id);
        snprintf(frame, sizeof(frame), "{\"cmd\":\"feed\",\"n\":%d,\"id\":%d}", n, id);

        if (link_send_to_stm32(frame) != 0) {
            mqtt_reply(rid, 1); /* STM32 离线，命令下发失败 */
        } else {
            g_feed_count++;
            publish_props(); /* 执行后立即补报一次 */
        }
    }

    if (name != NULL && strcmp(name, "CMD") == 0) {
        cJSON *fan_item = (paras != NULL) ? cJSON_GetObjectItem(paras, "FAN") : NULL;
        char frame[64];
        int fan_on;
        int id;

        if (fan_item != NULL && cJSON_IsBool(fan_item)) {
            fan_on = cJSON_IsTrue(fan_item) ? 1 : 0;
            id = (int)(++g_cmd_id);
            snprintf(frame, sizeof(frame), "{\"cmd\":\"fan\",\"on\":%d,\"id\":%d}",
                     fan_on, id);
            printf("[cloud] CMD received, FAN=%s\n",
                   (fan_on != 0) ? "true" : "false");
            if (link_send_to_stm32(frame) != 0) {
                mqtt_reply(rid, 1); /* 串口下行失败 */
            }
        } else {
            char *pstr = (paras != NULL) ? cJSON_PrintUnformatted(paras) : NULL;
            printf("[cloud] CMD received, paras=%s\n", (pstr != NULL) ? pstr : "{}");
            if (pstr != NULL) {
                cJSON_free(pstr);
            }
        }
    }
    /* laser / pump / fan / servo 预留，后续扩展 */

    cJSON_Delete(root);
}

/* 建立 MQTT 连接并订阅命令主题；成功返回 0 */
static int mqtt_connect(void)
{
    int rc;

    NetworkInit(&network);
    rc = NetworkConnect(&network, CFG_IOTDA_HOST, CFG_CLOUD_PORT);
    if (rc != 0) {
        printf("[cloud] network connect fail %d\n", rc);
        return -1;
    }

    MQTTClientInit(&client, &network, 2000, sendBuf, sizeof(sendBuf),
                   readBuf, sizeof(readBuf));

    {
        MQTTString clientId = MQTTString_initializer;
        MQTTString userName = MQTTString_initializer;
        MQTTString password = MQTTString_initializer;
        MQTTPacket_connectData data = MQTTPacket_connectData_initializer;

        clientId.cstring = (char *)CFG_CLIENT_ID;
        userName.cstring = (char *)CFG_DEVICE_ID;
        password.cstring = (char *)CFG_DEVICE_SECRET;

        data.clientID = clientId;
        data.username = userName;
        data.password = password;
        data.willFlag = 0;
        data.MQTTVersion = 4;        /* MQTT 3.1.1 */
        data.keepAliveInterval = CFG_CLOUD_KEEPALIVE;
        data.cleansession = 1;

        rc = MQTTConnect(&client, &data);
        if (rc != 0) {
            printf("[cloud] MQTTConnect fail %d\n", rc);
            NetworkDisconnect(&network);
            return -1;
        }
    }

    snprintf(topic_report, sizeof(topic_report),
             "$oc/devices/%s/sys/properties/report", CFG_DEVICE_ID);
    snprintf(topic_cmd, sizeof(topic_cmd),
             "$oc/devices/%s/sys/commands/#", CFG_DEVICE_ID);

    rc = MQTTSubscribe(&client, topic_cmd, 0, mqtt_message_arrived);
    if (rc != 0) {
        printf("[cloud] MQTTSubscribe fail %d\n", rc);
        MQTTDisconnect(&client);
        NetworkDisconnect(&network);
        return -1;
    }

    printf("[cloud] MQTT connected, sub=%s\n", topic_cmd);
    return 0;
}

static void mqtt_disconnect(void)
{
    MQTTDisconnect(&client);
    NetworkDisconnect(&network);
}

/*
 * cloud_task_entry -- MQTT 全生命周期状态机（在既有线程内循环，
 * 不重复建线程）。退避 2/4/8s 封顶。
 */
void cloud_task_entry(void *arg)
{
    int backoff = CFG_MQTT_BACKOFF_MIN_MS;
    uint32_t next_report;

    (void)arg;

    printf("[cloud] host=%s dev=%.8s...\n", CFG_IOTDA_HOST, CFG_DEVICE_ID);

    while (1) {
        /* 等 WiFi 就绪 */
        if (!g_wifi_ready) {
            LOS_Msleep(1000);
            continue;
        }

        if (mqtt_connect() != 0) {
            printf("[cloud] connect fail, retry in %dms\n", backoff);
            LOS_Msleep(backoff);
            backoff *= 2;
            if (backoff > CFG_MQTT_BACKOFF_MAX_MS) {
                backoff = CFG_MQTT_BACKOFF_MAX_MS;
            }
            continue;
        }

        g_mqtt_ok = 1;
        backoff = CFG_MQTT_BACKOFF_MIN_MS;
        next_report = (uint32_t)LOS_Tick2MS((UINT32)LOS_TickCountGet());

        while (g_mqtt_ok && g_wifi_ready) {
            uint32_t now = (uint32_t)LOS_Tick2MS((UINT32)LOS_TickCountGet());
            int rc;

            if ((int32_t)(now - next_report) >= 0) {
                publish_props();
                next_report = now + CFG_CLOUD_PERIOD_MS;
            }

            rc = MQTTYield(&client, 1000);
            if (rc != 0) {
                printf("[cloud] yield fail %d, reconnect\n", rc);
                g_mqtt_ok = 0;
                break;
            }
        }

        mqtt_disconnect();
        g_mqtt_ok = 0;
        printf("[cloud] disconnected, reconnect in %dms\n", backoff);
        LOS_Msleep(backoff);
        backoff *= 2;
        if (backoff > CFG_MQTT_BACKOFF_MAX_MS) {
            backoff = CFG_MQTT_BACKOFF_MAX_MS;
        }
    }
}
