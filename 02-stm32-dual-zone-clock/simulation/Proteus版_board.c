#include "board.h"

/* STM32F103 GPIO, timer and clock registers from RM0008. Use the 8 MHz HSI. */
#define REG32(address) (*(volatile uint32_t *)(address))
#define RCC_CR REG32(0x40021000u)
#define RCC_CFGR REG32(0x40021004u)
#define RCC_APB2ENR REG32(0x40021018u)
#define RCC_APB1ENR REG32(0x4002101Cu)
#define RCC_CSR REG32(0x40021024u)
#define GPIOA 0x40010800u
#define GPIOB 0x40010C00u
#define GPIO_CRL(p) REG32((p) + 0u)
#define GPIO_CRH(p) REG32((p) + 4u)
#define GPIO_IDR(p) REG32((p) + 8u)
#define GPIO_BSRR(p) REG32((p) + 0x10u)
#define TIM3(offset) REG32(0x40000400u + (offset))
#define TICK_CONTROL REG32(0xE000E010u)
#define TICK_LOAD REG32(0xE000E014u)
#define TICK_VALUE REG32(0xE000E018u)
#define TICK_MASK 0x00FFFFFFu


#define DBGMCU_CR REG32(0xE0042004u)
#define IWDG_KR REG32(0x40003000u)
#define IWDG_PR REG32(0x40003004u)
#define IWDG_RLR REG32(0x40003008u)
#define IWDG_SR REG32(0x4000300Cu)
#define SCL (1u << 6)
#define SDA (1u << 7)
#define DQ  (1u << 1)
#define BUZZ (1u << 6)
#define KEYS (15u << 12)
#define CYCLES_PER_US 8u

static uint32_t milliseconds, old_ticks, remainder;
static uint16_t buzzer_frequency;

static void gpio_mode(uint32_t port, uint8_t pin, uint8_t mode)
{
    volatile uint32_t *cfg = pin < 8 ? &GPIO_CRL(port) : &GPIO_CRH(port);
    uint8_t shift = (uint8_t)((pin & 7u) * 4u);
    *cfg = (*cfg & ~(15u << shift)) | ((uint32_t)mode << shift);
}

void board_init(void)
{
    RCC_CR |= 1u; /* HSION */
    while ((RCC_CR & 2u) == 0) {}
    RCC_CFGR = 0;
    while ((RCC_CFGR & 12u) != 0) {}
    RCC_APB2ENR |= (1u << 2) | (1u << 3);
    RCC_APB1ENR |= (1u << 1);
    TICK_LOAD = TICK_MASK;
    TICK_VALUE = 0;
    TICK_CONTROL = 5u;

    GPIO_BSRR(GPIOA) = DQ | BUZZ;
    GPIO_BSRR(GPIOB) = SCL | SDA | KEYS;
    gpio_mode(GPIOA, 1, 6);  /* 2 MHz open drain, external 4.7 kΩ pull-up */
    gpio_mode(GPIOA, 6, 2);  /* buzzer idle high */
    gpio_mode(GPIOB, 6, 6);
    gpio_mode(GPIOB, 7, 6);
    for (uint8_t key = 12; key < 16; ++key) gpio_mode(GPIOB, key, 8);

}

uint32_t board_millis(void)
{
    uint32_t ticks = board_counter_us();
    uint32_t elapsed = (ticks - old_ticks) & TICK_MASK;
    old_ticks = ticks;
    milliseconds += elapsed / 8000u;
    remainder += elapsed % 8000u;
    milliseconds += remainder / 8000u;
    remainder %= 8000u;
    return milliseconds;
}

uint32_t board_counter_us(void) { return (TICK_MASK - TICK_VALUE) & TICK_MASK; }
uint32_t board_elapsed_us(uint32_t mark) { return ((board_counter_us() - mark) & TICK_MASK) / CYCLES_PER_US; }

void board_delay_us(uint32_t us)
{
    uint32_t mark = board_counter_us();
    while (board_elapsed_us(mark) < us) {}
}

void board_watchdog_feed(void) {}
uint8_t board_keys(void) { return (uint8_t)((~GPIO_IDR(GPIOB) >> 12) & 15u); }
bool board_sensor_high(void) { return (GPIO_IDR(GPIOA) & DQ) != 0; }
void board_sensor_drive(bool low) { GPIO_BSRR(GPIOA) = low ? DQ << 16 : DQ; }

