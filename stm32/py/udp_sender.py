# -*- coding: utf-8 -*-
"""
udp_sender.py -- 向 RK2206 发 UDP 测试包，验证 RK2206 的 UDP 接收是否正常。

用法（电脑连同一热点 AlterOwnC_hotspot 后运行）：
    python udp_sender.py [RK2206_IP] [次数]

作用：
    模拟 STM32 经 ESP8266 发来的 JSON 帧，直接发到 RK2206 的 6666 端口。
    若 RK2206 串口打印 "[udp] RX ..." 或 60s 心跳里 rx 增加 -> RK2206 接收正常（问题在 ESP8266 发送侧）。
    若 RK2206 无反应 -> RK2206 接收侧有问题（需查 recvfrom/bind）。
"""
import socket
import sys
import time

RK_IP = sys.argv[1] if len(sys.argv) > 1 else "192.168.173.35"
RK_PORT = 6666
COUNT = int(sys.argv[2]) if len(sys.argv) > 2 else 5

# 模拟 STM32 发的 JSON 帧（文档 7.1.1 定点整数格式）
MSG = '{"v":1,"seq":%d,"temp":253,"humi":602,"press":10132,"weight":1234,"water":62}'

s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
print("==> sending to %s:%d, %d times" % (RK_IP, RK_PORT, COUNT))
for i in range(1, COUNT + 1):
    msg = MSG % i
    s.sendto(msg.encode(), (RK_IP, RK_PORT))
    print("  #%d sent %d bytes: %s" % (i, len(msg), msg))
    time.sleep(1.0)
s.close()
print("==> done. Check RK2206 serial for [udp] RX ...")
