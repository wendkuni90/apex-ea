//+------------------------------------------------------------------+
//|                                                 SignalEngine.mqh  |
//|        Project APEX v0.2 - Lot 6 : SignalEngine + Scoring         |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE. Evalue un signal Trend Pullback et le   |
//|  journalise : aucun ordre, aucune execution papier, aucun         |
//|  dimensionnement, aucun CSV. Contrat technique v3.5 rev. 4        |
//|  (approuve) : flux 0-19 (8), structures (9), formules (10),       |
//|  robustesse numerique N9-N12 / R1-R3 (10.6), codes et journal     |
//|  (11), signaux repetes (12). Lectures sur bougies cloturees       |
//|  uniquement (seule exception : CopyTime(.., 0, 2), heure          |
//|  d'ouverture M15/M5, sans prix).                                  |
//|  Fini <=> MathIsValidNumber (H3) ; non fini journalise "NA" (C1). |
//+------------------------------------------------------------------+
#ifndef APEX_SIGNALENGINE_MQH
#define APEX_SIGNALENGINE_MQH

#include "Types.mqh"
#include "Logger.mqh"
#include "Configuration.mqh"
#include "SpecGuard.mqh"
#include "MarketAnalyzer.mqh"
#include "SessionFilter.mqh"

//--- 19 codes (11.3). L'ordre de declaration est celui du contrat (9).
enum ENUM_APEX_SIGNAL_CODE
  {
   SIG_EMIS = 0,
   SIG_ABST_SESSION,
   SIG_ABST_SESSION_UNVERIFIED,
   SIG_ABST_VOL_EXTREME,
   SIG_ABST_STRUCTURE,
   SIG_REJET_RETRACEMENT_PROFOND,
   SIG_ABST_RETRACEMENT,
   SIG_ABST_STRUCT_ABSENTE,
   SIG_ABST_STRUCT_CASSEE,
   SIG_ABST_STRUCT_MENACEE,
   SIG_ABST_REJET,
   SIG_ABST_RSI,
   SIG_ABST_SPREAD,
   SIG_REFUS_CALC_INVALIDE,
   SIG_REFUS_INVALID_STOPS_DISTANCE,
   SIG_ABST_RR,
   SIG_ABST_SCORE,
   SIG_DATA_INSUFFISANTE,
   SIG_DATA_INVALIDE
  };

enum ENUM_APEX_STRUCT_STATE
  {
   SST_NA = 0,
   SST_INTACTE,
   SST_MENACEE,
   SST_CASSEE,
   SST_ABSENTE
  };

#define APEX_SIG_NCODES 19

//==================================================================
//  Fournisseur de donnees injecte (production : CApexMt5SignalData).
//  Copies en ordre serie : dst[k] = shift start + k (4).
//==================================================================
interface IApexSignalData
  {
   int  BarsCount(const string sym, const ENUM_TIMEFRAMES tf);
   int  CreateEMA(const string sym, const ENUM_TIMEFRAMES tf, const int p);   // iMA MODE_EMA PRICE_CLOSE
   int  CreateATR(const string sym, const ENUM_TIMEFRAMES tf, const int p);   // iATR
   int  CreateRSI(const string sym, const ENUM_TIMEFRAMES tf, const int p);   // iRSI PRICE_CLOSE
   int  CopyBuf(const int h, const int start, const int count, double &dst[]);
   int  CopyBars(const string sym, const ENUM_TIMEFRAMES tf, const int start, const int count, MqlRates &dst[]);
   int  CopyTimes(const string sym, const ENUM_TIMEFRAMES tf, const int start, const int count, datetime &dst[]);
   bool Quote(const string sym, MqlTick &tick);                                // SymbolInfoTick
   void Release(const int h);
  };

//--- Fournisseur MT5, sans etat (r4-O2)
class CApexMt5SignalData : public IApexSignalData
  {
public:
   int  BarsCount(const string sym, const ENUM_TIMEFRAMES tf)
     { return Bars(sym, tf); }
   int  CreateEMA(const string sym, const ENUM_TIMEFRAMES tf, const int p)
     { return iMA(sym, tf, p, 0, MODE_EMA, PRICE_CLOSE); }
   int  CreateATR(const string sym, const ENUM_TIMEFRAMES tf, const int p)
     { return iATR(sym, tf, p); }
   int  CreateRSI(const string sym, const ENUM_TIMEFRAMES tf, const int p)
     { return iRSI(sym, tf, p, PRICE_CLOSE); }
   int  CopyBuf(const int h, const int start, const int count, double &dst[])
     { ArraySetAsSeries(dst, true); return CopyBuffer(h, 0, start, count, dst); }
   int  CopyBars(const string sym, const ENUM_TIMEFRAMES tf, const int start, const int count, MqlRates &dst[])
     { ArraySetAsSeries(dst, true); return CopyRates(sym, tf, start, count, dst); }
   int  CopyTimes(const string sym, const ENUM_TIMEFRAMES tf, const int start, const int count, datetime &dst[])
     { ArraySetAsSeries(dst, true); return CopyTime(sym, tf, start, count, dst); }
   bool Quote(const string sym, MqlTick &tick)
     { return SymbolInfoTick(sym, tick); }
   void Release(const int h)
     { if(h != INVALID_HANDLE) IndicatorRelease(h); }
  };

//==================================================================
//  Entrees d'une evaluation (9). tr[k] = M5 shift k+1, taille L+D.
//==================================================================
struct SignalInputs
  {
   datetime tCtx0, tCtx1, tTr0, tTr1;                    // heures d'ouverture (aucun prix au shift 0)
   double   emaCtxFast, emaCtxSlow, atrCtx;              // M15[1]
   double   emaTrFast, emaTrMid, emaTrSlow, atrTr;       // M5[1]
   MqlRates tr[];                                        // M5, tr[k] = shift k+1, taille L+D
   MqlRates en1;                                         // M1[1]
   double   atrEn, rsi1, rsi2;                           // M1 : ATR[1], RSI[1], RSI[2]
   double   bid, ask;                                    // snapshot unique
  };

//==================================================================
//  Resultat (9). Regle NA : un champ n'est lu que si son indicateur
//  l'autorise. calcCauses : causes de calcOk = false (champ calc=,
//  13.3 d), seul ajout au contrat d'interface (porte par le journal).
//==================================================================
struct SignalResult
  {
   ENUM_APEX_SIGNAL_CODE code; string motif; bool emis;
   datetime barTime, tDecision, setupTime; int setupCount; int direction;
   ENUM_APEX_STRUCT structure; ENUM_APEX_VOL volatility; string sessionCode; bool offsetVerified; string sessionBasis;
   bool   sync[6];                                                    // T1..T6
   bool   normOk; double denAlignM15, denAlignM5, denSwing;           // etape 7b (N10)
   bool   condA, condB, condC, condD, spreadOk, calcOk, roomOk, stopsOk, rrOk, scoreOk;
   double ema20, delta, extreme, pullbackDist;
   ENUM_APEX_STRUCT_STATE structState; int swingShift; double swingRef, room;    // swingShift = -1 => NA
   double rejRange, rejRangeATR, rejBodyRatio, rejWickRatio; bool rejRatiosOk;   // range = 0 => ratios NA
   bool   rejCalcOk;                                                            // etape 7c (N11)
   double rsiPrev, rsiCurr;
   double bid, ask, spreadPips, entry, sl, tp, distSL, distTP, rrBrut, minDist; long stopsLevel, freezeLevel;
   bool   availAlign, availStruct, availMom, availPull, availExec, scoreDisponible;
   double aM15, aM5, sAdx, sRoom, scoreAlign, scoreStruct, scoreMom, scorePull, scoreExec, score;
   string calcCauses;
  };

//--- Motif binaire d'un double (NaN calcule sans division : 10.3, rrBrut)
union UApexDblBits
  {
   ulong  u;
   double d;
  };
double ApexSignalNaN(void)
  {
   UApexDblBits b;
   b.u = 0x7FF8000000000000;
   return b.d;
  }

