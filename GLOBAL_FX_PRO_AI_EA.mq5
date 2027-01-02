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
input int TradingStartHour = 7;
input int TradingEndHour = 20;
// AUTOMATIC TRADING SAFETY SWITCH
input bool EnableAutoTrading = false;
// Indicator handles
int fastEMAHandle;
int slowEMAHandle;
int rsiHandle;
// DAILY LOSS PROTECTION
double DailyStartingEquity = 0.0;
double DailyLossLimitPercent = 2.0;
int CurrentTradingDay = -1;
bool DailyLossLimitReached = false;
//+------------------------------------------------------------------+
// TRADING SESSION PROTECTION
bool IsTradingSessionOpen()
{
   MqlDateTime currentTime;
   TimeToStruct(TimeCurrent(), currentTime);

   int currentHour = currentTime.hour;

   if(TradingStartHour < 0 ||
      TradingStartHour > 23 ||
      TradingEndHour < 0 ||
      TradingEndHour > 23 ||
      TradingStartHour == TradingEndHour)
   {
      Print("AI ERROR: Invalid trading session settings.");
      return false;
   }

   bool sessionOpen;

   if(TradingStartHour < TradingEndHour)
   {
      sessionOpen =
         currentHour >= TradingStartHour &&
         currentHour < TradingEndHour;
   }
   else
   {
      sessionOpen =
         currentHour >= TradingStartHour ||
         currentHour < TradingEndHour;
   }

   if(!sessionOpen)
      Print("AI PROTECTION: Outside trading session.");

   return sessionOpen;
}
int OnInit() 
{
   // DEMO ACCOUNT ONLY PROTECTION
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) !=
      ACCOUNT_TRADE_MODE_DEMO)
   {
      Print("SAFETY BLOCK: DEMO ACCOUNT REQUIRED.");
      return INIT_FAILED;
   }

   Print("DEMO ACCOUNT VERIFIED.");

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

   if(fastEMAHandle != INVALID_HANDLE)
      IndicatorRelease(fastEMAHandle);

   if(slowEMAHandle != INVALID_HANDLE)
      IndicatorRelease(slowEMAHandle);

   if(rsiHandle != INVALID_HANDLE)
      IndicatorRelease(rsiHandle);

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
//+------------------------------------------------------------------+
//| ONE-OPEN-TRADE PROTECTION                                        |
//+------------------------------------------------------------------+

int CountMyOpenPositions()
{
   int count = 0;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      if(PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC) != MagicNumber)
         continue;

      count++;
   }

   return count;
}
void OnTick()
{
   ManageHoldingTime();
MonitorAccountEquity();

if(!CheckDailyLossLimit())
   return;
if(!IsTradingSessionOpen())
   return;
if(!EnableAutoTrading)
{
   Print("GLOBAL FX PRO AI: AUTO TRADING DISABLED.");
   return;
}


   // DEMO MONITORING - NO ORDERS PLACED
double fastEMA[1];
double slowEMA[1];
double rsi[1];

if(fastEMAHandle == INVALID_HANDLE ||
   slowEMAHandle == INVALID_HANDLE ||
   rsiHandle == INVALID_HANDLE)
{
   Print("AI ERROR: Invalid indicator handle.");
   return;
}

if(CopyBuffer(fastEMAHandle, 0, 1, 1, fastEMA) != 1)
{
   Print("AI ERROR: Fast EMA data unavailable. Error: ",
         GetLastError());
   return;
}

if(CopyBuffer(slowEMAHandle, 0, 1, 1, slowEMA) != 1)
{
   Print("AI ERROR: Slow EMA data unavailable. Error: ",
         GetLastError());
   return;
}

if(CopyBuffer(rsiHandle, 0, 1, 1, rsi) != 1)
{
   Print("AI ERROR: RSI data unavailable. Error: ",
         GetLastError());
   return;
}
   MqlTick tick;

  // VALIDATE LIVE MARKET PRICES
if(!SymbolInfoTick(_Symbol, tick))
{
   Print("AI ERROR: Unable to retrieve market tick. Error: ",
         GetLastError());
   return;
}

if(!MathIsValidNumber(tick.bid) ||
   !MathIsValidNumber(tick.ask) ||
   tick.bid <= 0 ||
   tick.ask <= 0 ||
   tick.ask < tick.bid)
{
   Print("AI ERROR: Invalid bid or ask prices. Signal rejected.");
   return;
} 
// VALIDATE INDICATOR VALUES
if(!MathIsValidNumber(fastEMA[0]) ||
   !MathIsValidNumber(slowEMA[0]) ||
   !MathIsValidNumber(rsi[0]) ||
   fastEMA[0] <= 0 ||
   slowEMA[0] <= 0 ||
   rsi[0] < 0 ||
   rsi[0] > 100)
{
   Print("AI ERROR: Invalid indicator values. Signal rejected.");
   return;
}

// CONFIRM BUY AND SELL SIGNALS
bool buySignal =
   fastEMA[0] > slowEMA[0] &&
   rsi[0] > 50 && rsi[0] < 70;

bool sellSignal =
   fastEMA[0] < slowEMA[0] &&
   rsi[0] < 50 && rsi[0] > 30;

if(buySignal && sellSignal)
{
   Print("AI ERROR: Conflicting signals. Trade rejected.");
   return;
}

if(!buySignal && !sellSignal)
{
   Print("GLOBAL FX PRO AI: WAIT - No confirmed signal.");
   return;
}

bool isBuy = buySignal;
   // SPREAD PROTECTION
double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);

