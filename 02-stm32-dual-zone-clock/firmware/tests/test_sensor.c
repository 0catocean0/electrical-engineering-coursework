#include "board.h"
#include "sensor.h"
#include <assert.h>
#include <stdio.h>

static uint32_t now, falling, released;
static bool connected = true, low, dht_started;

uint32_t board_counter_us(void) { return now++; }
uint32_t board_elapsed_us(uint32_t mark) { return now++ - mark; }
void board_delay_us(uint32_t delay) { now += delay; }

void board_sensor_drive(bool state)
{
    if (state) { low = true; falling = now; return; }
    if (!low) return;
    low = false;
    released = now;
    dht_started = connected && (now - falling >= 18000);
}

bool board_sensor_high(void)
{
    unsigned t = now++ - released;
    if (low) return false;
    if (connected && dht_started && t >= 27) {
        if (t < 107) return false;
        if (t < 187) return true;
        t -= 187;
        const uint8_t message[] = {62, 0, 24, 3, 89};
        for (uint8_t i = 0; i < 40; ++i) {
            unsigned high = (message[i / 8] & (0x80u >> (i % 8))) ? 70u : 26u;
            if (t < 50) return false;
            if (t < 50u + high) return true;
            t -= 50u + high;
        }
        return t >= 50;
    }
    return true;
}

int main(void)
{
    Sensor s = {0};
    assert(sensor_poll(&s, 0));
    assert(s.valid && s.humidity == 62 && s.tenths == 243);
    assert(!sensor_poll(&s, 2999));
    board_delay_us(3000000);
    assert(sensor_poll(&s, 3000));
    puts("DHT11: bit-timing waveform, checksum, 24.3 C / 62% RH and 3s cadence passed.");

    connected = false;
    s = (Sensor){0};
    assert(!sensor_poll(&s, 0) && !s.valid);
    puts("DHT11 disconnected: returns promptly without blocking.");
    return 0;
}