//==================================================================
//  CApexSignalEngine
//==================================================================
class CApexSignalEngine
  {
private:
   //--- Table des etats (9)
   IApexSignalData  *m_data;
   SApexConfig       m_cfg;
   SymbolSpecs       m_specs;
   bool              m_initCalled, m_initOk, m_paramsSet;
   string            m_initMotif;
   string            m_symbol;
   ENUM_TIMEFRAMES   m_tf[3];            // contexte, tendance, entree
   int               m_per[5];           // emaFast, emaMid, emaSlow, atrPeriod, rsiPeriod
   bool              m_denAdxSet, m_minDistSet;
   double            m_denAdx, m_minDist;
   int               m_h[9];
   bool              m_barsSet[3], m_barsRead[3];
   int               m_bars[3], m_barsRaw[3];
   //--- Etat persistant (journal uniquement)
   datetime          m_setupTime;
   int               m_setupDir, m_setupCount;
   long              m_nEval;
   long              m_codeCount[APEX_SIG_NCODES];
   long              m_syncFail[6];
   long              m_fail7b, m_fail7c;
   double            m_maxDeltaAtr;
   bool              m_deltaAtrSet;
   long              m_setupHist[7];     // index 1..5, 6 = > 5

   void              ResetState(void);
   void              ReleaseHandles(void);
   void              ResetResult(SignalResult &sr) const;
   ENUM_APEX_SIGNAL_CODE Set(SignalResult &sr, const ENUM_APEX_SIGNAL_CODE c, const string motif) const;
   bool              Gates(const MarketState &ms, const SessionState &ss, SignalResult &sr) const;
   bool              ReadInputs(SignalInputs &in, SignalResult &sr);
   void              Count(const SignalResult &sr);
   string            HandleText(const int k) const;
   string            BarsText(const int k) const;
   string            TfText(const int k) const;

public:
                     CApexSignalEngine(void);
                    ~CApexSignalEngine(void);

   //--- Besoins d'historique propres au signal (7)
   void              BarsNeeded(const SApexConfig &cfg, int &ctx, int &trend, int &entry) const;

   //--- Fonctions pures (5, 10)
   bool              FindSwing(const MqlRates &tr[], const int L, const int D, const int d,
                               int &shift, double &ref) const;
   ENUM_APEX_STRUCT_STATE StructState(const int d, const bool found, const double sRef,
                                      const double l1, const double h1, const double c1) const;
   bool              Pullback(const int d, const double ema20, const double delta, const double l1,
                              const double h1, const double c1, bool &profond, double &extreme) const;
   bool              Rejection(const SApexConfig &cfg, const int d, const MqlRates &m1, const double atrEn) const;
   bool              RsiTurn(const SApexConfig &cfg, const int d, const double rsi1, const double rsi2) const;
   bool              StopsOk(const int d, const double bid, const double ask, const double sl,
                             const double tp, const double minDist) const;
   bool              Clamp01(const double x, double &out) const;
   double            Score(const SApexConfig &cfg, const double sAlign, const double sStruct,
                           const double sMom, const double sPull, const double sExec) const;
   void              Numerators(const SApexConfig &cfg, const MarketState &ms, const SignalInputs &in,
                                const SignalResult &r, double &num[]) const;
   ENUM_APEX_SIGNAL_CODE Evaluate(const SApexConfig &cfg, const SymbolSpecs &specs, const MarketState &ms,
                                  const SessionState &ss, const SignalInputs &in, SignalResult &out) const;

   //--- Donnees
   bool              Init(const SApexConfig &cfg, const SymbolSpecs &specs, IApexSignalData *data, string &reason);
   ENUM_APEX_SIGNAL_CODE Run(const MarketState &ms, const SessionState &ss, SignalResult &sr);
   void              Release(void);

   //--- Journal
   string            CodeText(const ENUM_APEX_SIGNAL_CODE c) const;
   string            ResultText(const SignalResult &sr) const;
   void              LogConfig(CApexLogger &log) const;
   void              LogResult(const SignalResult &sr, CApexLogger &log) const;
   void              LogSummary(CApexLogger &log) const;
   string            ConfigText(void) const;
   string            SummaryText(void) const;
  };

//--- Ecriture d'un double au journal : non fini => NA (C1)
string ApexSigNum(const double v)
  {
   if(!MathIsValidNumber(v))
      return "NA";
   return StringFormat("%.17g", v);
  }
string ApexSigBool(const bool b)
  {
   return (b ? "OK" : "KO");
  }

//+------------------------------------------------------------------+
//| Construction : table des etats "construction" ; aucun appel au   |
//| fournisseur.                                                      |
//+------------------------------------------------------------------+
CApexSignalEngine::CApexSignalEngine(void)
  {
   m_data       = NULL;
   m_initCalled = false;
   m_initOk     = false;
   m_paramsSet  = false;
   m_initMotif  = "";
   m_symbol     = "";
   for(int k = 0; k < 3; k++)
     {
      m_tf[k]       = PERIOD_CURRENT;
      m_barsSet[k]  = false;
      m_barsRead[k] = false;
      m_bars[k]     = -1;
      m_barsRaw[k]  = 0;
     }
   for(int k = 0; k < 5; k++)
      m_per[k] = 0;
   m_denAdxSet  = false;
   m_minDistSet = false;
   m_denAdx     = 0.0;
   m_minDist    = 0.0;
   for(int k = 0; k < 9; k++)
      m_h[k] = INVALID_HANDLE;
   m_setupTime  = 0;
   m_setupDir   = 0;
   m_setupCount = 0;
   m_nEval      = 0;
   for(int k = 0; k < APEX_SIG_NCODES; k++)
      m_codeCount[k] = 0;
   for(int k = 0; k < 6; k++)
      m_syncFail[k] = 0;
   m_fail7b      = 0;
   m_fail7c      = 0;
   m_maxDeltaAtr = 0.0;
   m_deltaAtrSet = false;
   for(int k = 0; k < 7; k++)
      m_setupHist[k] = 0;
  }

//--- r4-X1 : le destructeur ne libere rien et n'appelle pas le fournisseur
CApexSignalEngine::~CApexSignalEngine(void)
  {
  }

//+------------------------------------------------------------------+
//| ReleaseHandles : unique routine de liberation (PH1, PH5, PH6).   |
//+------------------------------------------------------------------+
void CApexSignalEngine::ReleaseHandles(void)
  {
   bool canRelease = (CheckPointer(m_data) != POINTER_INVALID);
   for(int k = 0; k < 9; k++)
     {
      if(m_h[k] != INVALID_HANDLE)
        {
         if(canRelease)
            m_data.Release(m_h[k]);
         m_h[k] = INVALID_HANDLE;
        }
     }
  }

//+------------------------------------------------------------------+
//| ResetState : liberation, puis table des etats "construction",     |
//| sauf m_initCalled (9). m_data n'est pas modifie ici (E0).         |
//+------------------------------------------------------------------+
void CApexSignalEngine::ResetState(void)
  {
   ReleaseHandles();
   m_initOk    = false;
   m_paramsSet = false;
   m_initMotif = "";
   m_symbol    = "";
   for(int k = 0; k < 3; k++)
     {
      m_tf[k]       = PERIOD_CURRENT;
      m_barsSet[k]  = false;
      m_barsRead[k] = false;
      m_bars[k]     = -1;
      m_barsRaw[k]  = 0;
     }
   for(int k = 0; k < 5; k++)
      m_per[k] = 0;
   m_denAdxSet  = false;
   m_minDistSet = false;
   m_denAdx     = 0.0;
   m_minDist    = 0.0;
  }

