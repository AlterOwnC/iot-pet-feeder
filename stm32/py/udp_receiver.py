#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ESP8266 UDP 传感器数据接收端（只用标准库，不需要 pip install）

用法：
    python udp_receiver.py                 # 监听 0.0.0.0:5000
    python udp_receiver.py --port 5000
    python udp_receiver.py --bind 192.168.43.101

数据帧格式（ESP 发来的一包就是一条）：
    序号,温度,湿度,大气压,重量,水位\\r\\n
    例：12,25.3,60.2,1013.2,nan,nan
    未接的传感器用 nan 表示

启动后会打印本机 IPv4 地址，必须把「连手机热点那个」填到 app_config.h 的
APP_UDP_TARGET_IP，重新编译下载，否则包会发到不存在的地址（现象：OLED 显示 N，
但本脚本一条也收不到）。
"""

import argparse
import socket
import sys
import time
from datetime import datetime

NO_DATA_HINT = """
--- 还没收到任何数据 ---
请按顺序检查：
  1. app_config.h 里的 APP_UDP_TARGET_IP 是否 == 上面列出的、连接热点的那个地址
     （最常见的错误：还留着占位符 192.168.43.100，或者填成了虚拟网卡/网关）
  2. ESP 和电脑是否连的是同一个热点
  3. Windows 防火墙是否允许 python.exe 的入站 UDP（网络为"公用"时默认会拦）
  4. 手机热点是否开了"客户端隔离/AP 隔离"
  5. 端口是否一致（默认 5000）
"""


def list_local_ips():
    """列出本机 IPv4 地址（不依赖第三方库）。"""
    ips = []
    try:
        hostname = socket.gethostname()
        for info in socket.getaddrinfo(hostname, None, socket.AF_INET):
            ip = info[4][0]
            if ip not in ips and not ip.startswith("127."):
                ips.append(ip)
    except OSError:
        pass

    # 用 UDP "连" 一下公网地址，拿到默认出口网卡的地址（不会真的发包）
    try:
        probe = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        probe.connect(("8.8.8.8", 80))
        ip = probe.getsockname()[0]
        probe.close()
        if ip not in ips and not ip.startswith("127."):
            ips.append(ip)
    except OSError:
        pass

    return ips


def to_float(text):
    """解析数字；nan / 空 / 非法值统一返回 None。"""
    text = text.strip()
    if not text or text.lower() in ("nan", "none", "null", "--", "-"):
        return None
    try:
        value = float(text)
    except ValueError:
        return None
    if value != value:  # NaN
        return None
    return value


def fmt(value, digits=1, unit=""):
    if value is None:
        return "--"
    if digits == 0:
        return "{:.0f}{}".format(value, unit)
    return "{:.{d}f}{}".format(value, unit, d=digits)


def main():
    parser = argparse.ArgumentParser(description="接收 ESP8266 通过 UDP 上传的传感器数据")
    parser.add_argument("--bind", default="0.0.0.0", help="本机监听地址，默认 0.0.0.0（所有网卡）")
    parser.add_argument("--port", type=int, default=5000, help="UDP 端口，默认 5000")
    args = parser.parse_args()

    ips = list_local_ips()
    print("=" * 66)
    print("本机 IPv4 地址（把「连手机热点那个」填到 APP_UDP_TARGET_IP）：")
    if ips:
        for ip in ips:
            note = ""
            if ip.startswith(("192.168.43.", "192.168.137.", "172.20.10.")):
                note = "   <-- 像手机热点网段"
            print("    {}{}".format(ip, note))
    else:
        print("    （没找到，请用 ipconfig 查看）")
    print("监听 UDP {}:{},  按 Ctrl+C 结束".format(args.bind, args.port))
    print("=" * 66)
    sys.stdout.write("等待数据 ...\n")
    sys.stdout.flush()

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.bind((args.bind, args.port))
    except OSError as exc:
        print("绑定 {}:{} 失败：{}".format(args.bind, args.port, exc))
        return 1
    sock.settimeout(1.0)

    total = 0
    bad = 0
    lost = 0
    last_seq = None
    last_rx = None
    started = time.time()
    last_stats = time.time()
    hint_shown = 0
    last_hint = 0.0

    try:
        while True:
            try:
                data, addr = sock.recvfrom(2048)
            except socket.timeout:
                now = time.time()
                # 从未收到过数据，或长时间收不到：给一次排查清单（最多 4 次）
                silent = now - (last_rx if last_rx else started)
                if (silent > 10.0) and (hint_shown < 4) and ((now - last_hint) > 15.0):
                    print(NO_DATA_HINT)
                    hint_shown += 1
                    last_hint = now
                continue

            now_ts = time.time()
            gap_ms = 0.0 if last_rx is None else (now_ts - last_rx) * 1000.0
            last_rx = now_ts

            line = data.decode("utf-8", errors="replace").strip()
            if not line:
                continue

            parts = line.split(",")
            total += 1

            if len(parts) < 6:
                bad += 1
                print("[BAD] {}  <= {}".format(addr[0], line))
                continue

            try:
                seq = int(parts[0].strip())
            except ValueError:
                seq = None

            temp = to_float(parts[1])
            hum = to_float(parts[2])
            press = to_float(parts[3])
            weight = to_float(parts[4])
            water = to_float(parts[5])

            if (seq is not None) and (last_seq is not None) and (seq > last_seq + 1):
                lost += seq - last_seq - 1
            if seq is not None:
                last_seq = seq

            print("[{}] from {:<15} #{:<5} T={:<6} H={:<6} P={:<10} W={:<6} L={:<4} dt={:.0f}ms".format(
                datetime.now().strftime("%H:%M:%S.%f")[:-3],
                addr[0],
                "--" if seq is None else seq,
                fmt(temp, 1, "C"),
                fmt(hum, 1, "%"),
                fmt(press, 1, "hPa"),
                fmt(weight, 0, "g"),
                fmt(water, 0, "%"),
                gap_ms,
            ))
            sys.stdout.flush()

            if total == 1:
                last_stats = time.time()      # 第一包到达时重新起算统计窗口

            if time.time() - last_stats >= 10.0:
                elapsed = max(time.time() - started, 0.001)
                print("--- 统计：收 {} 包，丢 {} 包，坏 {} 包，平均 {:.2f} 包/秒 ---".format(
                    total, lost, bad, total / elapsed))
                last_stats = time.time()

    except KeyboardInterrupt:
        print("\n正在退出 ...")
    finally:
        sock.close()
        elapsed = max(time.time() - started, 0.001)
        print("共收 {} 包，丢 {} 包，坏 {} 包，时长 {:.1f}s，平均 {:.2f} 包/秒".format(
            total, lost, bad, elapsed, total / elapsed))

    return 0


if __name__ == "__main__":
    sys.exit(main())
