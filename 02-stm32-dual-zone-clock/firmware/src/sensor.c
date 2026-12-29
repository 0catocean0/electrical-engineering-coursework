/* sensor.c - DHT11 单总线温湿度读取，接在 PA1（J3） */
#include "board.h"
#include "sensor.h"

/* 等 PA1 变成目标电平，超过 timeout_us 微秒就退出，避免没插传感器时卡死 */
static bool wait_for(bool high, uint32_t timeout_us)
{
    uint32_t mark = board_counter_us();
    while (board_sensor_high() != high) {
        if (board_elapsed_us(mark) >= timeout_us) {
            return false;
        }
    }
    return true;
}

/* 读一次 DHT11，分四步：发开始信号 -> 等应答 -> 读 40 位数据 -> 算校验和 */
static bool dht_read(int16_t *tenths, uint8_t *humidity)
{
    if (!board_sensor_high()) {
        return false; /* 平时数据线应该是高电平 */
    }

    /* 1. 主机拉低 20ms 叫醒 DHT11，然后松开总线 */
    board_sensor_drive(true);
    board_delay_us(20000);
    board_sensor_drive(false);

    /* 2. 等 DHT11 回应：先拉低 80us，再拉高 80us */
    board_delay_us(18);
    if (!wait_for(false, 105) || !wait_for(true, 125)) {
        return false;
    }
    uint32_t ack_high = board_counter_us();
    if (!wait_for(false, 125) || board_elapsed_us(ack_high) < 42) {
        return false;
    }

    /* 3. 连续读 40 位（5 个字节）：高电平短（约 26us）是 0，长（约 70us）是 1 */
    uint8_t data[5] = {0};
    for (uint8_t bit = 0; bit < 40; ++bit) {
        if (!wait_for(true, 100)) {
            return false;
        }
        uint32_t mark = board_counter_us();
        if (!wait_for(false, 105)) {
            return false;
        }
        uint32_t pulse = board_elapsed_us(mark);
        if (pulse < 12) {
            return false;
        }
        data[bit / 8] = (uint8_t)(data[bit / 8] << 1);
        if (pulse >= 47) {
            data[bit / 8] |= 1u;
        }
    }

    /* 4. 前 4 个字节相加应该等于第 5 个字节，同时顺便过滤明显不对的数 */
    uint8_t sum = (uint8_t)(data[0] + data[1] + data[2] + data[3]);
    if (sum != data[4] || data[0] > 100 || data[2] > 65 || (data[3] & 0x7f) > 9) {
        return false;
    }
    *tenths = (int16_t)(10 * data[2] + (data[3] & 0x7f));
    if (data[3] & 0x80) {
        *tenths = (int16_t)-*tenths;
    }
    *humidity = data[0];
    return true;
}

/* 每隔 3 秒读一次；偶尔一次失败先保留旧值，连续失败 3 次才显示无效 */
bool sensor_poll(Sensor *s, uint32_t now_ms)
{
    if ((int32_t)(now_ms - s->due_ms) < 0) {
        return false;
    }
    s->due_ms = now_ms + 3000;
    if (dht_read(&s->tenths, &s->humidity)) {
        s->valid = true;
        s->failures = 0;
        return true;
    }
    if (++s->failures >= 3) {
        s->valid = false;
        s->failures = 0;
    }
    return false;
}
