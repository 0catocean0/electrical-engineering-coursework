#include "stm32f4xx.h"
#include "led.h"
#include "delay.h"
#include "adc.h"
#include "tim.h"
#include "dac.h"

int   TK;						//采样周期=TK*10ms
int   TC;						//采样计数	 
float a1=0.30;			//权值	
float a2=0.30;					
float a3=0.20;					
float a4=0.20;					
int XK,XK_1,XK_2,XK_3;							
int YK;							
float Z;

int main(void)
{

    TK   = 4;
	  TC   = 1;  						
	  XK   = 0;
	  XK_1   = 0;
	  XK_2   = 0;
	  XK_3   = 0;
	  YK   = 0;
	  Z=0;
	  
		LED_Init();			//LED初始化	
	  Sych_Init();		//初始化同步信号
		bsp_InitDAC();		//初始化DAC
    adc_init();			//初始化ADC
		TIM_Configuration();		//初始化定时器
		  
		while(1)     //循环点亮LED，指示程序正在运行
		{
				GPIO_ResetBits(GPIOE,GPIO_Pin_14);
			  delay_ms(100);
			  GPIO_SetBits(GPIOE,GPIO_Pin_14);
			  delay_ms(100);
		}
}



