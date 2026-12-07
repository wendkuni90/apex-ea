//+------------------------------------------------------------------+
//|                                               MarketAnalyzer.mqh  |
//|     Project APEX v0.2 - Lot 4 : MarketAnalyzer (structure & vol)  |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE. Classe le marche, ne decide rien :      |
//|  aucune emission de signal, aucun scoring, aucun ordre.           |
//|  PLAN v0.2 6 (structure, canal LATERAL, volatilite), 5.4          |
//|  (suffisance des donnees, CopyBuffer complets et finis, ATR > 0), |
//|  11 (MarketState). Arbitrages Lot 4 : Q1 desaccord M15/M5,        |
//|  Q2 canal EMA20_M5[i] / ATR_M5[1], Q3 Bars(M5) >= reqEMA(Mid)+N,  |
//|  Q4 TF du snapshot, Q5 pas de module MarketData.                  |
//|  Lectures sur bougies cloturees uniquement (index >= 1).          |
//+------------------------------------------------------------------+
#ifndef APEX_MARKETANALYZER_MQH
#define APEX_MARKETANALYZER_MQH

#include "Types.mqh"
#include "Logger.mqh"
#include "Configuration.mqh"

enum ENUM_APEX_STRUCT
  {
   STRUCT_TRANSITION = 0,
   STRUCT_HAUSSIER   = 1,
   STRUCT_BAISSIER   = 2,
   STRUCT_LATERAL    = 3
  };

enum ENUM_APEX_VOL
  {
   VOL_FAIBLE  = 0,
   VOL_NORMALE = 1,
   VOL_ELEVEE  = 2,
   VOL_EXTREME = 3
  };

enum ENUM_APEX_DATA
  {
   DATA_OK           = 0,
   DATA_INSUFFISANTE = 1,
   DATA_INVALIDE     = 2
  };

//==================================================================
//  MarketState (PLAN 11) + diagnostic journalise.
//  Si data != DATA_OK, structure/volatility ne sont PAS calculees :
//  valeurs de repli STRUCT_TRANSITION / VOL_EXTREME, jamais exploitables.
//==================================================================
struct MarketState
  {
   ENUM_APEX_STRUCT  structure;
   ENUM_APEX_VOL     volatility;
   double            adxM15, atrRatioM1, containment;
   datetime          barTime;
   ENUM_APEX_DATA    data;
   string            motif;
   int               alignCtx, alignTrend;
   double            atrM5, atrM1, atrMaM1, halfWidth;
  };

//==================================================================
//  Entrees de la classification (valeurs lues, toutes a index >= 1).
//  emaMidTrend[k], closeTrend[k] : bougie k+1 du TF tendance, k < N.
//  atrEntry[k] : ATR du TF d'entree a la bougie k+1, k < MA.
//==================================================================
struct MarketInputs
  {
   double            emaCtxFast, emaCtxMid, emaCtxSlow;
   double            emaTrFast, emaTrSlow;
   double            adxCtx, atrTrend;
   double            emaMidTrend[];
   double            closeTrend[];
   double            atrEntry[];
   datetime          barTime;
  };

//==================================================================
//  Fournisseur de donnees injecte (production : CApexMt5MarketData).
//  Les copies sont en ordre serie : dst[0] = bougie 'start'.
//==================================================================
interface IApexMarketData
  {
   int  BarsCount(const string symbol, const ENUM_TIMEFRAMES tf);
   int  CreateEMA(const string symbol, const ENUM_TIMEFRAMES tf, const int period);
   int  CreateADX(const string symbol, const ENUM_TIMEFRAMES tf, const int period);
   int  CreateATR(const string symbol, const ENUM_TIMEFRAMES tf, const int period);
   int  CopyBuf(const int handle, const int start, const int count, double &dst[]);
   int  CopyCloses(const string symbol, const ENUM_TIMEFRAMES tf, const int start, const int count, double &dst[]);
   int  CopyTimes(const string symbol, const ENUM_TIMEFRAMES tf, const int start, const int count, datetime &dst[]);
   void Release(const int handle);
  };

