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
input ulong MagicNumber = 20270101;
// Indicator handles
int fastEMAHandle;
int slowEMAHandle;
int rsiHandle;

//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(MagicNumber);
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

//+------------------------------------------------------------------+
//| AI TRADE PROTECTION TIMER                                        |
//+------------------------------------------------------------------+

void ManageHoldingTime()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC)
         != MagicNumber)
         continue;

      datetime openTime =
         (datetime)PositionGetInteger(POSITION_TIME);

      long elapsedSeconds = TimeCurrent() - openTime;

      if(elapsedSeconds >= HoldingMinutes * 60)
      {
         Print("AI PROTECTION: One-hour limit reached.");

         if(trade.PositionClose(ticket))
            Print("DEMO POSITION CLOSED BY TIMER.");
         else
            Print("CLOSE FAILED: ",
                  trade.ResultRetcodeDescription());
      }
   }
}

void OnTick()
{
ManageHoldingTime();
   // DEMO TESTING ONLY - NO ORDERS YET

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
//+------------------------------------------------------------------+
//|                 AI RISK GUARDIAN                                 |
//+------------------------------------------------------------------+

input double MaxRiskMoney = 10.0;

// Validate trade protection
bool RiskGuardianCheck(
   double entry,
   double stopLoss,
   double takeProfit,
   bool isBuy
)
{
   if(entry <= 0 || stopLoss <= 0 || takeProfit <= 0)
   {
      Print("RISK GUARDIAN: Invalid price.");
      return false;
   }

   if(isBuy)
   {
      if(stopLoss >= entry || takeProfit <= entry)
      {
         Print("RISK GUARDIAN: Invalid BUY protection.");
         return false;
      }
   }
   else
   {
      if(stopLoss <= entry || takeProfit >= entry)
      {
         Print("RISK GUARDIAN: Invalid SELL protection.");
         return false;
      }
   }

   Print("RISK GUARDIAN: Trade protection approved.");

   return true;
}

// Calculate safe trading volume
double CalculateSafeLotSize(
   double entry,
   double stopLoss,
   bool isBuy
)
{
   if(entry <= 0 || stopLoss <= 0)
      return 0.0;

   ENUM_ORDER_TYPE orderType =
      isBuy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;

   double lossForOneLot = 0;

   if(!OrderCalcProfit(
      orderType,
      _Symbol,
      1.0,
      entry,
      stopLoss,
      lossForOneLot
   ))
      return 0.0;

   double riskPerLot = MathAbs(lossForOneLot);

   if(riskPerLot <= 0)
      return 0.0;

   double lotSize = MaxRiskMoney / riskPerLot;

   double minLot = SymbolInfoDouble(
      _Symbol, SYMBOL_VOLUME_MIN
   );

   double maxLot = SymbolInfoDouble(
      _Symbol, SYMBOL_VOLUME_MAX
   );

   double lotStep = SymbolInfoDouble(
      _Symbol, SYMBOL_VOLUME_STEP
   );

   if(lotStep <= 0 || lotSize < minLot)
      return 0.0;

   lotSize = MathFloor(lotSize / lotStep) * lotStep;

   lotSize = MathMin(lotSize, maxLot);

   return NormalizeDouble(lotSize, 8);
}