void board_buzzer(uint16_t frequency)
{
    if (frequency == buzzer_frequency) return;
    buzzer_frequency = frequency;
    gpio_mode(GPIOA, 6, 2);
    TIM3(0) = 0;
    GPIO_BSRR(GPIOA) = BUZZ;
    if (frequency == 0) return;

    uint32_t period = 1000000u / frequency;
    TIM3(0x28) = 7;                         /* 1 MHz timer counter */
    TIM3(0x2c) = period - 1;
    TIM3(0x34) = period / 2;
    TIM3(0x18) = (6u << 4) | (1u << 3);     /* PWM mode 1 with preload */
    TIM3(0x20) = 3;                         /* CC1E, low-active CC1P */
    TIM3(0x14) = 1;
    gpio_mode(GPIOA, 6, 10);                /* TIM3_CH1 alternate push pull */
    TIM3(0) = 1;
}

static void lines(uint32_t mask, bool release)
{
    GPIO_BSRR(GPIOB) = release ? mask : mask << 16;
}

static bool clock_high(void)
{
    lines(SCL, true);
    uint32_t mark = board_counter_us();
    while ((GPIO_IDR(GPIOB) & SCL) == 0) {
        if (board_elapsed_us(mark) >= 250) return false;
    }
    board_delay_us(5);
    return true;
}

static bool start(void)
{
    lines(SDA, true);
    board_delay_us(5);
    if (!clock_high() || (GPIO_IDR(GPIOB) & SDA) == 0) return false;
    lines(SDA, false);
    board_delay_us(5);
    lines(SCL, false);
    return true;
}

static void stop(void)
{
    lines(SDA, false);
    board_delay_us(5);
    (void)clock_high();
    lines(SDA, true);
    board_delay_us(5);
}

static void recover(void)
{
    lines(SDA, true);
    for (uint8_t pulse = 0; pulse < 9 && !(GPIO_IDR(GPIOB) & SDA); ++pulse) {
        lines(SCL, false);
        board_delay_us(5);
        if (!clock_high()) break;
    }
    lines(SCL, false);
    stop();
}

static bool send(uint8_t value)
{
    for (uint8_t mask = 0x80; mask != 0; mask >>= 1) {
        lines(SDA, (value & mask) != 0);
        board_delay_us(5);
        if (!clock_high()) return false;
        lines(SCL, false);
    }
    lines(SDA, true);
    board_delay_us(5);
    if (!clock_high()) return false;
    bool acknowledged = (GPIO_IDR(GPIOB) & SDA) == 0;
    lines(SCL, false);
    return acknowledged;
}

static bool receive(uint8_t *byte, bool ack)
{
    uint8_t value = 0;
    lines(SDA, true);
    for (uint8_t bit = 0; bit < 8; ++bit) {
        board_delay_us(5);
        if (!clock_high()) return false;
        value = (uint8_t)((value << 1) | ((GPIO_IDR(GPIOB) & SDA) != 0));
        lines(SCL, false);
    }
    lines(SDA, !ack);
    board_delay_us(5);
    if (!clock_high()) return false;
    lines(SCL, false);
    lines(SDA, true);
    *byte = value;
    return true;
}

static bool begin(uint8_t address)
{
    if (!start()) {
        recover();
        if (!start()) return false;
    }
    return send(address);
}

bool i2c_write(uint8_t addr, const uint8_t *bytes, uint16_t size)
{
    bool ok = begin((uint8_t)(addr << 1));
    for (uint16_t i = 0; ok && i < size; ++i) ok = send(bytes[i]);
    stop();
    return ok;
}

bool i2c_read_reg(uint8_t addr, const uint8_t *reg, uint8_t reg_size, uint8_t *bytes, uint8_t size)
{
    bool ok = begin((uint8_t)(addr << 1));
    for (uint8_t i = 0; ok && i < reg_size; ++i) ok = send(reg[i]);
    ok = ok && start() && send((uint8_t)((addr << 1) | 1u));
    for (uint8_t i = 0; ok && i < size; ++i) ok = receive(&bytes[i], i + 1u < size);
    stop();
    return ok;
}