class CApexMt5MarketData : public IApexMarketData
  {
public:
   int  BarsCount(const string symbol, const ENUM_TIMEFRAMES tf)
     { return Bars(symbol, tf); }
   int  CreateEMA(const string symbol, const ENUM_TIMEFRAMES tf, const int period)
     { return iMA(symbol, tf, period, 0, MODE_EMA, PRICE_CLOSE); }
   int  CreateADX(const string symbol, const ENUM_TIMEFRAMES tf, const int period)
     { return iADXWilder(symbol, tf, period); }
   int  CreateATR(const string symbol, const ENUM_TIMEFRAMES tf, const int period)
     { return iATR(symbol, tf, period); }
   int  CopyBuf(const int handle, const int start, const int count, double &dst[])
     { ArraySetAsSeries(dst, true); return CopyBuffer(handle, 0, start, count, dst); }
   int  CopyCloses(const string symbol, const ENUM_TIMEFRAMES tf, const int start, const int count, double &dst[])
     { ArraySetAsSeries(dst, true); return CopyClose(symbol, tf, start, count, dst); }
   int  CopyTimes(const string symbol, const ENUM_TIMEFRAMES tf, const int start, const int count, datetime &dst[])
     { ArraySetAsSeries(dst, true); return CopyTime(symbol, tf, start, count, dst); }
   void Release(const int handle)
     { if(handle != INVALID_HANDLE) IndicatorRelease(handle); }
  };

//==================================================================
//  CApexMarketAnalyzer
//==================================================================
class CApexMarketAnalyzer
  {
private:
   IApexMarketData  *m_md;
   SApexConfig       m_cfg;
   string            m_symbol;
   bool              m_ready;
   datetime          m_lastBar;
   int               m_hEmaCtx[3];
   int               m_hEmaTr[3];
   int               m_hAdx, m_hAtrTr, m_hAtrEn;

   void              ResetState(MarketState &st) const;
   ENUM_APEX_DATA    Fail(MarketState &st, const ENUM_APEX_DATA code, const string motif) const;
   bool              Read1(const int handle, double &v);
   bool              CanRead(void) const;
   bool              ReadBarTime(datetime &barTime);
   bool              AllFinite(const double &a[]) const;

public:
                     CApexMarketAnalyzer(void);
                    ~CApexMarketAnalyzer(void) { Release(); }

   //--- PLAN 5.4 (formules litterales)
   int               ReqEMA(const int p, const int m) const   { return p + m; }
   int               ReqADX(const int p, const int m) const   { return 2 * p + m; }
   int               ReqRSI(const int p, const int m) const   { return p + m + 2; }
   int               ReqATR(const int p, const int m) const   { return p + m; }
   int               ReqATRMA(const SApexConfig &cfg) const;
   int               ReqFract(const SApexConfig &cfg) const;
   void              BarsRequired(const SApexConfig &cfg, int &ctx, int &trend, int &entry) const;
   int               ChannelBarsRequired(const SApexConfig &cfg) const;

   //--- Logique pure (PLAN 6 + arbitrages Q1/Q2)
   int               Alignment(const double fast, const double mid, const double slow) const;
   bool              Disagreement(const int aCtx, const int aTrend) const;
   double            Containment(const double &close[], const double &ema[], const int n, const double w) const;
   ENUM_APEX_STRUCT  ClassifyStructure(const SApexConfig &cfg, const int aCtx, const int aTrend,
                                       const double adx, const double containment) const;
   ENUM_APEX_VOL     ClassifyVolatility(const SApexConfig &cfg, const double ratio) const;
   ENUM_APEX_DATA    Evaluate(const SApexConfig &cfg, const MarketInputs &in, MarketState &st) const;

   //--- Couche de donnees
   bool              Init(const SApexConfig &cfg, const string symbol, IApexMarketData *md, string &reason);
   bool              NewEntryBar(datetime &barTime);
   ENUM_APEX_DATA    Classify(MarketState &st);
   void              Release(void);

   //--- Journalisation
   string            StructText(const ENUM_APEX_STRUCT s) const;
   string            VolText(const ENUM_APEX_VOL v) const;
   string            DataText(const ENUM_APEX_DATA d) const;
   void              LogRequirements(CApexLogger &log);
   string            StateText(const MarketState &st) const;
   void              LogState(const MarketState &st, CApexLogger &log) const;
  };

