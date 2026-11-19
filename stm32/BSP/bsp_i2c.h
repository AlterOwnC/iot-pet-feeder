#ifndef __BSP_I2C_H
#define __BSP_I2C_H

#include "app_config.h"

/*=====================================================================================
 *  bsp_i2c.h  --  软件模拟 I2C（与 OLED 共用 PB6/PB7）
 *
 *  为什么不用硬件 I2C1：
 *  本工程的 OLED 驱动是软件 I2C（开漏输出 + 延时翻转），硬件 I2C1 虽然也初始化在
 *  PB6/PB7 上，但引脚被软件 I2C 占用，HAL_I2C_* 实际没有波形。所以 AHT20/BMP280
 *  必须复用这条软件总线，本文件就是给它们用的"读"能力（OLED 驱动只有写）。
 *
 *  读写互斥：因为 OLED 和两个传感器挂在同一条总线上，两个任务同时访问会互相破坏时序，
 *  所以提供 BSP_I2C_Lock()/Unlock()，OLED 刷新和传感器读写都要先拿锁。
 *===================================================================================*/

/* 返回值约定：0 = 成功（收到 ACK），1 = 失败（NACK / 无响应） */

void    BSP_I2C_Init(void);                 /* 引脚初始化为开漏输出，并释放总线 */
void    BSP_I2C_BusRecover(void);           /* 总线异常（SDA 被拉死）时发 9 个时钟恢复 */

void    BSP_I2C_LockInit(void);             /* 创建总线互斥量（在调度器启动前调用） */
void    BSP_I2C_Lock(void);
void    BSP_I2C_Unlock(void);

void    BSP_I2C_Start(void);
void    BSP_I2C_Stop(void);
uint8_t BSP_I2C_WriteByte(uint8_t byte);    /* 0 = ACK，1 = NACK */
uint8_t BSP_I2C_ReadByte(uint8_t ack);      /* ack: 1 = 应答继续读，0 = NACK 结束 */

uint8_t BSP_I2C_WriteBytes(uint8_t addr7, const uint8_t *buf, uint8_t len);
uint8_t BSP_I2C_ReadBytes(uint8_t addr7, uint8_t *buf, uint8_t len);
uint8_t BSP_I2C_WriteReg(uint8_t addr7, uint8_t reg, uint8_t value);
uint8_t BSP_I2C_ReadRegs(uint8_t addr7, uint8_t reg, uint8_t *buf, uint8_t len);
uint8_t BSP_I2C_Ping(uint8_t addr7);        /* 0 = 器件存在 */

#endif /* __BSP_I2C_H */