//+------------------------------------------------------------------+
//| Init : etapes E0 a E5 (9).                                        |
//+------------------------------------------------------------------+
bool CApexSignalEngine::Init(const SApexConfig &cfg, const SymbolSpecs &specs, IApexSignalData *data, string &reason)
  {
   //--- E0 : liberation par l'ancien fournisseur (PH2), puis affectation
   m_initCalled = true;
   ResetState();
   m_data = data;
   reason = "";

   //--- E1 : fournisseur, puis copies et defense redondante
   if(CheckPointer(m_data) == POINTER_INVALID)
     {
      m_initMotif = "fournisseur de donnees absent";
      reason = m_initMotif;
      return false;
     }
   m_cfg   = cfg;
   m_specs = specs;
   string sym = specs.name;
   if(!(sym != "") ||
      !(cfg.emaFast > 0 && cfg.emaFast < cfg.emaMid && cfg.emaMid < cfg.emaSlow) ||
      !(cfg.atrPeriod > 0) ||
      !(cfg.rsiPeriod > 0))
     {
      m_initMotif = "parametres incoherents (E1)";
      reason = m_initMotif;
      return false;
     }
   m_symbol = sym;
   m_tf[0]  = cfg.tfContext;
   m_tf[1]  = cfg.tfTrend;
   m_tf[2]  = cfg.tfEntry;
   m_per[0] = cfg.emaFast;
   m_per[1] = cfg.emaMid;
   m_per[2] = cfg.emaSlow;
   m_per[3] = cfg.atrPeriod;
   m_per[4] = cfg.rsiPeriod;
   m_paramsSet = true;

   //--- E2 : N9
   m_denAdx    = cfg.adxRefHigh - cfg.adxTrendMin;
   m_denAdxSet = true;
   if(!MathIsValidNumber(m_denAdx))
     {
      m_initMotif = "denominateur ADX non fini";
      reason = m_initMotif;
      return false;
     }
   if(!(m_denAdx > 0.0))
     {
      m_initMotif = "denominateur ADX nul (FTZ/DAZ)";
      reason = m_initMotif;
      return false;
     }

   //--- E3 : N12
   m_minDist    = (double)specs.stopsLevel * specs.point;
   m_minDistSet = true;
   if(!MathIsValidNumber(m_minDist))
     {
      m_initMotif = "minDist non fini";
      reason = m_initMotif;
      return false;
     }
   if(specs.stopsLevel > 0 && !(m_minDist > 0.0))
     {
      m_initMotif = "minDist non positif";
      reason = m_initMotif;
      return false;
     }

   //--- E4 : handles 1 a 9 (3)
   for(int k = 0; k < 9; k++)
     {
      int h = INVALID_HANDLE;
      switch(k)
        {
         case 0: h = m_data.CreateEMA(m_symbol, m_tf[0], m_per[0]); break;
         case 1: h = m_data.CreateEMA(m_symbol, m_tf[0], m_per[2]); break;
         case 2: h = m_data.CreateATR(m_symbol, m_tf[0], m_per[3]); break;
         case 3: h = m_data.CreateEMA(m_symbol, m_tf[1], m_per[0]); break;
         case 4: h = m_data.CreateEMA(m_symbol, m_tf[1], m_per[1]); break;
         case 5: h = m_data.CreateEMA(m_symbol, m_tf[1], m_per[2]); break;
         case 6: h = m_data.CreateATR(m_symbol, m_tf[1], m_per[3]); break;
         case 7: h = m_data.CreateATR(m_symbol, m_tf[2], m_per[3]); break;
         case 8: h = m_data.CreateRSI(m_symbol, m_tf[2], m_per[4]); break;
        }
      if(h == INVALID_HANDLE)
        {
         ReleaseHandles();
         m_initMotif = "handle " + (string)(k + 1) + " KO (" + HandleText(k) + ")";
         reason = m_initMotif;
         return false;
        }
      m_h[k] = h;
     }

   //--- E5 : Bars par TF (non bloquant)
   for(int k = 0; k < 3; k++)
     {
      m_barsSet[k]  = false;
      m_bars[k]     = -1;
      m_barsRead[k] = false;
      m_barsRaw[k]  = 0;
      int v = m_data.BarsCount(m_symbol, m_tf[k]);
      m_barsRead[k] = true;
      m_barsRaw[k]  = v;
      if(v > 0)
        {
         m_bars[k]    = v;
         m_barsSet[k] = true;
        }
     }
   m_initOk = true;
   return true;
  }

//--- Release : liberation, puis moteur non pret ; m_data inchange ; idempotent (PH6)
void CApexSignalEngine::Release(void)
  {
   ReleaseHandles();
   m_initOk = false;
  }

//+------------------------------------------------------------------+
//| Besoins d'historique (7, PLAN 5.4).                               |
//+------------------------------------------------------------------+
void CApexSignalEngine::BarsNeeded(const SApexConfig &cfg, int &ctx, int &trend, int &entry) const
  {
   int m = cfg.warmupMargin;
   int reqEmaSlow = cfg.emaSlow + m;
   int reqAtr     = cfg.atrPeriod + m;
   int reqFract   = cfg.structLookbackBars + cfg.structFractalDepth + 1;
   int reqRsi     = cfg.rsiPeriod + m + 2;
   ctx   = MathMax(reqEmaSlow, reqAtr);
   trend = MathMax(reqEmaSlow, MathMax(reqAtr, reqFract));
   entry = MathMax(reqAtr, reqRsi);
  }

//+------------------------------------------------------------------+
//| FindSwing (5) : shifts i dans [1+D, L], low(s) = tr[s-1].low ;    |
//| premiere fractale du type voulu, de i = 1+D vers L.               |
//+------------------------------------------------------------------+
bool CApexSignalEngine::FindSwing(const MqlRates &tr[], const int L, const int D, const int d,
                                  int &shift, double &ref) const
  {
   shift = -1;
   ref   = 0.0;
   if(D < 1 || L <= 2 * D || ArraySize(tr) != L + D)
      return false;
   for(int i = 1 + D; i <= L; i++)
     {
      bool isFractal = true;
      for(int j = 1; j <= D && isFractal; j++)
        {
         if(d > 0)
            isFractal = (tr[i - 1].low < tr[i - 1 - j].low && tr[i - 1].low < tr[i - 1 + j].low);
         else
            isFractal = (tr[i - 1].high > tr[i - 1 - j].high && tr[i - 1].high > tr[i - 1 + j].high);
        }
      if(isFractal)
        {
         shift = i;
         ref   = (d > 0 ? tr[i - 1].low : tr[i - 1].high);
         return true;
        }
     }
   return false;
  }

//--- 10.2 : ABSENTE -> CASSEE -> MENACEE -> INTACTE
ENUM_APEX_STRUCT_STATE CApexSignalEngine::StructState(const int d, const bool found, const double sRef,
                                                      const double l1, const double h1, const double c1) const
  {
   if(!found)
      return SST_ABSENTE;
   if(d > 0)
     {
      if(c1 < sRef)                 return SST_CASSEE;
      if(l1 <= sRef && c1 >= sRef)  return SST_MENACEE;
      return SST_INTACTE;
     }
   if(c1 > sRef)                    return SST_CASSEE;
   if(h1 >= sRef && c1 <= sRef)     return SST_MENACEE;
   return SST_INTACTE;
  }

//--- 10.1 (A) : renvoie (A) ; profond et extreme en sortie
bool CApexSignalEngine::Pullback(const int d, const double ema20, const double delta, const double l1,
                                 const double h1, const double c1, bool &profond, double &extreme) const
  {
   extreme = (d > 0 ? l1 : h1);
   profond = (d > 0 ? (l1 < ema20 - delta) : (h1 > ema20 + delta));
   bool inZone = (ema20 - delta <= extreme && extreme <= ema20 + delta);
   bool closeOk = (d > 0 ? (c1 >= ema20) : (c1 <= ema20));
   return (inZone && closeOk);
  }

//--- 10.1 (C) : grandeurs supposees calculables (etape 7c)
bool CApexSignalEngine::Rejection(const SApexConfig &cfg, const int d, const MqlRates &m1, const double atrEn) const
  {
   double rng  = m1.high - m1.low;
   double body = MathAbs(m1.close - m1.open);
   double wick = (d > 0 ? MathMin(m1.open, m1.close) - m1.low : m1.high - MathMax(m1.open, m1.close));
   double thr  = cfg.rejMinRangeATR * atrEn;
   bool dirOk  = (d > 0 ? (m1.close > m1.open) : (m1.close < m1.open));
   return (rng >= thr && body >= cfg.rejBodyMinRatio * rng && dirOk && wick >= cfg.rejWickMinRatio * rng);
  }

//--- 10.1 (D)
bool CApexSignalEngine::RsiTurn(const SApexConfig &cfg, const int d, const double rsi1, const double rsi2) const
  {
   if(d > 0)
      return (rsi2 <= cfg.rsiPullbackMax && rsi1 > rsi2);
   return (rsi2 >= cfg.rsiPullbackMin && rsi1 < rsi2);
  }

//--- 10.4 : inegalites larges, meme snapshot
bool CApexSignalEngine::StopsOk(const int d, const double bid, const double ask, const double sl,
                                const double tp, const double minDist) const
  {
   if(d > 0)
      return (bid - sl >= minDist && tp - bid >= minDist);
   return (sl - ask >= minDist && ask - tp >= minDist);
  }

//--- R3 : NaN signale (x != x, non ordonne) ; +inf => 1 ; -inf => 0
bool CApexSignalEngine::Clamp01(const double x, double &out) const
  {
   if(x != x)
     {
      out = 0.0;
      return false;
     }
   out = (x >= 1.0 ? 1.0 : (x > 0.0 ? x : 0.0));
   return true;
  }

//--- 10.5 : somme ponderee, ordre litteral, sans re-clamp (N8)
double CApexSignalEngine::Score(const SApexConfig &cfg, const double sAlign, const double sStruct,
                                const double sMom, const double sPull, const double sExec) const
  {
   return cfg.wAlign * sAlign + cfg.wStruct * sStruct + cfg.wMomentum * sMom +
          cfg.wPullback * sPull + cfg.wExec * sExec;
  }

//+------------------------------------------------------------------+
//| Numerateurs N1 a N7 (10.5), dans l'ordre du contrat. Lit dans r   |
//| les grandeurs deja calculees : direction, room, extreme, ema20,  |
//| spreadPips. num[3] (room) n'a de sens que si swingShift >= 0.     |
//+------------------------------------------------------------------+
void CApexSignalEngine::Numerators(const SApexConfig &cfg, const MarketState &ms, const SignalInputs &in,
                                   const SignalResult &r, double &num[]) const
  {
   int d = r.direction;
   num[0] = d * (in.emaCtxFast - in.emaCtxSlow);
   num[1] = d * (in.emaTrFast - in.emaTrSlow);
   num[2] = ms.adxM15 - cfg.adxTrendMin;
   num[3] = r.room;
   num[4] = d * (in.rsi1 - in.rsi2);
   num[5] = MathAbs(r.extreme - r.ema20);
   num[6] = cfg.maxSpreadPips - r.spreadPips;
  }

