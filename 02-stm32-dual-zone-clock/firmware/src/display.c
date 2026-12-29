/* display.c - 0.96 寸 SSD1306 OLED 驱动（128x64，I2C 接口） */
#include "board.h"
#include "display.h"

#define WIDTH 128u    /* 横向 128 个像素 */
#define PAGE_COUNT 8u /* 纵向 64 个像素分成 8 页，每页 8 行 */

/* 5x7 点阵字库：每个字符存 5 列，低位在上面 */
static const uint8_t font[96][5] = {
    ['0'-32]={0x3e,0x51,0x49,0x45,0x3e}, ['1'-32]={0,0x42,0x7f,0x40,0},
    ['2'-32]={0x42,0x61,0x51,0x49,0x46}, ['3'-32]={0x21,0x41,0x45,0x4b,0x31},
    ['4'-32]={0x18,0x14,0x12,0x7f,0x10}, ['5'-32]={0x27,0x45,0x45,0x45,0x39},
    ['6'-32]={0x3c,0x4a,0x49,0x49,0x30}, ['7'-32]={1,0x71,9,5,3},
    ['8'-32]={0x36,0x49,0x49,0x49,0x36}, ['9'-32]={6,0x49,0x49,0x29,0x1e},
    ['A'-32]={0x7e,0x11,0x11,0x11,0x7e}, ['B'-32]={0x7f,0x49,0x49,0x49,0x36},
    ['C'-32]={0x3e,0x41,0x41,0x41,0x22}, ['D'-32]={0x7f,0x41,0x41,0x22,0x1c},
    ['E'-32]={0x7f,0x49,0x49,0x49,0x41}, ['F'-32]={0x7f,9,9,9,1},
    ['G'-32]={0x3e,0x41,0x49,0x49,0x7a}, ['H'-32]={0x7f,8,8,8,0x7f},
    ['I'-32]={0,0x41,0x7f,0x41,0},       ['J'-32]={0x20,0x40,0x41,0x3f,1},
    ['K'-32]={0x7f,8,0x14,0x22,0x41},    ['L'-32]={0x7f,0x40,0x40,0x40,0x40},
    ['M'-32]={0x7f,2,0x0c,2,0x7f},       ['N'-32]={0x7f,4,8,0x10,0x7f},
    ['O'-32]={0x3e,0x41,0x41,0x41,0x3e}, ['P'-32]={0x7f,9,9,9,6},
    ['Q'-32]={0x3e,0x41,0x51,0x21,0x5e}, ['R'-32]={0x7f,9,0x19,0x29,0x46},
    ['S'-32]={0x46,0x49,0x49,0x49,0x31}, ['T'-32]={1,1,0x7f,1,1},
    ['U'-32]={0x3f,0x40,0x40,0x40,0x3f}, ['V'-32]={0x1f,0x20,0x40,0x20,0x1f},
    ['W'-32]={0x3f,0x40,0x38,0x40,0x3f}, ['X'-32]={0x63,0x14,8,0x14,0x63},
    ['Y'-32]={7,8,0x70,8,7},             ['Z'-32]={0x61,0x51,0x49,0x45,0x43},
    ['-'-32]={8,8,8,8,8}, ['+'-32]={8,8,0x3e,8,8}, [':'-32]={0,0x36,0x36,0,0},
    ['.'-32]={0,0x60,0x60,0,0}, ['%'-32]={0x23,0x13,8,0x64,0x62},
    ['/'-32]={0x20,0x10,8,4,2}, ['>'-32]={0x41,0x22,0x14,8,0}, ['?'-32]={2,1,0x51,9,6},
};

static uint8_t frame[PAGE_COUNT][WIDTH]; /* 准备要画的新画面 */
static uint8_t sent[PAGE_COUNT][WIDTH];  /* 上一次已经发给屏幕的画面 */
static uint8_t address, known_pages;     /* OLED 地址，以及哪些页已经同步过 */