if(point <= 0 || !MathIsValidNumber(point))
{
   Print("AI ERROR: Invalid symbol point value.");
   return;
}

double spreadPoints = (tick.ask - tick.bid) / point;

if(!MathIsValidNumber(spreadPoints) ||
   spreadPoints < 0)
{
   Print("AI ERROR: Invalid spread value.");
   return;
}

// Maximum permitted spread: 30 points
if(spreadPoints > 30)
{
   Print("AI PROTECTION: Spread too high. Signal rejected. Spread: ",
         spreadPoints, " points.");
   return;
}
   double entry = isBuy ? tick.ask : tick.bid;


   double stopLoss = isBuy ?
      entry - StopLossPoints * point :
      entry + StopLossPoints * point;

   double takeProfit = isBuy ?
      entry + TakeProfitPoints * point :
      entry - TakeProfitPoints * point;

   if(!RiskGuardianCheck(entry, stopLoss, takeProfit, isBuy))
      return;

   double lotSize = CalculateSafeLotSize(entry, stopLoss, isBuy);

   if(lotSize <= 0)
   {
      Print("RISK GUARDIAN: Safe lot size unavailable.");
      return;
   }

   Print("GLOBAL FX PRO AI SIGNAL: ",
         isBuy ? "BUY" : "SELL",
         " | Entry: ", entry,
         " | SL: ", stopLoss,
         " | TP: ", takeProfit,
         " | Safe Lot: ", lotSize);
}
//+------------------------------------------------------------------+
//|                 AI RISK GUARDIAN                                 |
//+------------------------------------------------------------------+
input double MaxRiskMoney = 0.10;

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

//+------------------------------------------------------------------+
//| GLOBAL FX PRO AI TRADE JOURNAL                                   |
//+------------------------------------------------------------------+
void OnTradeTransaction(

   const MqlTradeTransaction &trans,
   const MqlTradeRequest &request,
   const MqlTradeResult &result
)
{
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD)
      return;

   ulong dealTicket = trans.deal;

   if(dealTicket == 0)
      return;

   if(!HistoryDealSelect(dealTicket))
      return;

   long magic = HistoryDealGetInteger(
      dealTicket, DEAL_MAGIC
   );

   if((ulong)magic != MagicNumber)
      return;

   long entryType = HistoryDealGetInteger(
      dealTicket, DEAL_ENTRY
   );

   if(entryType != DEAL_ENTRY_OUT &&
      entryType != DEAL_ENTRY_OUT_BY)
      return;

   string symbol = HistoryDealGetString(
      dealTicket, DEAL_SYMBOL
   );

   long dealType = HistoryDealGetInteger(
      dealTicket, DEAL_TYPE
   );

   string direction =
      dealType == DEAL_TYPE_SELL ? "BUY" : "SELL";

   double exitPrice = HistoryDealGetDouble(
      dealTicket, DEAL_PRICE
   );

   double volume = HistoryDealGetDouble(
      dealTicket, DEAL_VOLUME
   );

   double profit = HistoryDealGetDouble(
      dealTicket, DEAL_PROFIT
   );

   double commission = HistoryDealGetDouble(
      dealTicket, DEAL_COMMISSION
   );

   double swap = HistoryDealGetDouble(
      dealTicket, DEAL_SWAP
   );

   datetime closeTime = (datetime)HistoryDealGetInteger(
      dealTicket, DEAL_TIME
   );

   int file = FileOpen(
      "GLOBAL_FX_PRO_AI_JOURNAL.csv",
      FILE_READ | FILE_WRITE | FILE_CSV | FILE_COMMON
   );

   if(file == INVALID_HANDLE)
   {
      Print("TRADE JOURNAL: File opening failed.");
      return;
   }

   FileSeek(file, 0, SEEK_END);

   FileWrite(
      file,
      TimeToString(closeTime),
      symbol,
      direction,
      volume,
      exitPrice,
      profit,
      commission,
      swap
   );

   FileClose(file);

   Print("TRADE JOURNAL: Closed trade recorded.");
}
//+------------------------------------------------------------------+
//| GLOBAL FX PRO AI ACCOUNT EQUITY MONITOR                          |
//+------------------------------------------------------------------+