//+------------------------------------------------------------------+
void CApexSignalEngine::ResetResult(SignalResult &sr) const
  {
   sr.code = SIG_DATA_INVALIDE; sr.motif = ""; sr.emis = false;
   sr.barTime = 0; sr.tDecision = 0; sr.setupTime = 0; sr.setupCount = 0; sr.direction = 0;
   sr.structure = STRUCT_TRANSITION; sr.volatility = VOL_EXTREME; sr.sessionCode = "";
   sr.offsetVerified = false; sr.sessionBasis = "";
   for(int k = 0; k < 6; k++)
      sr.sync[k] = false;
   sr.normOk = false; sr.denAlignM15 = 0.0; sr.denAlignM5 = 0.0; sr.denSwing = 0.0;
   sr.condA = false; sr.condB = false; sr.condC = false; sr.condD = false; sr.spreadOk = false;
   sr.calcOk = false; sr.roomOk = false; sr.stopsOk = false; sr.rrOk = false; sr.scoreOk = false;
   sr.ema20 = 0.0; sr.delta = 0.0; sr.extreme = 0.0; sr.pullbackDist = 0.0;
   sr.structState = SST_NA; sr.swingShift = -1; sr.swingRef = 0.0; sr.room = 0.0;
   sr.rejRange = 0.0; sr.rejRangeATR = 0.0; sr.rejBodyRatio = 0.0; sr.rejWickRatio = 0.0; sr.rejRatiosOk = false;
   sr.rejCalcOk = false;
   sr.rsiPrev = 0.0; sr.rsiCurr = 0.0;
   sr.bid = 0.0; sr.ask = 0.0; sr.spreadPips = 0.0; sr.entry = 0.0; sr.sl = 0.0; sr.tp = 0.0;
   sr.distSL = 0.0; sr.distTP = 0.0; sr.rrBrut = 0.0; sr.minDist = 0.0; sr.stopsLevel = 0; sr.freezeLevel = 0;
   sr.availAlign = false; sr.availStruct = false; sr.availMom = false; sr.availPull = false;
   sr.availExec = false; sr.scoreDisponible = false;
   sr.aM15 = 0.0; sr.aM5 = 0.0; sr.sAdx = 0.0; sr.sRoom = 0.0; sr.scoreAlign = 0.0; sr.scoreStruct = 0.0;
   sr.scoreMom = 0.0; sr.scorePull = 0.0; sr.scoreExec = 0.0; sr.score = 0.0;
   sr.calcCauses = "";
  }

ENUM_APEX_SIGNAL_CODE CApexSignalEngine::Set(SignalResult &sr, const ENUM_APEX_SIGNAL_CODE c, const string motif) const
  {
   sr.code  = c;
   sr.motif = motif;
   sr.emis  = (c == SIG_EMIS);
   return c;
  }

//+------------------------------------------------------------------+
//| Etapes 2 a 5 (tables 11.1 et 11.2). Renvoie true si toutes        |
//| passent ; sr.direction = d.                                       |
//+------------------------------------------------------------------+
bool CApexSignalEngine::Gates(const MarketState &ms, const SessionState &ss, SignalResult &sr) const
  {
   //--- 2 : donnees amont
   if(ms.data == DATA_INSUFFISANTE)
     { Set(sr, SIG_DATA_INSUFFISANTE, "amont : " + ms.motif); return false; }
   if(ms.data != DATA_OK)
     { Set(sr, SIG_DATA_INVALIDE, "amont : " + ms.motif); return false; }
   //--- 3 : session
   switch(ss.state)
     {
      case SESS_DANS_FENETRE:
         break;
      case SESS_HORS_FENETRE:
         Set(sr, SIG_ABST_SESSION, "session HORS_FENETRE : " + ss.motif);
         return false;
      case SESS_NON_VERIFIEE:
         Set(sr, SIG_ABST_SESSION_UNVERIFIED, "session NON_VERIFIEE : " + ss.motif);
         return false;
      case SESS_HEURES_INVALIDES:
         Set(sr, SIG_ABST_SESSION, "heures invalides");
         return false;
      case SESS_HEURE_ILLISIBLE:
         Set(sr, SIG_DATA_INVALIDE, "session HEURE_ILLISIBLE : " + ss.motif);
         return false;
      default:
         Set(sr, SIG_DATA_INVALIDE, "session NON_INITIALISE : " + ss.motif);
         return false;
     }
   //--- 4 : volatilite
   if(ms.volatility == VOL_EXTREME)
     { Set(sr, SIG_ABST_VOL_EXTREME, "volatilite EXTREME"); return false; }
   //--- 5 : structure
   if(ms.structure == STRUCT_HAUSSIER)
      sr.direction = 1;
   else if(ms.structure == STRUCT_BAISSIER)
      sr.direction = -1;
   else
     { Set(sr, SIG_ABST_STRUCTURE, "structure non directionnelle"); return false; }
   return true;
  }

