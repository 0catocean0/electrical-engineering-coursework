/* startup.c - 单片机启动文件：复位后把初值搬到内存、清零变量，然后进入 main */
#include <stdint.h>

extern const unsigned char rw_load[] __asm("Load$$RW_RAM$$Base");
extern unsigned char rw_base[]       __asm("Image$$RW_RAM$$Base");
extern unsigned char zi_base[]       __asm("Image$$RW_RAM$$ZI$$Base");
extern unsigned char zi_limit[]      __asm("Image$$RW_RAM$$ZI$$Limit");
int main(void);
void Reset_Handler(void);

static void Default_Handler(void) { for (;;) {} }

/* 中断向量表：第一项是栈顶地址（20KB 内存末尾），第二项是复位入口 */
__attribute__((used, section(".vectors")))
const uintptr_t vectors[] = {
    0x20005000u, (uintptr_t)Reset_Handler, (uintptr_t)Default_Handler, (uintptr_t)Default_Handler,
    (uintptr_t)Default_Handler, (uintptr_t)Default_Handler, (uintptr_t)Default_Handler, 0, 0, 0, 0,
    (uintptr_t)Default_Handler, (uintptr_t)Default_Handler, 0, (uintptr_t)Default_Handler,
    (uintptr_t)Default_Handler,
};

void Reset_Handler(void)
{
    const unsigned char *src = rw_load;
    for (unsigned char *dst = rw_base; dst < zi_base; ++dst) {
        *dst = *src++; /* 把有初值的变量复制到 RAM */
    }
    for (unsigned char *dst = zi_base; dst < zi_limit; ++dst) {
        *dst = 0;      /* 未初始化的变量清零 */
    }
    (void)main();
    for (;;) {}
}

/* 编译器偶尔会调用的简单内存复制和清零函数 */
void __aeabi_memcpy(void *out, const void *in, unsigned long n)
{
    unsigned char *d = out;
    const unsigned char *s = in;
    while (n--) {
        *d++ = *s++;
    }
}
void __aeabi_memcpy4(void *o, const void *i, unsigned long n) { __aeabi_memcpy(o, i, n); }
void __aeabi_memcpy8(void *o, const void *i, unsigned long n) { __aeabi_memcpy(o, i, n); }

void __aeabi_memclr(void *out, unsigned long n)
{
    unsigned char *d = out;
    while (n--) {
        *d++ = 0;
    }
}
void __aeabi_memclr4(void *o, unsigned long n) { __aeabi_memclr(o, n); }
void __aeabi_memclr8(void *o, unsigned long n) { __aeabi_memclr(o, n); }