//+------------------------------------------------------------------+
CApexMarketAnalyzer::CApexMarketAnalyzer(void)
  {
   m_md      = NULL;
   m_symbol  = "";
   m_ready   = false;
   m_lastBar = 0;
   for(int k = 0; k < 3; k++) { m_hEmaCtx[k] = INVALID_HANDLE; m_hEmaTr[k] = INVALID_HANDLE; }
   m_hAdx   = INVALID_HANDLE;
   m_hAtrTr = INVALID_HANDLE;
   m_hAtrEn = INVALID_HANDLE;
  }

//+------------------------------------------------------------------+
int CApexMarketAnalyzer::ReqATRMA(const SApexConfig &cfg) const
  {
   return cfg.atrPeriod + cfg.volATRMAPeriod + cfg.warmupMargin;
  }
int CApexMarketAnalyzer::ReqFract(const SApexConfig &cfg) const
  {
   return cfg.structLookbackBars + cfg.structFractalDepth + 1;
  }
void CApexMarketAnalyzer::BarsRequired(const SApexConfig &cfg, int &ctx, int &trend, int &entry) const
  {
   int m = cfg.warmupMargin;
   ctx   = MathMax(ReqEMA(cfg.emaSlow, m), MathMax(ReqADX(cfg.adxPeriod, m), ReqATR(cfg.atrPeriod, m)));
   trend = MathMax(ReqEMA(cfg.emaSlow, m), MathMax(ReqATR(cfg.atrPeriod, m), ReqFract(cfg)));
   entry = MathMax(ReqRSI(cfg.rsiPeriod, m), MathMax(ReqATR(cfg.atrPeriod, m), ReqATRMA(cfg)));
  }
//--- Q3 : historique du canal, independant des formules du 5.4
int CApexMarketAnalyzer::ChannelBarsRequired(const SApexConfig &cfg) const
  {
   return ReqEMA(cfg.emaMid, cfg.warmupMargin) + cfg.structLookbackBars;
  }

//+------------------------------------------------------------------+
//| +1 : fast > mid > slow ; -1 : fast < mid < slow ; 0 : neutre      |
//+------------------------------------------------------------------+
int CApexMarketAnalyzer::Alignment(const double fast, const double mid, const double slow) const
  {
   if(fast > mid && mid > slow) return  1;
   if(fast < mid && mid < slow) return -1;
   return 0;
  }
//--- Q1 : au moins un TF aligne et alignements differents
bool CApexMarketAnalyzer::Disagreement(const int aCtx, const int aTrend) const
  {
   return (aCtx != 0 || aTrend != 0) && (aCtx != aTrend);
  }
//--- Q2 : |close[i] - EMA20[i]| <= w, i = 1..N, w constant
double CApexMarketAnalyzer::Containment(const double &close[], const double &ema[], const int n,
                                        const double w) const
  {
   int inside = 0;
   for(int k = 0; k < n; k++)
      if(MathAbs(close[k] - ema[k]) <= w)
         inside++;
   return (double)inside / (double)n;
  }
//--- PLAN 6, priorites 2 -> 4 (la priorite 1, EXTREME, est portee par 'volatility')
ENUM_APEX_STRUCT CApexMarketAnalyzer::ClassifyStructure(const SApexConfig &cfg, const int aCtx, const int aTrend,
                                                         const double adx, const double containment) const
  {
   if(aCtx ==  1 && aTrend ==  1 && adx >= cfg.adxTrendMin) return STRUCT_HAUSSIER;
   if(aCtx == -1 && aTrend == -1 && adx >= cfg.adxTrendMin) return STRUCT_BAISSIER;
   if(Disagreement(aCtx, aTrend))                          return STRUCT_TRANSITION;
   if(adx <= cfg.adxRangeMax && containment >= cfg.rangeContainment) return STRUCT_LATERAL;
   return STRUCT_TRANSITION;
  }