void MonitorAccountEquity()
{
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);

   double floatingProfit = equity - balance;

   double drawdown = 0.0;

   if(balance > 0)
      drawdown = (balance - equity) / balance * 100.0;

   Print("===== AI EQUITY MONITOR =====");

   Print("Account Balance: ", balance);

   Print("Account Equity: ", equity);

   Print("Floating Profit/Loss: ", floatingProfit);

   Print("Account Drawdown: ", drawdown, "%");

   Print("=============================");
}
//+------------------------------------------------------------------+
//| GLOBAL FX PRO AI DAILY LOSS PROTECTION                           |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| PERSISTENT DAILY LOSS PROTECTION                                 |
//+------------------------------------------------------------------+
// CLOSE ALL GLOBAL FX PRO AI POSITIONS
void CloseMyOpenPositions()
{
   bool positionsRemain = false;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      ulong magic =
         (ulong)PositionGetInteger(POSITION_MAGIC);

      if(magic != MagicNumber)
         continue;

      string symbol =
         PositionGetString(POSITION_SYMBOL);

      if(trade.PositionClose(ticket))
      {
         uint retcode = trade.ResultRetcode();

         if(retcode == TRADE_RETCODE_DONE)
         {
            Print("AI PROTECTION: Close completed for ",
                  symbol);
         }
         else
         {
            Print("AI PROTECTION: Close not confirmed for ",
                  symbol, ". Result: ",
                  trade.ResultRetcodeDescription());
         }
      }
      else
      {
         Print("AI PROTECTION: Close request failed for ",
               symbol, ". Error: ",
               trade.ResultRetcodeDescription());
      }

      if(PositionSelectByTicket(ticket))
      {
         positionsRemain = true;
         Print("WARNING: Position still open on ", symbol);
      }
   }

   if(positionsRemain)
      Print("AI PROTECTION: More closing attempts needed.");
   else
      Print("AI PROTECTION: No matching open positions remain.");
}
bool CheckDailyLossLimit()
{
   MqlDateTime today;
   TimeToStruct(TimeCurrent(), today);
 
   int tradingDay =
      today.year * 10000 +
      today.mon * 100 +
      today.day;

   string baseKey =
      "GFXP_" +
      IntegerToString((long)AccountInfoInteger(ACCOUNT_LOGIN)) +
      "_" +
      IntegerToString((long)MagicNumber) +
      "_" +
      IntegerToString(tradingDay);

   string equityKey = baseKey + "_EQ";
   string lockKey = baseKey + "_LOCK";

   if(!GlobalVariableCheck(equityKey))
   {
      DailyStartingEquity =
         AccountInfoDouble(ACCOUNT_EQUITY);

      GlobalVariableSet(
         equityKey,
         DailyStartingEquity
      );

      GlobalVariableSet(lockKey, 0.0);
DailyLossLimitReached = false;
      Print("NEW DAY: Starting equity saved.");
   }

   DailyStartingEquity =
      GlobalVariableGet(equityKey);
      if(DailyStartingEquity <= 0)
{
   Print("AI PROTECTION: Invalid starting equity.");
   return false;
}

if(GlobalVariableGet(lockKey) >= 1.0)
{
   DailyLossLimitReached = true;

   Print("AI PROTECTION: DAILY LOCK ACTIVE.");

   CloseMyOpenPositions();

   int remainingPositions = 0;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);

      if(ticket == 0)
         continue;

      if((ulong)PositionGetInteger(POSITION_MAGIC)
         == MagicNumber)
      {
         remainingPositions++;
      }
   }

   Print("AI PROTECTION: Remaining positions: ",
         remainingPositions);

   return false;
}
   double currentEquity =
      AccountInfoDouble(ACCOUNT_EQUITY);

   double lossLimit =
      DailyStartingEquity *
      DailyLossLimitPercent / 100.0;

   double dailyLoss =
      DailyStartingEquity - currentEquity;
Print("===== DAILY LOSS MONITOR =====");
Print("Starting Equity: ", DailyStartingEquity);
Print("Current Equity: ", currentEquity);
Print("Daily Loss: ", dailyLoss);
Print("Daily Loss Limit: ", lossLimit);
Print("================================");
   if(dailyLoss >= lossLimit)
{
   DailyLossLimitReached = true;

   GlobalVariableSet(lockKey, 1.0);

   Print("AI PROTECTION: 2% DAILY LOSS LIMIT REACHED.");

   CloseMyOpenPositions();

   return false;
}

   return true;
}
