#include "app_init.h"
#include "app_data.h"
#include "app_display.h"
#include "app_net.h"
#include "bsp_uart3.h"
#include "bsp_uart1.h"
#include "app_sensor.h"
#include "bsp_aht20.h"
#include "bsp_bmp280.h"
#include "bsp_hx711.h"
#include "bsp_i2c.h"
#include "bsp_water.h"

/*=====================================================================================
 *  应用初始化
 *
 *  这段代码在 main() 里、调度器启动之前执行，所以可以放心用 HAL_Delay()。
 *  三个传感器的初始化都不会死等：器件不在线就直接返回失败，界面显示 "--"，
 *  不会因为没接传感器就卡住整个程序。
 *===================================================================================*/

void App_Init(void)
{
#if (APP_DEBUG_UART_ENABLE != 0)
    /* 调试口最先初始化，后面每一步都能打日志 */
    BSP_UART1_Init(APP_DEBUG_UART_BAUD);
    BSP_UART1_Printf("\r\n\r\n[boot] ---- CAT FEEDER boot ----\r\n");
    BSP_UART1_Printf("[boot] debug uart1 ready @%u\r\n", (unsigned)APP_DEBUG_UART_BAUD);
#endif

    /* 1. 软件 I2C 引脚（与 OLED 同一组，重复配置一次保证状态确定） */
    BSP_I2C_Init();

    /* 2. 数据黑板清零 */
    AppData_Init();

    /* 3. 水位 ADC1_IN0（PA0） */
    Water_Init();

    /* 4. AHT20 温湿度（约 50ms） */
    (void)AHT20_Init();

    /* 5. BMP280 大气压（自动扫描 0x76/0x77，约 50ms） */
    (void)BMP280_Init();

    /* 6. HX711 GPIO（内部等 400ms 上电稳定） */
    (void)HX711_Init();

    /* 7. USART3：按板间通信模式选择有线 UART 或 ESP8266 波特率 */
#if (APP_NET_ENABLE != 0)
#if (APP_LINK_MODE == APP_LINK_UART)
    BSP_UART3_Init(APP_LINK_UART_BAUD);
#else
    BSP_UART3_Init(APP_NET_UART_BAUD);
#endif
#endif

    /* 8. 开机自检画面，显示各传感器是否认到 */
    AppDisplay_BootScreen();
}

void App_RtosInit(void)
{
    /* 总线互斥量必须先建，任务里才能用 */
    BSP_I2C_LockInit();

    AppSensor_CreateTasks();
    AppDisplay_CreateTask();
    AppNet_CreateTask();
}