/* 初始化屏幕：试 0x3C 和 0x3D 两个地址，发一串开机命令 */
bool oled_begin(void)
{
    static const uint8_t init[] = {
        0x00, 0xae, 0xd5, 0x80, 0xa8, 0x3f, 0xd3, 0x00, 0x40,
        0x8d, 0x14, 0x20, 0x02, 0xa1, 0xc8, 0xda, 0x12, 0x81, 0x7f,
        0xd9, 0xf1, 0xdb, 0x40, 0xa4, 0xa6, 0x2e, 0xaf,
    };
    known_pages = 0;
    for (uint8_t a = 0x3c; a <= 0x3d; ++a) {
        if (i2c_write(a, init, sizeof init)) {
            address = a;
            return true;
        }
    }
    address = 0;
    return false;
}

/* 把新画面缓存全部清成黑屏 */
void oled_clear(void)
{
    for (uint8_t p = 0; p < PAGE_COUNT; ++p) {
        for (uint8_t x = 0; x < WIDTH; ++x) {
            frame[p][x] = 0;
        }
    }
}

/* 往缓存里写字符串，scale 用来控制字号（1 小字，2 放大两倍） */
void oled_text(uint8_t x, uint8_t y, const char *s, uint8_t scale)
{
    uint16_t sx = x;

    while (*s && sx < WIDTH) {
        unsigned char c = (unsigned char)*s;
        if (c < 32 || c > 127) {
            c = '?';
        }
        for (uint8_t col = 0; col < 5; ++col) {
            uint8_t bits = font[c - 32][col];
            for (uint8_t row = 0; row < 7; ++row) {
                if (!(bits & (1u << row))) {
                    continue;
                }
                for (uint8_t dy = 0; dy < scale; ++dy) {
                    for (uint8_t dx = 0; dx < scale; ++dx) {
                        uint16_t px = (uint16_t)(sx + col * scale + dx);
                        uint16_t py = (uint16_t)(y + row * scale + dy);
                        if (px < WIDTH && py < 64u) {
                            /* py>>3 是第几页（0~7），py&7 是这一页里的第几个点 */
                            frame[py >> 3][px] |= (uint8_t)(1u << (py & 7u));
                        }
                    }
                }
            }
        }
        s++;
        sx = (uint16_t)(sx + 6u * scale); /* 字符宽 5 列，加 1 列空隙 */
    }
}

/* 对比新旧画面，只把有变化的那几列发给 OLED，这样刷屏快也不闪烁 */
bool oled_refresh(void)
{
    if (!address) {
        return false;
    }
    for (uint8_t page = 0; page < PAGE_COUNT; ++page) {
        uint8_t bit = (uint8_t)(1u << page);
        uint8_t first = WIDTH;
        uint8_t last = 0;

        /* 找出这一页里最早和最晚发生变化的列号 */
        for (uint8_t x = 0; x < WIDTH; ++x) {
            if (!(known_pages & bit) || frame[page][x] != sent[page][x]) {
                if (first == WIDTH) {
                    first = x;
                }
                last = x;
            }
        }
        if (first == WIDTH) {
            continue; /* 这一页没变化，跳过 */
        }

        uint8_t cmd[] = {
            0x00,
            (uint8_t)(0xb0u + page),
            (uint8_t)(first & 15u),
            (uint8_t)(0x10u | (first >> 4))
        };
        uint8_t data[WIDTH + 1];
        data[0] = 0x40; /* 0x40 表示后面跟的是显示像素 */
        for (uint8_t x = first; x <= last; ++x) {
            data[1u + x - first] = frame[page][x];
        }

        if (!i2c_write(address, cmd, sizeof cmd) ||
            !i2c_write(address, data, (uint16_t)(last - first + 2u))) {
            address = 0;
            return false;
        }
        for (uint8_t x = first; x <= last; ++x) {
            sent[page][x] = frame[page][x];
        }
        known_pages |= bit;
    }
    return true;
}