//+------------------------------------------------------------------+
//| Evaluate (pure) : etapes 1 (precondition), 2 a 5, 7 (sur 'in'),  |
//| 7b, 7c, 8, 9, puis 10 a 19 hors compteur de setup (Run).          |
//+------------------------------------------------------------------+
ENUM_APEX_SIGNAL_CODE CApexSignalEngine::Evaluate(const SApexConfig &cfg, const SymbolSpecs &specs,
                                                  const MarketState &ms, const SessionState &ss,
                                                  const SignalInputs &in, SignalResult &out) const
  {
   ResetResult(out);
   out.code           = SIG_DATA_INVALIDE;
   out.barTime        = ms.barTime;
   out.tDecision      = ss.tDecision;
   out.structure      = ms.structure;
   out.volatility     = ms.volatility;
   out.sessionCode    = ss.code;
   out.offsetVerified = ss.offsetVerified;
   out.sessionBasis   = ss.basis;
   out.stopsLevel     = specs.stopsLevel;
   out.freezeLevel    = specs.freezeLevel;

   //--- 1 : constantes d'Init (memes formules que E2/E3 ; precondition)
   double denAdx  = cfg.adxRefHigh - cfg.adxTrendMin;
   double minDist = (double)specs.stopsLevel * specs.point;
   if(!MathIsValidNumber(denAdx))  return Set(out, SIG_DATA_INVALIDE, "denominateur ADX non fini");
   if(!(denAdx > 0.0))             return Set(out, SIG_DATA_INVALIDE, "denominateur ADX nul (FTZ/DAZ)");
   if(!MathIsValidNumber(minDist)) return Set(out, SIG_DATA_INVALIDE, "minDist non fini");
   if(specs.stopsLevel > 0 && !(minDist > 0.0))
      return Set(out, SIG_DATA_INVALIDE, "minDist non positif");
   out.minDist = minDist;

   //--- 2 a 5
   if(!Gates(ms, ss, out))
      return out.code;
   int d = out.direction;

   //--- 7 : taille, orientation, finitude (liste H1), ATR > 0
   int L  = cfg.structLookbackBars;
   int D  = cfg.structFractalDepth;
   int nT = L + D;
   if(ArraySize(in.tr) != nT)
      return Set(out, SIG_DATA_INVALIDE, "copie incomplete : M5 (taille=" + (string)ArraySize(in.tr) +
                 ", attendu " + (string)nT + ")");
   for(int k = 0; k + 1 < nT; k++)
      if(!(in.tr[k].time > in.tr[k + 1].time))
         return Set(out, SIG_DATA_INVALIDE, "orientation M5 invalide (temps non strictement decroissants, k=" +
                    (string)k + ")");
   string bad = "";
   if(!MathIsValidNumber(in.emaCtxFast))      bad = "emaCtxFast";
   else if(!MathIsValidNumber(in.emaCtxSlow)) bad = "emaCtxSlow";
   else if(!MathIsValidNumber(in.atrCtx))     bad = "atrCtx";
   else if(!MathIsValidNumber(in.emaTrFast))  bad = "emaTrFast";
   else if(!MathIsValidNumber(in.emaTrMid))   bad = "emaTrMid";
   else if(!MathIsValidNumber(in.emaTrSlow))  bad = "emaTrSlow";
   else if(!MathIsValidNumber(in.atrTr))      bad = "atrTr";
   if(bad == "")
     {
      for(int k = 0; k < nT && bad == ""; k++)
        {
         if(!MathIsValidNumber(in.tr[k].open))       bad = "tr[" + (string)k + "].open";
         else if(!MathIsValidNumber(in.tr[k].high))  bad = "tr[" + (string)k + "].high";
         else if(!MathIsValidNumber(in.tr[k].low))   bad = "tr[" + (string)k + "].low";
         else if(!MathIsValidNumber(in.tr[k].close)) bad = "tr[" + (string)k + "].close";
        }
     }
   if(bad == "")
     {
      if(!MathIsValidNumber(in.en1.open))       bad = "en1.open";
      else if(!MathIsValidNumber(in.en1.high))  bad = "en1.high";
      else if(!MathIsValidNumber(in.en1.low))   bad = "en1.low";
      else if(!MathIsValidNumber(in.en1.close)) bad = "en1.close";
      else if(!MathIsValidNumber(in.atrEn))     bad = "atrEn";
      else if(!MathIsValidNumber(in.rsi1))      bad = "rsi1";
      else if(!MathIsValidNumber(in.rsi2))      bad = "rsi2";
     }
   if(bad != "")
      return Set(out, SIG_DATA_INVALIDE, "valeur non finie : " + bad);
   if(!(in.atrCtx > 0.0)) return Set(out, SIG_DATA_INVALIDE, "ATR <= 0 : atrCtx");
   if(!(in.atrTr > 0.0))  return Set(out, SIG_DATA_INVALIDE, "ATR <= 0 : atrTr");
   if(!(in.atrEn > 0.0))  return Set(out, SIG_DATA_INVALIDE, "ATR <= 0 : atrEn");

   //--- 7b : normalisations (N10)
   double delta = cfg.pullbackTolATR * in.atrTr;
   double dA15  = cfg.alignRefATR * in.atrCtx;
   double dA5   = cfg.alignRefATR * in.atrTr;
   double dSw   = cfg.swingRefATR * in.atrTr;
   string nb = "";
   if(!(MathIsValidNumber(delta) && delta > 0.0))     nb = "delta";
   else if(!(MathIsValidNumber(dA15) && dA15 > 0.0))  nb = "denAlignM15";
   else if(!(MathIsValidNumber(dA5) && dA5 > 0.0))    nb = "denAlignM5";
   else if(!(MathIsValidNumber(dSw) && dSw > 0.0))    nb = "denSwing";
   if(nb != "")
      return Set(out, SIG_DATA_INVALIDE, "normalisation non finie ou nulle : " + nb);
   out.normOk      = true;
   out.delta       = delta;
   out.denAlignM15 = dA15;
   out.denAlignM5  = dA5;
   out.denSwing    = dSw;

   //--- 7c : calculabilite de (C) (N11)
   double rng  = in.en1.high - in.en1.low;
   double body = MathAbs(in.en1.close - in.en1.open);
   double wick = (d > 0 ? MathMin(in.en1.open, in.en1.close) - in.en1.low
                        : in.en1.high - MathMax(in.en1.open, in.en1.close));
   double thr  = cfg.rejMinRangeATR * in.atrEn;
   string nc = "";
   if(!MathIsValidNumber(rng))                    nc += (nc == "" ? "" : ", ") + "range";
   if(!MathIsValidNumber(body))                   nc += (nc == "" ? "" : ", ") + "body";
   if(!MathIsValidNumber(wick))                   nc += (nc == "" ? "" : ", ") + "meche";
   if(!(MathIsValidNumber(thr) && thr > 0.0))     nc += (nc == "" ? "" : ", ") + "seuilRange";
   if(nc != "")
      return Set(out, SIG_DATA_INVALIDE, "rejet non calculable : " + nc);
   out.rejCalcOk = true;

   //--- 8 : synchronisation T1 a T6 (tous evalues)
   int psCtx = PeriodSeconds(cfg.tfContext);
   int psTr  = PeriodSeconds(cfg.tfTrend);
   out.sync[0] = (ms.barTime == ss.barTime && ss.barTime == in.en1.time);
   out.sync[1] = (ss.tDecision > 0 && ss.tDecision > in.en1.time);
   out.sync[2] = (in.tCtx0 <= ss.tDecision && ss.tDecision < in.tCtx0 + psCtx &&
                  in.tTr0 <= ss.tDecision && ss.tDecision < in.tTr0 + psTr);
   out.sync[3] = (in.tCtx1 + psCtx <= ss.tDecision && in.tTr1 + psTr <= ss.tDecision);
   out.sync[4] = (in.tr[0].time == in.tTr1 && in.en1.time == ms.barTime);
   out.sync[5] = (in.atrTr == ms.atrM5 && in.atrEn == ms.atrM1);
   string ts = "";
   for(int k = 0; k < 6; k++)
      if(!out.sync[k])
         ts += (ts == "" ? "" : ", ") + "T" + (string)(k + 1);
   if(ts != "")
      return Set(out, SIG_DATA_INVALIDE, "synchronisation KO : " + ts);

   //--- 9 : snapshot Bid/Ask
   out.bid = in.bid;
   out.ask = in.ask;
   if(!MathIsValidNumber(in.bid) || !MathIsValidNumber(in.ask))
      return Set(out, SIG_DATA_INVALIDE, "snapshot Bid/Ask non fini");
   if(!(in.bid > 0.0) || !(in.ask > 0.0) || !(in.ask >= in.bid))
      return Set(out, SIG_DATA_INVALIDE, "snapshot Bid/Ask invalide (Bid > 0, Ask > 0, Ask >= Bid exiges)");

   //=== A partir d'ici, tout est calcule et journalise (A-7) ===
   double l1 = in.tr[0].low, h1 = in.tr[0].high, c1 = in.tr[0].close;
   double e20 = in.emaTrMid;

   //--- 10 (A)
   bool profond;
   double ext;
   out.ema20        = e20;
   out.condA        = Pullback(d, e20, delta, l1, h1, c1, profond, ext);
   out.extreme      = ext;
   out.pullbackDist = (ext - e20) / in.atrTr;

   //--- 11 (B)
   int sShift;
   double sRef;
   bool found = FindSwing(in.tr, L, D, d, sShift, sRef);
   out.swingShift  = (found ? sShift : -1);
   out.swingRef    = (found ? sRef : 0.0);
   out.structState = StructState(d, found, sRef, l1, h1, c1);
   out.condB       = (out.structState == SST_INTACTE);

   //--- 12 (C) et ratios journalises
   out.condC        = Rejection(cfg, d, in.en1, in.atrEn);
   out.rejRange     = rng;
   out.rejRangeATR  = rng / in.atrEn;
   out.rejRatiosOk  = (rng > 0.0);
   if(out.rejRatiosOk)
     {
      out.rejBodyRatio = body / rng;
      out.rejWickRatio = wick / rng;
     }

   //--- 13 (D)
   out.rsiCurr = in.rsi1;
   out.rsiPrev = in.rsi2;
   out.condD   = RsiTurn(cfg, d, in.rsi1, in.rsi2);

   //--- 14 spread
   double sp = (in.ask - in.bid) / specs.pip;
   out.spreadPips = sp;
   out.spreadOk   = (sp <= cfg.maxSpreadPips);

   //--- 15 SL, entry, distSL, TP, distTP, rrBrut, room
   double entry  = (d > 0 ? in.ask : in.bid);
   double sl     = (d > 0 ? MathMin(in.en1.low, l1) - cfg.slATRMult * in.atrEn
                          : MathMax(in.en1.high, h1) + cfg.slATRMult * in.atrEn);
   double distSL = d * (entry - sl);
   double tp     = entry + d * cfg.tpRR * distSL;
   double distTP = d * (tp - entry);
   double rr     = (MathIsValidNumber(distSL) && distSL != 0.0 ? distTP / distSL : ApexSignalNaN());
   out.entry  = entry;
   out.sl     = sl;
   out.tp     = tp;
   out.distSL = distSL;
   out.distTP = distTP;
   out.rrBrut = rr;
   double room = 0.0;
   if(found)
     {
      room       = d * (entry - sRef);
      out.room   = room;
      out.roomOk = (MathIsValidNumber(room) && room > 0.0);
     }

   //--- 16 stopsLevel
   out.stopsOk = StopsOk(d, in.bid, in.ask, sl, tp, minDist);

   //--- 17 numerateurs, sous-scores, composantes, score
   string causes = "";
   if(!MathIsValidNumber(sl))     causes += (causes == "" ? "" : " ; ") + "SL non fini";
   if(!MathIsValidNumber(tp))     causes += (causes == "" ? "" : " ; ") + "TP non fini";
   if(!MathIsValidNumber(distSL)) causes += (causes == "" ? "" : " ; ") + "distSL non fini";
   if(!MathIsValidNumber(distTP)) causes += (causes == "" ? "" : " ; ") + "distTP non fini";
   if(!MathIsValidNumber(rr))     causes += (causes == "" ? "" : " ; ") + "rrBrut non fini";
   if(MathIsValidNumber(distSL) && distSL == 0.0)
      causes += (causes == "" ? "" : " ; ") + "distance nulle";
   else if(MathIsValidNumber(distSL) && distSL < 0.0)
      causes += (causes == "" ? "" : " ; ") + "SL cote gain";
   if(MathIsValidNumber(distTP) && !(distTP > 0.0))
      causes += (causes == "" ? "" : " ; ") + "distTP <= 0";

   double num[7];
   string numName[7] = {"numAlignM15", "numAlignM5", "numADX", "numRoom", "numMom", "numPull", "numExec"};
   bool numUsed[7]   = {true, true, true, true, true, true, true};
   Numerators(cfg, ms, in, out, num);
   numUsed[3] = found;
   bool numOk[7];
   for(int k = 0; k < 7; k++)
     {
      numOk[k] = (numUsed[k] && MathIsValidNumber(num[k]));
      if(numUsed[k] && !numOk[k])
         causes += (causes == "" ? "" : " ; ") + "numerateur non fini : " + numName[k];
     }

   double sub[7];
   bool subOk[7];
   for(int k = 0; k < 7; k++)
     {
      sub[k]   = 0.0;
      subOk[k] = false;
     }
   if(numOk[0]) subOk[0] = Clamp01(num[0] / dA15, sub[0]);
   if(numOk[1]) subOk[1] = Clamp01(num[1] / dA5, sub[1]);
   if(numOk[2]) subOk[2] = Clamp01(num[2] / denAdx, sub[2]);
   if(numOk[3])
     {
      if(num[3] > 0.0) subOk[3] = Clamp01(num[3] / dSw, sub[3]);
      else             { sub[3] = 0.0; subOk[3] = true; }
     }
   if(numOk[4]) subOk[4] = Clamp01(num[4] / cfg.rsiSlopeRef, sub[4]);
   if(numOk[5]) subOk[5] = Clamp01(1.0 - num[5] / delta, sub[5]);
   if(numOk[6]) subOk[6] = Clamp01(num[6] / cfg.maxSpreadPips, sub[6]);
   string subName[7] = {"aM15", "aM5", "sAdx", "sRoom", "sMom", "sPull", "sExec"};
   for(int k = 0; k < 7; k++)
      if(numOk[k] && !subOk[k])
         causes += (causes == "" ? "" : " ; ") + "sous-score non calculable : " + subName[k];

   //--- Regle NA : un sous-score, une composante ou un score indisponible vaut NaN (journal "NA",
   //    jamais une sentinelle 0) ; les indicateurs avail* restent la reference des decisions.
   double nan = ApexSignalNaN();
   for(int k = 0; k < 7; k++)
      if(!subOk[k])
         sub[k] = nan;
   out.aM15  = sub[0];
   out.aM5   = sub[1];
   out.sAdx  = sub[2];
   out.sRoom = sub[3];
   out.availAlign  = (subOk[0] && subOk[1]);
   out.availStruct = (subOk[2] && subOk[3]);
   out.availMom    = subOk[4];
   out.availPull   = subOk[5];
   out.availExec   = subOk[6];
   out.scoreAlign  = (out.availAlign  ? MathMin(sub[0], sub[1]) : nan);
   out.scoreStruct = (out.availStruct ? 0.5 * sub[2] + 0.5 * sub[3] : nan);
   out.scoreMom    = (out.availMom    ? sub[4] : nan);
   out.scorePull   = (out.availPull   ? sub[5] : nan);
   out.scoreExec   = (out.availExec   ? sub[6] : nan);
   out.scoreDisponible = (out.availAlign && out.availStruct && out.availMom && out.availPull && out.availExec);
   out.score = nan;
   if(out.scoreDisponible)
     {
      out.score = Score(cfg, out.scoreAlign, out.scoreStruct, out.scoreMom, out.scorePull, out.scoreExec);
      if(!MathIsValidNumber(out.score))
        {
         causes += (causes == "" ? "" : " ; ") + "score non fini";
         out.scoreDisponible = false;
        }
     }
   out.calcOk     = (causes == "");
   out.calcCauses = causes;
   out.rrOk       = (out.calcOk && rr >= cfg.minRR - 1e-9);
   out.scoreOk    = (out.calcOk && out.scoreDisponible && out.score >= (double)cfg.scoreMin);

   //--- 18 setupTime (le compteur est tenu par Run)
   out.setupTime = in.tr[0].time;

   //--- 19 code = premiere condition fausse (11.3)
   if(!out.condA)
     {
      if(profond)
         return Set(out, SIG_REJET_RETRACEMENT_PROFOND,
                    (d > 0 ? "retracement profond : L1 < EMA20 - delta" : "retracement profond : H1 > EMA20 + delta"));
      return Set(out, SIG_ABST_RETRACEMENT,
                 "retracement non atteint : extreme hors [EMA20 - delta, EMA20 + delta] ou cloture du mauvais cote");
     }
   if(out.structState == SST_ABSENTE)
      return Set(out, SIG_ABST_STRUCT_ABSENTE, "aucune fractale confirmee dans [1+D, L]");
   if(out.structState == SST_CASSEE)
      return Set(out, SIG_ABST_STRUCT_CASSEE,
                 (d > 0 ? "structure cassee sur M5[1] (C1 < s*)" : "structure cassee sur M5[1] (C1 > s*)"));
   if(out.structState == SST_MENACEE)
      return Set(out, SIG_ABST_STRUCT_MENACEE,
                 (d > 0 ? "structure menacee sur M5[1] (L1 <= s* et C1 >= s*)"
                        : "structure menacee sur M5[1] (H1 >= s* et C1 <= s*)"));
   if(!out.condC)
      return Set(out, SIG_ABST_REJET, "rejet absent sur M1[1]");
   if(!out.condD)
      return Set(out, SIG_ABST_RSI, "RSI sans retournement");
   if(!out.spreadOk)
      return Set(out, SIG_ABST_SPREAD, "spread > maxSpreadPips");
   if(!out.calcOk)
      return Set(out, SIG_REFUS_CALC_INVALIDE, causes);
   if(!out.roomOk)
      return Set(out, SIG_ABST_STRUCT_MENACEE, "room <= 0 a l'entree actuelle (entry au-dela du swing)");
   if(!out.stopsOk)
      return Set(out, SIG_REFUS_INVALID_STOPS_DISTANCE, "distance des stops < minDist");
   if(!out.rrOk)
      return Set(out, SIG_ABST_RR, "rrBrut < minRR - 1e-9");
   if(!out.scoreOk)
      return Set(out, SIG_ABST_SCORE, "score < scoreMin");
   return Set(out, SIG_EMIS, "");
  }