ENUM_APEX_VOL CApexMarketAnalyzer::ClassifyVolatility(const SApexConfig &cfg, const double ratio) const
  {
   if(ratio < cfg.volFaibleMax)  return VOL_FAIBLE;
   if(ratio < cfg.volNormaleMax) return VOL_NORMALE;
   if(ratio < cfg.volExtremeMin) return VOL_ELEVEE;
   return VOL_EXTREME;
  }

//+------------------------------------------------------------------+
void CApexMarketAnalyzer::ResetState(MarketState &st) const
  {
   st.structure   = STRUCT_TRANSITION;
   st.volatility  = VOL_EXTREME;
   st.adxM15      = 0.0;
   st.atrRatioM1  = 0.0;
   st.containment = 0.0;
   st.barTime     = 0;
   st.data        = DATA_INVALIDE;
   st.motif       = "";
   st.alignCtx    = 0;
   st.alignTrend  = 0;
   st.atrM5       = 0.0;
   st.atrM1       = 0.0;
   st.atrMaM1     = 0.0;
   st.halfWidth   = 0.0;
  }
ENUM_APEX_DATA CApexMarketAnalyzer::Fail(MarketState &st, const ENUM_APEX_DATA code, const string motif) const
  {
   datetime t = st.barTime;
   ResetState(st);
   st.barTime = t;
   st.data    = code;
   st.motif   = motif;
   return code;
  }
bool CApexMarketAnalyzer::AllFinite(const double &a[]) const
  {
   int n = ArraySize(a);
   for(int k = 0; k < n; k++)
      if(!MathIsValidNumber(a[k]))
         return false;
   return true;
  }

//+------------------------------------------------------------------+
//| Classification pure : PLAN 5.4 (finitude, ATR > 0) puis 6         |
//+------------------------------------------------------------------+
ENUM_APEX_DATA CApexMarketAnalyzer::Evaluate(const SApexConfig &cfg, const MarketInputs &in, MarketState &st) const
  {
   ResetState(st);
   st.barTime = in.barTime;
   int n  = cfg.structLookbackBars;
   int ma = cfg.volATRMAPeriod;
   if(n < 1 || ma < 1 || ArraySize(in.emaMidTrend) != n || ArraySize(in.closeTrend) != n ||
      ArraySize(in.atrEntry) != ma)
      return Fail(st, DATA_INVALIDE, "series incompletes (N=" + (string)n + ", MA=" + (string)ma + ")");
   if(!MathIsValidNumber(in.emaCtxFast) || !MathIsValidNumber(in.emaCtxMid) || !MathIsValidNumber(in.emaCtxSlow) ||
      !MathIsValidNumber(in.emaTrFast)  || !MathIsValidNumber(in.emaTrSlow) ||
      !MathIsValidNumber(in.adxCtx)     || !MathIsValidNumber(in.atrTrend))
      return Fail(st, DATA_INVALIDE, "valeur indicateur non finie");
   if(!AllFinite(in.emaMidTrend) || !AllFinite(in.closeTrend) || !AllFinite(in.atrEntry))
      return Fail(st, DATA_INVALIDE, "serie non finie");

   double sum = 0.0;
   for(int k = 0; k < ma; k++)
      sum += in.atrEntry[k];
   double atrMa = sum / ma;
   if(!MathIsValidNumber(atrMa))
      return Fail(st, DATA_INVALIDE, "MM(ATR) non finie");
   if(!(in.atrTrend > 0.0))    return Fail(st, DATA_INVALIDE, "ATR tendance[1] <= 0");
   if(!(in.atrEntry[0] > 0.0)) return Fail(st, DATA_INVALIDE, "ATR entree[1] <= 0");
   if(!(atrMa > 0.0))          return Fail(st, DATA_INVALIDE, "MM(ATR) entree[1] <= 0");

   double w = cfg.rangeChannelATR * in.atrTrend;
   double ratio = in.atrEntry[0] / atrMa;
   if(!MathIsValidNumber(w) || !MathIsValidNumber(ratio))
      return Fail(st, DATA_INVALIDE, "canal ou atrRatio non fini");

   st.adxM15      = in.adxCtx;
   st.atrM5       = in.atrTrend;
   st.atrM1       = in.atrEntry[0];
   st.atrMaM1     = atrMa;
   st.halfWidth   = w;
   st.containment = Containment(in.closeTrend, in.emaMidTrend, n, w);
   st.alignCtx    = Alignment(in.emaCtxFast, in.emaCtxMid, in.emaCtxSlow);
   st.alignTrend  = Alignment(in.emaTrFast, in.emaMidTrend[0], in.emaTrSlow);
   st.structure   = ClassifyStructure(cfg, st.alignCtx, st.alignTrend, st.adxM15, st.containment);
   st.atrRatioM1  = ratio;
   st.volatility  = ClassifyVolatility(cfg, ratio);
   st.data        = DATA_OK;
   st.motif       = "";
   return DATA_OK;
  }

