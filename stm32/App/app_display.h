#ifndef __APP_DISPLAY_H
#define __APP_DISPLAY_H

#include "app_config.h"

/*=====================================================================================
 *  app_display.h  --  OLED 界面（4 行 8x16 大字号）
 *
 *  界面布局：
 *      T:25.3C H:60.2%    温度 / 湿度
 *      P:1013.2hPa        大气压
 *      Wt:1234g           重量（已去皮）
 *      Lv:62%             水位百分比
 *
 *  只重画"内容有变化"的行（用 OLED_UpdateArea 局部刷新），不会整屏闪烁。
 *  传感器没读到数据时对应位置显示 "--"。
 *===================================================================================*/

void AppDisplay_CreateTask(void);
void AppDisplay_BootScreen(void);       /* 开机自检画面（在调度器启动前调用） */

#endif /* __APP_DISPLAY_H */
