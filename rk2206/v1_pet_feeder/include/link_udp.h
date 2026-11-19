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

#ifndef __LINK_UDP_H
#define __LINK_UDP_H

/* UDP 服务端线程：收包、解析、链路健康判定 */
void link_task_entry(void *arg);

/* 向 STM32 下行命令帧；对端离线返回 -1 */
int link_send_to_stm32(const char *json);

#endif /* __LINK_UDP_H */