//+------------------------------------------------------------------+
//| Handles : uniquement ceux du PLAN 6 (Q5)                          |
//+------------------------------------------------------------------+
bool CApexMarketAnalyzer::Init(const SApexConfig &cfg, const string symbol, IApexMarketData *md, string &reason)
  {
   Release();
   m_cfg     = cfg;
   m_symbol  = symbol;
   m_md      = md;
   m_lastBar = 0;
   if(CheckPointer(m_md) == POINTER_INVALID) { reason = "fournisseur de donnees absent"; return false; }
   if(symbol == "")                          { reason = "symbole vide";                  return false; }

   int per[3];
   per[0] = cfg.emaFast; per[1] = cfg.emaMid; per[2] = cfg.emaSlow;
   for(int k = 0; k < 3; k++)
     {
      m_hEmaCtx[k] = m_md.CreateEMA(symbol, cfg.tfContext, per[k]);
      m_hEmaTr[k]  = m_md.CreateEMA(symbol, cfg.tfTrend,   per[k]);
     }
   m_hAdx   = m_md.CreateADX(symbol, cfg.tfContext, cfg.adxPeriod);
   m_hAtrTr = m_md.CreateATR(symbol, cfg.tfTrend,   cfg.atrPeriod);
   m_hAtrEn = m_md.CreateATR(symbol, cfg.tfEntry,   cfg.atrPeriod);

   bool ok = (m_hAdx != INVALID_HANDLE && m_hAtrTr != INVALID_HANDLE && m_hAtrEn != INVALID_HANDLE);
   for(int k = 0; k < 3; k++)
      ok = ok && m_hEmaCtx[k] != INVALID_HANDLE && m_hEmaTr[k] != INVALID_HANDLE;
   if(!ok)
     {
      reason = "creation de handle indicateur impossible";
      Release();
      return false;
     }
   m_ready = true;
   return true;
  }

void CApexMarketAnalyzer::Release(void)
  {
   bool canRelease = (CheckPointer(m_md) != POINTER_INVALID);
   for(int k = 0; k < 3; k++)
     {
      if(canRelease) { m_md.Release(m_hEmaCtx[k]); m_md.Release(m_hEmaTr[k]); }
      m_hEmaCtx[k] = INVALID_HANDLE;
      m_hEmaTr[k]  = INVALID_HANDLE;
     }
   if(canRelease) { m_md.Release(m_hAdx); m_md.Release(m_hAtrTr); m_md.Release(m_hAtrEn); }
   m_hAdx   = INVALID_HANDLE;
   m_hAtrTr = INVALID_HANDLE;
   m_hAtrEn = INVALID_HANDLE;
   m_ready  = false;
  }

//--- Fournisseur et symbole disponibles (independant des handles : C1)
bool CApexMarketAnalyzer::CanRead(void) const
  {
   return (CheckPointer(m_md) != POINTER_INVALID && m_symbol != "");
  }