//+------------------------------------------------------------------+
//| Etapes 6 et 7 (copies) : lectures du fournisseur. false => sr     |
//| rempli (DATA_INSUFFISANTE / DATA_INVALIDE).                       |
//+------------------------------------------------------------------+
bool CApexSignalEngine::ReadInputs(SignalInputs &in, SignalResult &sr)
  {
   //--- 6 : Bars propres au signal
   int need[3];
   BarsNeeded(m_cfg, need[0], need[1], need[2]);
   string tfName[3] = {"contexte", "tendance", "entree"};
   for(int k = 0; k < 3; k++)
     {
      int b = m_data.BarsCount(m_symbol, m_tf[k]);
      if(b < need[k])
        {
         Set(sr, SIG_DATA_INSUFFISANTE, "Bars " + tfName[k] + "=" + (string)b + " < " + (string)need[k]);
         return false;
        }
     }

   //--- 7 : copies (nombre copie ET taille)
   datetime t[];
   int n;
   ArraySetAsSeries(t, true);
   n = m_data.CopyTimes(m_symbol, m_tf[0], 0, 2, t);
   if(n != 2 || ArraySize(t) != 2)
     { Set(sr, SIG_DATA_INVALIDE, "copie incomplete : heures contexte (n=" + (string)n + ")"); return false; }
   in.tCtx0 = t[0];
   in.tCtx1 = t[1];
   ArrayFree(t);
   ArraySetAsSeries(t, true);
   n = m_data.CopyTimes(m_symbol, m_tf[1], 0, 2, t);
   if(n != 2 || ArraySize(t) != 2)
     { Set(sr, SIG_DATA_INVALIDE, "copie incomplete : heures tendance (n=" + (string)n + ")"); return false; }
   in.tTr0 = t[0];
   in.tTr1 = t[1];

   string hName[9] = {"emaCtxFast", "emaCtxSlow", "atrCtx", "emaTrFast", "emaTrMid", "emaTrSlow", "atrTr", "atrEn", "rsi"};
   double v[9];
   for(int k = 0; k < 8; k++)
     {
      double b[];
      ArraySetAsSeries(b, true);
      n = m_data.CopyBuf(m_h[k], 1, 1, b);
      if(n != 1 || ArraySize(b) != 1)
        { Set(sr, SIG_DATA_INVALIDE, "copie incomplete : " + hName[k] + " (n=" + (string)n + ")"); return false; }
      v[k] = b[0];
     }
   double r[];
   ArraySetAsSeries(r, true);
   n = m_data.CopyBuf(m_h[8], 1, 2, r);
   if(n != 2 || ArraySize(r) != 2)
     { Set(sr, SIG_DATA_INVALIDE, "copie incomplete : rsi (n=" + (string)n + ")"); return false; }
   in.emaCtxFast = v[0];
   in.emaCtxSlow = v[1];
   in.atrCtx     = v[2];
   in.emaTrFast  = v[3];
   in.emaTrMid   = v[4];
   in.emaTrSlow  = v[5];
   in.atrTr      = v[6];
   in.atrEn      = v[7];
   in.rsi1       = r[0];
   in.rsi2       = r[1];

   int nT = m_cfg.structLookbackBars + m_cfg.structFractalDepth;
   ArraySetAsSeries(in.tr, true);
   n = m_data.CopyBars(m_symbol, m_tf[1], 1, nT, in.tr);
   if(n != nT || ArraySize(in.tr) != nT)
     { Set(sr, SIG_DATA_INVALIDE, "copie incomplete : M5 (n=" + (string)n + ", attendu " + (string)nT + ")"); return false; }
   MqlRates m1[];
   ArraySetAsSeries(m1, true);
   n = m_data.CopyBars(m_symbol, m_tf[2], 1, 1, m1);
   if(n != 1 || ArraySize(m1) != 1)
     { Set(sr, SIG_DATA_INVALIDE, "copie incomplete : M1 (n=" + (string)n + ")"); return false; }
   in.en1 = m1[0];
   return true;
  }

