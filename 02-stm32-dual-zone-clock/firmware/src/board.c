/* board.c - STM32F103C8T6 底层驱动：时钟、计时、看门狗、蜂鸣器 PWM 和软件 I2C */
#include "board.h"

/* 寄存器读写宏 */
#define REG32(address) (*(volatile uint32_t *)(address))

/* 时钟控制寄存器 */
#define RCC_CR      REG32(0x40021000u)
#define RCC_CFGR    REG32(0x40021004u)
#define RCC_APB2ENR REG32(0x40021018u) /* GPIOA/GPIOB 时钟开关 */
#define RCC_APB1ENR REG32(0x4002101Cu) /* TIM3 时钟开关 */
#define RCC_CSR     REG32(0x40021024u) /* 低速内部时钟 LSI 开关（给看门狗用） */

/* GPIOA、GPIOB 寄存器 */
#define GPIOA        0x40010800u
#define GPIOB        0x40010C00u
#define GPIO_CRL(p)  REG32((p) + 0x00u) /* 引脚 0~7 模式配置 */
#define GPIO_CRH(p)  REG32((p) + 0x04u) /* 引脚 8~15 模式配置 */
#define GPIO_IDR(p)  REG32((p) + 0x08u) /* 读引脚电平 */
#define GPIO_BSRR(p) REG32((p) + 0x10u) /* 低 16 位拉高，高 16 位拉低 */

/* GPIO 常用模式值（2MHz 速度） */
#define GPIO_OUT_PP  2u  /* 普通推挽输出 */
#define GPIO_OUT_OD  6u  /* 普通开漏输出 */
#define GPIO_IN_PU   8u  /* 上拉/下拉输入 */
#define GPIO_AF_PP   10u /* 复用推挽输出（定时器 PWM 用） */

/* TIM3 定时器寄存器（用来给 PA6 无源蜂鸣器输出方波） */
#define TIM3_BASE    0x40000400u
#define TIM3_CR1     REG32(TIM3_BASE + 0x00u) /* 控制寄存器：启动/停止 */
#define TIM3_EGR     REG32(TIM3_BASE + 0x14u) /* 事件寄存器：让分频和周期立刻生效 */
#define TIM3_CCMR1   REG32(TIM3_BASE + 0x18u) /* 通道 1 输出模式配置 */
#define TIM3_CCER    REG32(TIM3_BASE + 0x20u) /* 通道 1 输出使能和极性 */
#define TIM3_PSC     REG32(TIM3_BASE + 0x28u) /* 预分频系数 */
#define TIM3_ARR     REG32(TIM3_BASE + 0x2Cu) /* 自动重装值（决定音调频率） */
#define TIM3_CCR1    REG32(TIM3_BASE + 0x34u) /* 比较值（决定占空比） */

/* 内核 DWT 周期计数器：8MHz 主频下每微秒走 8 个数 */
#define DEMCR       REG32(0xE000EDFCu)
#define DWT_CONTROL REG32(0xE0001000u)
#define DWT_COUNT   REG32(0xE0001004u)

/* 独立看门狗寄存器 */
#define DBGMCU_CR   REG32(0xE0042004u) /* 调试暂停时让看门狗跟着停 */
#define IWDG_KR     REG32(0x40003000u) /* 写 0x5555 解锁，0xAAAA 喂狗，0xCCCC 启动 */
#define IWDG_PR     REG32(0x40003004u) /* 分频系数 */
#define IWDG_RLR    REG32(0x40003008u) /* 倒计时初值 */
#define IWDG_SR     REG32(0x4000300Cu) /* 状态位 */

/* 板子接线对应的引脚位 */
#define SCL  (1u << 6)    /* PB6：I2C 时钟线（接 OLED 和 DS3231） */
#define SDA  (1u << 7)    /* PB7：I2C 数据线（接 OLED 和 DS3231） */
#define DQ   (1u << 1)    /* PA1：DHT11 数据脚 */
#define BUZZ (1u << 6)    /* PA6：无源蜂鸣器控制脚（低电平响） */
#define KEYS (15u << 12)  /* PB12~PB15：四个按键 */
#define CYCLES_PER_US 8u  /* 8MHz 下 1us 等于 8 个时钟周期 */

static uint32_t milliseconds, old_ticks, remainder;
static uint16_t buzzer_frequency; /* 记住当前频率，避免重复配置定时器产生杂音 */

/* 设置某个引脚的输入输出模式 */
static void gpio_mode(uint32_t port, uint8_t pin, uint8_t mode)
{
    volatile uint32_t *cfg;
    uint8_t shift;

    if (pin < 8) {
        cfg = &GPIO_CRL(port);
    } else {
        cfg = &GPIO_CRH(port);
    }
    shift = (uint8_t)((pin & 7u) * 4u);
    *cfg = (*cfg & ~(15u << shift)) | ((uint32_t)mode << shift);
}