//--- Heure de la bougie [1] du TF d'entree : nombre copie ET taille == 1 (C3)
bool CApexMarketAnalyzer::ReadBarTime(datetime &barTime)
  {
   datetime t[];
   if(m_md.CopyTimes(m_symbol, m_cfg.tfEntry, 1, 1, t) != 1 || ArraySize(t) != 1) return false;
   barTime = t[0];
   return true;
  }
//--- Nouvelle bougie du TF d'entree, detectee meme si les handles sont indisponibles (C1)
bool CApexMarketAnalyzer::NewEntryBar(datetime &barTime)
  {
   if(!CanRead()) return false;
   datetime t;
   if(!ReadBarTime(t)) return false;
   if(t == m_lastBar) return false;
   m_lastBar = t;
   barTime   = t;
   return true;
  }

//--- Copie d'une valeur [1] : nombre copie ET taille == 1 (C2)
bool CApexMarketAnalyzer::Read1(const int handle, double &v)
  {
   double b[];
   if(m_md.CopyBuf(handle, 1, 1, b) != 1 || ArraySize(b) != 1) return false;
   v = b[0];
   return true;
  }

//+------------------------------------------------------------------+
//| PLAN 5.4 : Bars >= barsRequis (DATA_INSUFFISANTE), copies         |
//| completes (DATA_INVALIDE), puis Evaluate.                         |
//+------------------------------------------------------------------+
ENUM_APEX_DATA CApexMarketAnalyzer::Classify(MarketState &st)
  {
   ResetState(st);
   if(!CanRead())
      return Fail(st, DATA_INVALIDE, "analyseur non initialise (fournisseur ou symbole absent)");

   datetime bt;
   if(!ReadBarTime(bt))
      return Fail(st, DATA_INVALIDE, "heure de bougie illisible");
   st.barTime = bt;
   if(!m_ready)
      return Fail(st, DATA_INVALIDE, "handles indicateurs indisponibles (echec d'initialisation)");

   int rCtx, rTr, rEn;
   BarsRequired(m_cfg, rCtx, rTr, rEn);
   int rCh = ChannelBarsRequired(m_cfg);
   int bCtx = m_md.BarsCount(m_symbol, m_cfg.tfContext);
   int bTr  = m_md.BarsCount(m_symbol, m_cfg.tfTrend);
   int bEn  = m_md.BarsCount(m_symbol, m_cfg.tfEntry);
   if(bCtx < rCtx)
      return Fail(st, DATA_INSUFFISANTE, "Bars contexte=" + (string)bCtx + " < " + (string)rCtx);
   if(bTr < rTr)
      return Fail(st, DATA_INSUFFISANTE, "Bars tendance=" + (string)bTr + " < " + (string)rTr);
   if(bEn < rEn)
      return Fail(st, DATA_INSUFFISANTE, "Bars entree=" + (string)bEn + " < " + (string)rEn);
   if(bTr < rCh)
      return Fail(st, DATA_INSUFFISANTE, "Bars tendance=" + (string)bTr + " < canal " + (string)rCh);

   int n  = m_cfg.structLookbackBars;
   int ma = m_cfg.volATRMAPeriod;
   MarketInputs in;
   in.barTime = bt;
   if(!Read1(m_hEmaCtx[0], in.emaCtxFast) || !Read1(m_hEmaCtx[1], in.emaCtxMid) ||
      !Read1(m_hEmaCtx[2], in.emaCtxSlow) || !Read1(m_hEmaTr[0], in.emaTrFast) ||
      !Read1(m_hEmaTr[2], in.emaTrSlow)   || !Read1(m_hAdx, in.adxCtx) ||
      !Read1(m_hAtrTr, in.atrTrend))
      return Fail(st, DATA_INVALIDE, "copie indicateur incomplete");
   if(m_md.CopyBuf(m_hEmaTr[1], 1, n, in.emaMidTrend) != n)
      return Fail(st, DATA_INVALIDE, "copie EMA moyenne tendance incomplete");
   if(m_md.CopyCloses(m_symbol, m_cfg.tfTrend, 1, n, in.closeTrend) != n)
      return Fail(st, DATA_INVALIDE, "copie close tendance incomplete");
   if(m_md.CopyBuf(m_hAtrEn, 1, ma, in.atrEntry) != ma)
      return Fail(st, DATA_INVALIDE, "copie ATR entree incomplete");

   return Evaluate(m_cfg, in, st);
  }