//+------------------------------------------------------------------+
//| Compteurs du bilan (journal uniquement)                           |
//+------------------------------------------------------------------+
void CApexSignalEngine::Count(const SignalResult &sr)
  {
   m_nEval++;
   int c = (int)sr.code;
   if(c >= 0 && c < APEX_SIG_NCODES)
      m_codeCount[c]++;
   if(sr.code == SIG_DATA_INVALIDE && StringFind(sr.motif, "normalisation non finie ou nulle") == 0)
      m_fail7b++;
   if(sr.code == SIG_DATA_INVALIDE && StringFind(sr.motif, "rejet non calculable") == 0)
      m_fail7c++;
   if(sr.rejCalcOk)                         // etape 8 evaluee
      for(int k = 0; k < 6; k++)
         if(!sr.sync[k])
            m_syncFail[k]++;
  }

//+------------------------------------------------------------------+
//| Run : flux 0 a 19 (8). Aucun appel au fournisseur si le moteur    |
//| n'est pas pret.                                                   |
//+------------------------------------------------------------------+
ENUM_APEX_SIGNAL_CODE CApexSignalEngine::Run(const MarketState &ms, const SessionState &ss, SignalResult &sr)
  {
   //--- 0 : reset complet
   ResetResult(sr);
   sr.barTime        = ms.barTime;
   sr.tDecision      = ss.tDecision;
   sr.structure      = ms.structure;
   sr.volatility     = ms.volatility;
   sr.sessionCode    = ss.code;
   sr.offsetVerified = ss.offsetVerified;
   sr.sessionBasis   = ss.basis;

   //--- 1 : moteur non pret
   if(!m_initOk)
     {
      Set(sr, SIG_DATA_INVALIDE, (m_initMotif != "" ? m_initMotif : "moteur non initialise"));
      Count(sr);
      return sr.code;
     }
   //--- 2 a 5
   if(!Gates(ms, ss, sr))
     {
      Count(sr);
      return sr.code;
     }
   //--- 6 et 7 (copies)
   SignalInputs in;
   if(!ReadInputs(in, sr))
     {
      Count(sr);
      return sr.code;
     }
   //--- 9 : snapshot unique (verifie a sa place par Evaluate)
   MqlTick tick;
   ZeroMemory(tick);
   bool quoteOk = m_data.Quote(m_symbol, tick);
   in.bid = (quoteOk ? tick.bid : ApexSignalNaN());
   in.ask = (quoteOk ? tick.ask : ApexSignalNaN());

   Evaluate(m_cfg, m_specs, ms, ss, in, sr);
   if(!quoteOk && sr.code == SIG_DATA_INVALIDE && StringFind(sr.motif, "snapshot Bid/Ask") == 0)
      sr.motif = "snapshot Bid/Ask : SymbolInfoTick en echec";

   //--- max|dATR| (etape 8 evaluee)
   if(sr.rejCalcOk)
     {
      double da = MathMax(MathAbs(in.atrTr - ms.atrM5), MathAbs(in.atrEn - ms.atrM1));
      if(MathIsValidNumber(da) && (!m_deltaAtrSet || da > m_maxDeltaAtr))
        {
         m_maxDeltaAtr = da;
         m_deltaAtrSet = true;
        }
     }
   //--- 18 : compteur de setup (12), emissions uniquement
   if(sr.code == SIG_EMIS)
     {
      if(sr.setupTime == m_setupTime && sr.direction == m_setupDir && m_setupCount > 0)
         m_setupCount++;
      else
        {
         m_setupTime  = sr.setupTime;
         m_setupDir   = sr.direction;
         m_setupCount = 1;
        }
      sr.setupCount = m_setupCount;
      int hi = (m_setupCount > 5 ? 6 : m_setupCount);
      m_setupHist[hi]++;
     }
   Count(sr);
   return sr.code;
  }

//+------------------------------------------------------------------+
//| Journal                                                           |
//+------------------------------------------------------------------+
string CApexSignalEngine::CodeText(const ENUM_APEX_SIGNAL_CODE c) const
  {
   switch(c)
     {
      case SIG_EMIS:                         return "EMIS";
      case SIG_ABST_SESSION:                 return "ABST_SESSION";
      case SIG_ABST_SESSION_UNVERIFIED:      return "ABST_SESSION_UNVERIFIED";
      case SIG_ABST_VOL_EXTREME:             return "ABST_VOL_EXTREME";
      case SIG_ABST_STRUCTURE:               return "ABST_STRUCTURE";
      case SIG_REJET_RETRACEMENT_PROFOND:    return "REJET_RETRACEMENT_PROFOND";
      case SIG_ABST_RETRACEMENT:             return "ABST_RETRACEMENT";
      case SIG_ABST_STRUCT_ABSENTE:          return "ABST_STRUCT_ABSENTE";
      case SIG_ABST_STRUCT_CASSEE:           return "ABST_STRUCT_CASSEE";
      case SIG_ABST_STRUCT_MENACEE:          return "ABST_STRUCT_MENACEE";
      case SIG_ABST_REJET:                   return "ABST_REJET";
      case SIG_ABST_RSI:                     return "ABST_RSI";
      case SIG_ABST_SPREAD:                  return "ABST_SPREAD";
      case SIG_REFUS_CALC_INVALIDE:          return "REFUS_CALC_INVALIDE";
      case SIG_REFUS_INVALID_STOPS_DISTANCE: return "REFUS_INVALID_STOPS_DISTANCE";
      case SIG_ABST_RR:                      return "ABST_RR";
      case SIG_ABST_SCORE:                   return "ABST_SCORE";
      case SIG_DATA_INSUFFISANTE:            return "DATA_INSUFFISANTE";
      case SIG_DATA_INVALIDE:                return "DATA_INVALIDE";
     }
   return "?";
  }

string CApexSignalEngine::TfText(const int k) const
  {
   if(!m_paramsSet)
      return "NA";
   return EnumToString(m_tf[k]);
  }

string CApexSignalEngine::HandleText(const int k) const
  {
   string ind[9] = {"EMA", "EMA", "ATR", "EMA", "EMA", "EMA", "ATR", "ATR", "RSI"};
   int    tfi[9] = {0, 0, 0, 1, 1, 1, 1, 2, 2};
   int    pi[9]  = {0, 2, 3, 0, 1, 2, 3, 3, 4};
   if(!m_paramsSet)
      return ind[k] + " NA NA";
   return ind[k] + " " + EnumToString(m_tf[tfi[k]]) + " " + (string)m_per[pi[k]];
  }

string CApexSignalEngine::BarsText(const int k) const
  {
   if(m_barsSet[k])
      return (string)m_bars[k];
   if(m_barsRead[k])
      return "NA(brut=" + (string)m_barsRaw[k] + ")";
   return "NA";
  }

