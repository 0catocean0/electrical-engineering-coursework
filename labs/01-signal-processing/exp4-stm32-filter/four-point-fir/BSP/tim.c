#include "stm32f4xx.h"
#include "delay.h"
#include "led.h"
#include "adc.h"
#include "stdio.h"
#include "tim.h"
#include "dac.h"
#include "math.h"
extern int   TK;						
extern int   TC;							
float        i ;
int          ADCVALUE;											
extern float a1,a2,a3,a4;						
extern int   XK,XK_1,XK_2,XK_3;							
extern int   YK;							
extern float Z;

void TIM_Configuration(void)
{		TIM_TimeBaseInitTypeDef  TIM_TimeBaseStructure; 
		NVIC_InitTypeDef  NVIC_InitStructure; 	

		RCC_APB2PeriphClockCmd(RCC_APB2Periph_TIM8 , ENABLE);
		TIM_TimeBaseStructure.TIM_Period = 1679;         
		TIM_TimeBaseStructure.TIM_Prescaler = 499; 
		TIM_TimeBaseStructure.TIM_ClockDivision = 0x0;     
		TIM_TimeBaseStructure.TIM_CounterMode = TIM_CounterMode_Up;   
		TIM_TimeBaseInit(TIM8, &TIM_TimeBaseStructure); 

		TIM_ClearFlag(TIM8, TIM_FLAG_Update); 
		
		NVIC_InitStructure.NVIC_IRQChannel = TIM8_UP_TIM13_IRQn ; 
		NVIC_InitStructure.NVIC_IRQChannelPreemptionPriority = 1; 
		NVIC_InitStructure.NVIC_IRQChannelSubPriority = 0; 
		NVIC_InitStructure.NVIC_IRQChannelCmd = ENABLE; 
		NVIC_Init(&NVIC_InitStructure); 
		TIM_ITConfig(TIM8, TIM_IT_Update, ENABLE);
		TIM_Cmd(TIM8,ENABLE);
	
}
	


void TIM8_UP_TIM13_IRQHandler(void)
{


		TIM_ClearITPendingBit(TIM8,TIM_IT_Update);

		TC--;							
  	 if(TC==0)
      {
	       ADCVALUE=ADC_GetConversionValue( ADC1);
				 XK=ADCVALUE-2048;
         i   = a1 * XK;
	       i   = i+Z;
	       YK  = (int)i+2048;		
	       DAC_SetChannel1Data(DAC_Align_12b_R,YK);
				 Z = a2*XK_1+a3*XK_2+a4*XK_3;
	       XK_3=XK_2;
         XK_2=XK_1;
         XK_1=XK;
         TC=TK;										
    	}
   
}