/* 上电初始化：时钟 -> 计时器 -> 引脚 -> 看门狗 */
void board_init(void)
{
    /* 用内部 8MHz 时钟 HSI 作为系统时钟，不分频 */
    RCC_CR |= 1u;
    while ((RCC_CR & 2u) == 0) {}
    RCC_CFGR = 0;
    while ((RCC_CFGR & 12u) != 0) {}

    /* 打开 GPIOA、GPIOB 和 TIM3 的时钟 */
    RCC_APB2ENR |= (1u << 2) | (1u << 3);
    RCC_APB1ENR |= (1u << 1);

    /* 打开内核 DWT 计数器，用来做精确延时和毫秒计时 */
    DEMCR |= 1u << 24;
    DWT_COUNT = 0;
    DWT_CONTROL |= 1u;

    /* 先把输出引脚拉高，免得上电瞬间蜂鸣器乱响或总线被拉低 */
    GPIO_BSRR(GPIOA) = DQ | BUZZ;
    GPIO_BSRR(GPIOB) = SCL | SDA | KEYS;
    gpio_mode(GPIOA, 1, GPIO_OUT_OD); /* PA1 开漏，靠模块上的 4.7k 上拉电阻拉高 */
    gpio_mode(GPIOA, 6, GPIO_OUT_PP); /* PA6 平时高电平，蜂鸣器保持静音 */
    gpio_mode(GPIOB, 6, GPIO_OUT_OD); /* PB6 (SCL) 开漏 */
    gpio_mode(GPIOB, 7, GPIO_OUT_OD); /* PB7 (SDA) 开漏 */
    for (uint8_t key = 12; key < 16; ++key) {
        gpio_mode(GPIOB, key, GPIO_IN_PU); /* PB12~15 内部上拉输入，按下接地变低 */
    }

    /* 开启独立看门狗：约 4 秒不喂狗就自动复位 */
    DBGMCU_CR |= 1u << 8;
    RCC_CSR |= 1u;
    uint32_t mark = board_counter_us();
    while ((RCC_CSR & 2u) == 0 && board_elapsed_us(mark) < 10000u) {}
    if (RCC_CSR & 2u) {
        IWDG_KR = 0x5555;
        IWDG_PR = 4;      /* 40kHz / 64 = 625Hz */
        IWDG_RLR = 2500;  /* 2500 / 625 ≈ 4 秒 */
        mark = board_counter_us();
        while (IWDG_SR != 0 && board_elapsed_us(mark) < 10000u) {}
        IWDG_KR = 0xAAAA;
        IWDG_KR = 0xCCCC;
    }
}

/* 返回开机后的毫秒数，余数留到下次加，避免长时间跑偏 */
uint32_t board_millis(void)
{
    uint32_t ticks = DWT_COUNT;
    uint32_t elapsed = ticks - old_ticks;
    old_ticks = ticks;
    milliseconds += elapsed / 8000u; /* 8MHz 下 8000 个周期是 1ms */
    remainder += elapsed % 8000u;
    milliseconds += remainder / 8000u;
    remainder %= 8000u;
    return milliseconds;
}

uint32_t board_counter_us(void)
{
    return DWT_COUNT;
}

uint32_t board_elapsed_us(uint32_t mark)
{
    return (DWT_COUNT - mark) / CYCLES_PER_US;
}

void board_delay_us(uint32_t us)
{
    uint32_t mark = DWT_COUNT;
    while (DWT_COUNT - mark < us * CYCLES_PER_US) {}
}

void board_watchdog_feed(void)
{
    IWDG_KR = 0xAAAA;
}

/* 按键按下为低电平，这里取反后 1 表示按下，方便上层判断 */
uint8_t board_keys(void)
{
    return (uint8_t)((~GPIO_IDR(GPIOB) >> 12) & 15u);
}

bool board_sensor_high(void)
{
    return (GPIO_IDR(GPIOA) & DQ) != 0;
}

void board_sensor_drive(bool low)
{
    if (low) {
        GPIO_BSRR(GPIOA) = DQ << 16; /* 拉低 */
    } else {
        GPIO_BSRR(GPIOA) = DQ;       /* 松开，让上拉电阻拉高 */
    }
}

/* 控制无源蜂鸣器发声：用 TIM3_CH1 输出 50% 占空比方波，频率传 0 就停响 */
void board_buzzer(uint16_t frequency)
{
    if (frequency == buzzer_frequency) {
        return;
    }
    buzzer_frequency = frequency;

    /* 先停定时器，把 PA6 拉高确保静音 */
    gpio_mode(GPIOA, 6, GPIO_OUT_PP);
    TIM3_CR1 = 0;
    GPIO_BSRR(GPIOA) = BUZZ;
    if (frequency == 0) {
        return;
    }

    uint32_t period = 1000000u / frequency;
    TIM3_PSC = 7;                        /* 8MHz / (7 + 1) = 1MHz，每计数一次是 1us */
    TIM3_ARR = period - 1;               /* 周期决定音调 */
    TIM3_CCR1 = period / 2;              /* 占空比 50%，声音最响 */
    TIM3_CCMR1 = (6u << 4) | (1u << 3);  /* PWM 模式 1，开启预装载 */
    TIM3_CCER = 3;                       /* 使能通道 1 输出，低电平有效（适配 PNP 蜂鸣器模块） */
    TIM3_EGR = 1;                        /* 马上装载上面的参数 */
    gpio_mode(GPIOA, 6, GPIO_AF_PP);     /* 把 PA6 交给 TIM3 输出方波 */
    TIM3_CR1 = 1;                        /* 启动 TIM3 */
}