//--- LogConfig (11.5) : lit uniquement la table des etats ; aucun appel de donnees
string CApexSignalEngine::ConfigText(void) const
  {
   string st = (!m_initCalled ? "NON_APPELE" : (m_initOk ? "OK" : "ECHEC(" + m_initMotif + ")"));
   string s = "Signal | config init=" + st +
              " symbole=" + (m_paramsSet ? m_symbol : "NA") +
              " TF ctx/tendance/entree=" + TfText(0) + "/" + TfText(1) + "/" + TfText(2) +
              " periodes emaFast/emaMid/emaSlow/atr/rsi=" +
              (m_paramsSet ? (string)m_per[0] + "/" + (string)m_per[1] + "/" + (string)m_per[2] + "/" +
                             (string)m_per[3] + "/" + (string)m_per[4] : "NA") +
              " handles=";
   for(int k = 0; k < 9; k++)
      s += (k == 0 ? "" : ",") + (string)(k + 1) + ":" + HandleText(k) + ":" +
           (m_h[k] == INVALID_HANDLE ? "INVALID" : (string)m_h[k]);
   s += " Bars=" + BarsText(0) + "/" + BarsText(1) + "/" + BarsText(2);
   s += " denAdx=" + (m_denAdxSet ? ApexSigNum(m_denAdx) : "NA");
   s += " minDist=" + (m_minDistSet ? ApexSigNum(m_minDist) : "NA");
   return s;
  }

void CApexSignalEngine::LogConfig(CApexLogger &log) const
  {
   if(m_initCalled && m_initOk)
      log.Info(ConfigText());
   else
      log.Warn(ConfigText());
   for(int k = 0; k < 3; k++)
      if(m_barsRead[k] && !m_barsSet[k])
         log.Warn("SignalEngine : Bars indisponible " + EnumToString(m_tf[k]) + " (brut=" + (string)m_barsRaw[k] + ")");
  }

//--- Ligne Signal | ... (11.5). Valeurs absentes = NA.
string CApexSignalEngine::ResultText(const SignalResult &sr) const
  {
   bool reached = (sr.code != SIG_DATA_INVALIDE && sr.code != SIG_DATA_INSUFFISANTE &&
                   sr.code != SIG_ABST_SESSION && sr.code != SIG_ABST_SESSION_UNVERIFIED &&
                   sr.code != SIG_ABST_VOL_EXTREME && sr.code != SIG_ABST_STRUCTURE);
   bool syncEval = sr.rejCalcOk;
   bool snap = syncEval && sr.sync[0] && sr.sync[1] && sr.sync[2] && sr.sync[3] && sr.sync[4] && sr.sync[5];
   string s = "Signal | bar=" + (sr.barTime > 0 ? TimeToString(sr.barTime, TIME_DATE | TIME_MINUTES) : "NA") +
              " code=" + CodeText(sr.code) +
              " motif=" + (sr.motif == "" ? "-" : sr.motif);
   if(reached && !sr.calcOk)
      s += " calc=" + sr.calcCauses;
   s += " d=" + (sr.direction > 0 ? "+1" : (sr.direction < 0 ? "-1" : "NA")) +
        " structure=" + EnumToString(sr.structure) + " vol=" + EnumToString(sr.volatility) +
        " session=" + (sr.sessionCode == "" ? "NA" : sr.sessionCode);
   string sync = "NA";
   if(syncEval)
     {
      sync = "";
      for(int k = 0; k < 6; k++)
         sync += (k == 0 ? "" : ",") + "T" + (string)(k + 1) + ":" + (sr.sync[k] ? "ok" : "KO");
     }
   s += " sync=" + sync;
   s += " norm=" + (sr.normOk ? "OK(delta=" + ApexSigNum(sr.delta) + " dA15=" + ApexSigNum(sr.denAlignM15) +
                                " dA5=" + ApexSigNum(sr.denAlignM5) + " dSw=" + ApexSigNum(sr.denSwing) + ")"
                              : (StringFind(sr.motif, "normalisation") == 0 ? "KO" : "NA"));
   s += " rej=" + (sr.rejCalcOk ? "OK" : (sr.normOk ? "NC" : "NA"));
   if(!reached)
     {
      if(snap)
         s += " | bid=" + ApexSigNum(sr.bid) + " ask=" + ApexSigNum(sr.ask);
      return s;
     }
   s += " | A=" + ApexSigBool(sr.condA) + " ema20=" + ApexSigNum(sr.ema20) + " ext=" + ApexSigNum(sr.extreme) +
        " pbDist=" + ApexSigNum(sr.pullbackDist);
   string st = "NA";
   switch(sr.structState)
     {
      case SST_INTACTE: st = "INTACTE"; break;
      case SST_MENACEE: st = "MENACEE"; break;
      case SST_CASSEE:  st = "CASSEE";  break;
      case SST_ABSENTE: st = "ABSENTE"; break;
      default: break;
     }
   bool sw = (sr.swingShift >= 0);
   bool roomFini = (sw && MathIsValidNumber(sr.room));              // N4 : room non fini => room, roomOk NA
   s += " | B=" + ApexSigBool(sr.condB) + " state=" + st +
        " swing@" + (sw ? (string)sr.swingShift : "NA") + "=" + (sw ? ApexSigNum(sr.swingRef) : "NA") +
        " room=" + (roomFini ? ApexSigNum(sr.room) : "NA") +
        " roomOk=" + (roomFini ? (sr.roomOk ? "true" : "false") : "NA") +
        " sRoom=" + (roomFini && sr.availStruct ? ApexSigNum(sr.sRoom) : "NA");
   s += " | C=" + ApexSigBool(sr.condC) + " range=" + ApexSigNum(sr.rejRange) +
        " rangeATR=" + ApexSigNum(sr.rejRangeATR) +
        " body=" + (sr.rejRatiosOk ? ApexSigNum(sr.rejBodyRatio) : "NA") +
        " wick=" + (sr.rejRatiosOk ? ApexSigNum(sr.rejWickRatio) : "NA");
   s += " | D=" + ApexSigBool(sr.condD) + " rsi1=" + ApexSigNum(sr.rsiCurr) + " rsi2=" + ApexSigNum(sr.rsiPrev);
   s += " | bid=" + ApexSigNum(sr.bid) + " ask=" + ApexSigNum(sr.ask) +
        " spread=" + ApexSigNum(sr.spreadPips) + "(" + ApexSigBool(sr.spreadOk) + ")" +
        " entry=" + ApexSigNum(sr.entry) + " sl=" + ApexSigNum(sr.sl) + " tp=" + ApexSigNum(sr.tp) +
        " distSL=" + ApexSigNum(sr.distSL) + " distTP=" + ApexSigNum(sr.distTP) +
        " rr=" + ApexSigNum(sr.rrBrut) + " minDist=" + ApexSigNum(sr.minDist) +
        " stops=" + ApexSigBool(sr.stopsOk) + " freeze=" + (string)sr.freezeLevel;
   s += " | score=" + (sr.scoreDisponible ? ApexSigNum(sr.score) : "NA") +
        " align=" + (sr.availAlign ? ApexSigNum(sr.scoreAlign) : "NA") +
        " struct=" + (sr.availStruct ? ApexSigNum(sr.scoreStruct) : "NA") +
        " mom=" + (sr.availMom ? ApexSigNum(sr.scoreMom) : "NA") +
        " pull=" + (sr.availPull ? ApexSigNum(sr.scorePull) : "NA") +
        " exec=" + (sr.availExec ? ApexSigNum(sr.scoreExec) : "NA");
   s += " | setup=" + (sr.setupTime > 0 ? TimeToString(sr.setupTime, TIME_DATE | TIME_MINUTES) : "NA") +
        " n=" + (sr.setupCount > 0 ? (string)sr.setupCount : "NA");
   return s;
  }

void CApexSignalEngine::LogResult(const SignalResult &sr, CApexLogger &log) const
  {
   bool warn = (sr.code == SIG_DATA_INVALIDE || sr.code == SIG_DATA_INSUFFISANTE ||
                sr.code == SIG_REFUS_CALC_INVALIDE ||
                (sr.code == SIG_ABST_SESSION && sr.motif == "heures invalides"));
   if(warn)
      log.Warn(ResultText(sr));
   else
      log.Info(ResultText(sr));
  }

string CApexSignalEngine::SummaryText(void) const
  {
   string s = "Signal | bilan init=" + (!m_initCalled ? "NON_APPELE" : (m_initOk ? "OK" : "ECHEC(" + m_initMotif + ")")) +
              " evaluations=" + (string)m_nEval + " codes:";
   for(int k = 0; k < APEX_SIG_NCODES; k++)
      s += " " + CodeText((ENUM_APEX_SIGNAL_CODE)k) + "=" + (string)m_codeCount[k];
   s += " sync:";
   for(int k = 0; k < 6; k++)
      s += " T" + (string)(k + 1) + "=" + (string)m_syncFail[k];
   s += " 7b=" + (string)m_fail7b + " 7c=" + (string)m_fail7c;
   s += " max|dATR|=" + (m_deltaAtrSet ? ApexSigNum(m_maxDeltaAtr) : "NA");
   s += " setupCount:";
   for(int k = 1; k <= 5; k++)
      s += " " + (string)k + "=" + (string)m_setupHist[k];
   s += " >5=" + (string)m_setupHist[6];
   return s;
  }

void CApexSignalEngine::LogSummary(CApexLogger &log) const
  {
   log.Info(SummaryText());
  }

#endif // APEX_SIGNALENGINE_MQH
