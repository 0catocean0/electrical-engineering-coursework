/* display.h - 0.96 寸 SSD1306 OLED 显示函数声明 */
#ifndef DISPLAY_H
#define DISPLAY_H

#include <stdbool.h>
#include <stdint.h>

bool oled_begin(void);                                                 /* 初始化 OLED（自动试 0x3C 和 0x3D） */
void oled_clear(void);                                                 /* 清空显存 */
void oled_text(uint8_t x, uint8_t y, const char *text, uint8_t scale); /* 在显存写文字，scale=1 小字，2 大字 */
bool oled_refresh(void);                                               /* 把变化的内容发到屏幕上 */

#endif
