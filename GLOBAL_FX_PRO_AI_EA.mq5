//+------------------------------------------------------------------+
//|                  GLOBAL FX PRO AI EA                             |
//|                  DEMO DEVELOPMENT VERSION                        |
//+------------------------------------------------------------------+
#property copyright "GLOBAL-FX-PRO AI"
#property version   "1.00"
#property strict

#include <Trade/Trade.mqh>

CTrade trade;

// Trading settings
input double RiskPercent = 1.0;
input int StopLossPoints = 300;
input int TakeProfitPoints = 600;
input int FastEMA = 20;
input int SlowEMA = 50;
input int RSIPeriod = 14;
input int MaxOpenTrades = 1;
input int HoldingMinutes = 60;

// Indicator handles
int fastEMAHandle;
int slowEMAHandle;
int rsiHandle;

//+------------------------------------------------------------------+
int OnInit()
{
   fastEMAHandle = iMA(_Symbol, PERIOD_M5, FastEMA, 0,
                       MODE_EMA, PRICE_CLOSE);

   slowEMAHandle = iMA(_Symbol, PERIOD_M5, SlowEMA, 0,
                       MODE_EMA, PRICE_CLOSE);

   rsiHandle = iRSI(_Symbol, PERIOD_M5, RSIPeriod,
                    PRICE_CLOSE);

   if(fastEMAHandle == INVALID_HANDLE ||
      slowEMAHandle == INVALID_HANDLE ||
      rsiHandle == INVALID_HANDLE)
   {
      Print("Indicator initialization failed.");
      return INIT_FAILED;
   }

   Print("GLOBAL-FX-PRO AI EA initialized.");

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(fastEMAHandle);
   IndicatorRelease(slowEMAHandle);
   IndicatorRelease(rsiHandle);
}

//+------------------------------------------------------------------+
void OnTick()
{
   // DEMO TESTING ONLY - NO ORDERS YET

   if(PositionsTotal() >= MaxOpenTrades)
      return;

   double fastEMA[2];
   double slowEMA[2];
   double rsi[2];

   if(CopyBuffer(fastEMAHandle, 0, 0, 2, fastEMA) < 2)
      return;

   if(CopyBuffer(slowEMAHandle, 0, 0, 2, slowEMA) < 2)
      return;

   if(CopyBuffer(rsiHandle, 0, 0, 2, rsi) < 2)
      return;

   Print("GLOBAL-FX-PRO AI EA monitoring ", _Symbol,
         " | EMA20: ", fastEMA[0],
         " | EMA50: ", slowEMA[0],
         " | RSI: ", rsi[0]);
}