/* ----------------- 下面是软件模拟 I2C（PB6=SCL, PB7=SDA） ----------------- */

/* 松开(true)或拉低(false) SCL / SDA 线 */
static void lines(uint32_t mask, bool release)
{
    if (release) {
        GPIO_BSRR(GPIOB) = mask;
    } else {
        GPIO_BSRR(GPIOB) = mask << 16;
    }
}

/* 松开时钟线并等它真的变高（防止有从机临时拉住 SCL） */
static bool clock_high(void)
{
    lines(SCL, true);
    uint32_t mark = board_counter_us();
    while ((GPIO_IDR(GPIOB) & SCL) == 0) {
        if (board_elapsed_us(mark) >= 250) {
            return false;
        }
    }
    board_delay_us(5); /* 保持 5us，速率大约 100kHz */
    return true;
}

/* 起始信号：SCL 为高时，SDA 从高拉低 */
static bool start(void)
{
    lines(SDA, true);
    board_delay_us(5);
    if (!clock_high() || (GPIO_IDR(GPIOB) & SDA) == 0) {
        return false;
    }
    lines(SDA, false);
    board_delay_us(5);
    lines(SCL, false);
    return true;
}

/* 停止信号：SCL 为高时，SDA 从低放高 */
static void stop(void)
{
    lines(SDA, false);
    board_delay_us(5);
    (void)clock_high();
    lines(SDA, true);
    board_delay_us(5);
}

/* 万一复位时总线卡死（从机拉着 SDA 不放），多发几个时钟把它放开 */
static void recover(void)
{
    lines(SDA, true);
    for (uint8_t pulse = 0; pulse < 9 && !(GPIO_IDR(GPIOB) & SDA); ++pulse) {
        lines(SCL, false);
        board_delay_us(5);
        if (!clock_high()) {
            break;
        }
    }
    lines(SCL, false);
    stop();
}

/* 发一个字节（先发高位），最后读一次从机应答 ACK（低电平算收到） */
static bool send(uint8_t value)
{
    for (uint8_t mask = 0x80; mask != 0; mask >>= 1) {
        lines(SDA, (value & mask) != 0);
        board_delay_us(5);
        if (!clock_high()) {
            return false;
        }
        lines(SCL, false);
    }
    lines(SDA, true);
    board_delay_us(5);
    if (!clock_high()) {
        return false;
    }
    bool ack = (GPIO_IDR(GPIOB) & SDA) == 0;
    lines(SCL, false);
    return ack;
}

/* 收一个字节（先收高位），ack 为 true 表示还要继续读，false 表示读完结束 */
static bool receive(uint8_t *byte, bool ack)
{
    uint8_t value = 0;
    lines(SDA, true);
    for (uint8_t bit = 0; bit < 8; ++bit) {
        board_delay_us(5);
        if (!clock_high()) {
            return false;
        }
        value = (uint8_t)(value << 1);
        if (GPIO_IDR(GPIOB) & SDA) {
            value |= 1u;
        }
        lines(SCL, false);
    }
    lines(SDA, !ack);
    board_delay_us(5);
    if (!clock_high()) {
        return false;
    }
    lines(SCL, false);
    lines(SDA, true);
    *byte = value;
    return true;
}

/* 发起始信号并寻址，第一次启动失败就尝试恢复一下总线再试 */
static bool begin(uint8_t address)
{
    if (!start()) {
        recover();
        if (!start()) {
            return false;
        }
    }
    return send(address);
}

/* 往指定 7 位地址的器件连续写数据 */
bool i2c_write(uint8_t addr, const uint8_t *bytes, uint16_t size)
{
    bool ok = begin((uint8_t)(addr << 1)); /* 最后一位 0 表示写 */
    for (uint16_t i = 0; ok && i < size; ++i) {
        ok = send(bytes[i]);
    }
    stop();
    return ok;
}

/* 先写寄存器地址，再重新发起始信号连续读数据 */
bool i2c_read_reg(uint8_t addr, const uint8_t *reg, uint8_t reg_size, uint8_t *bytes, uint8_t size)
{
    bool ok = begin((uint8_t)(addr << 1));
    for (uint8_t i = 0; ok && i < reg_size; ++i) {
        ok = send(reg[i]);
    }
    ok = ok && start() && send((uint8_t)((addr << 1) | 1u)); /* 最后一位 1 表示读 */
    for (uint8_t i = 0; ok && i < size; ++i) {
        ok = receive(&bytes[i], i + 1u < size);
    }
    stop();
    return ok;
}