//+------------------------------------------------------------------+
string CApexMarketAnalyzer::StructText(const ENUM_APEX_STRUCT s) const
  {
   switch(s)
     {
      case STRUCT_HAUSSIER:   return "HAUSSIER";
      case STRUCT_BAISSIER:   return "BAISSIER";
      case STRUCT_LATERAL:    return "LATERAL";
      case STRUCT_TRANSITION: return "TRANSITION";
     }
   return "?";
  }
string CApexMarketAnalyzer::VolText(const ENUM_APEX_VOL v) const
  {
   switch(v)
     {
      case VOL_FAIBLE:  return "FAIBLE";
      case VOL_NORMALE: return "NORMALE";
      case VOL_ELEVEE:  return "ELEVEE";
      case VOL_EXTREME: return "EXTREME";
     }
   return "?";
  }
string CApexMarketAnalyzer::DataText(const ENUM_APEX_DATA d) const
  {
   switch(d)
     {
      case DATA_OK:           return "DATA_OK";
      case DATA_INSUFFISANTE: return "DATA_INSUFFISANTE";
      case DATA_INVALIDE:     return "DATA_INVALIDE";
     }
   return "?";
  }

void CApexMarketAnalyzer::LogRequirements(CApexLogger &log)
  {
   int rCtx, rTr, rEn;
   BarsRequired(m_cfg, rCtx, rTr, rEn);
   string bars = "NA";
   if(m_ready)
      bars = (string)m_md.BarsCount(m_symbol, m_cfg.tfContext) + "/" +
             (string)m_md.BarsCount(m_symbol, m_cfg.tfTrend) + "/" +
             (string)m_md.BarsCount(m_symbol, m_cfg.tfEntry);
   log.Info("Marche | TF ctx/tendance/entree=" + EnumToString(m_cfg.tfContext) + "/" +
            EnumToString(m_cfg.tfTrend) + "/" + EnumToString(m_cfg.tfEntry) +
            " barsRequis=" + (string)rCtx + "/" + (string)rTr + "/" + (string)rEn +
            " canal=" + (string)ChannelBarsRequired(m_cfg) + " Bars=" + bars +
            " handles=" + (m_ready ? "OK" : "INDISPONIBLES"));
  }

string CApexMarketAnalyzer::StateText(const MarketState &st) const
  {
   string head = "Marche | bar=" + TimeToString(st.barTime, TIME_DATE | TIME_MINUTES) + " | ";
   if(st.data != DATA_OK)
      return head + DataText(st.data) + " : " + st.motif + " | structure=NA volatilite=NA";
   return head + "structure=" + StructText(st.structure) +
          " alignCtx=" + (string)st.alignCtx + " alignTendance=" + (string)st.alignTrend +
          " adx=" + DoubleToString(st.adxM15, 2) +
          " containment=" + DoubleToString(st.containment, 3) +
          " w=" + DoubleToString(st.halfWidth, 6) +
          " | volatilite=" + VolText(st.volatility) +
          " atr=" + DoubleToString(st.atrM1, 6) + " mm=" + DoubleToString(st.atrMaM1, 6) +
          " ratio=" + DoubleToString(st.atrRatioM1, 3) +
          (st.volatility == VOL_EXTREME ? " (EXTREME : emission interdite, structure classee)" : "");
  }

void CApexMarketAnalyzer::LogState(const MarketState &st, CApexLogger &log) const
  {
   if(st.data != DATA_OK)
      log.Warn(StateText(st));
   else
      log.Info(StateText(st));
  }

#endif // APEX_MARKETANALYZER_MQH
