#include "stm32f4xx.h"
#include "led.h"
#include "delay.h"
#include "adc.h"
#include "tim.h"
#include "dac.h"

int   TK;				//采样周期=TK*10ms		
int   TC;				//采样计数
float a_1=0.10;			//惯性系数			
float a=0.90;						
int XK;							
int YK;							
float Z;

int main(void)
{

    TK   = 1;
	  TC   = 1;  						
	  XK   = 0;
	  YK   = 0;
	
		LED_Init();         //初始化LED
		bsp_InitDAC();      //初始化DAC
    adc_init();         //初始化ADC
		TIM_Configuration();     //初始化定时器
		  
		while(1)         //循环点亮LED，指示程序正在运行
		{
				GPIO_ResetBits(GPIOE,GPIO_Pin_14);
			  delay_ms(200);
			  GPIO_SetBits(GPIOE,GPIO_Pin_14);
			  delay_ms(200);
		}
}



