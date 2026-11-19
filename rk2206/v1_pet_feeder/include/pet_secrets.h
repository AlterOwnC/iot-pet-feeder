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

/*
 * pet_secrets.h -- WiFi 与华为云 IoTDA 凭据
 *
 * 本文件只保留占位符。真实值请写到同目录的 pet_secrets_local.h
 * （已被 .gitignore 忽略，不会进版本库）：
 *
 *     #define CFG_WIFI_SSID     "你的热点名"
 *     #define CFG_WIFI_PASSWD   "你的密码"
 *     #define CFG_IOTDA_HOST    "xxxx.st1.iotda-device.cn-south-1.myhuaweicloud.com"
 *     #define CFG_DEVICE_ID     "控制台里的设备 ID"
 *     #define CFG_CLIENT_ID     "设备ID_0_0_2026010100"
 *     #define CFG_DEVICE_SECRET "控制台生成的 HMAC 密码"
 *
 * 没有 pet_secrets_local.h 时使用下面的占位符：能编译、能烧录，但连不上热点和云平台。
 */

#ifndef __PET_SECRETS_H
#define __PET_SECRETS_H

/* GCC 5 以上都支持 __has_include；不支持时整段跳过，直接使用下面的占位符 */
#if defined(__has_include)
#  if __has_include("pet_secrets_local.h")
#    include "pet_secrets_local.h"
#  endif
#endif

/* ---- 以下为缺省占位符：pet_secrets_local.h 里定义了同名宏即可覆盖 ---- */

/* WiFi STA（手机热点，2.4G） */
#ifndef CFG_WIFI_SSID
#define CFG_WIFI_SSID     "YOUR_WIFI_SSID"
#endif

#ifndef CFG_WIFI_PASSWD
#define CFG_WIFI_PASSWD   "YOUR_WIFI_PASSWORD"
#endif

/* 华为云 IoTDA 接入（cn-south-1，1883 明文）
 * clientId 必须是 4 段：设备ID_0_0_时间戳；sign_type=0 表示不校验时间戳，
 * 所以固定时间戳 + 控制台生成的 HMAC 密码可以长期使用。
 * CFG_DEVICE_SECRET 存的是控制台生成的 HMAC 结果，不是原始设备密钥。 */
#ifndef CFG_IOTDA_HOST
#define CFG_IOTDA_HOST    "YOUR_INSTANCE.st1.iotda-device.cn-south-1.myhuaweicloud.com"
#endif

#ifndef CFG_DEVICE_ID
#define CFG_DEVICE_ID     "YOUR_DEVICE_ID"
#endif

#ifndef CFG_CLIENT_ID
#define CFG_CLIENT_ID     "YOUR_DEVICE_ID_0_0_2026010100"
#endif

#ifndef CFG_DEVICE_SECRET
#define CFG_DEVICE_SECRET "YOUR_HMAC_DEVICE_SECRET"
#endif

#endif /* __PET_SECRETS_H */
