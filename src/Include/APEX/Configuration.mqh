//+------------------------------------------------------------------+
//|                                                Configuration.mqh  |
//|            Project APEX v0.2 - Lot 1 : configuration & Validate    |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  Ce module declare TOUS les parametres 'input' de l'EA (surface    |
//|  de configuration) et fournit :                                   |
//|    - SApexConfig : instantane (snapshot) des parametres validables.|
//|    - Load()      : copie les 'input' dans le snapshot + controle de |
//|                    finitude (MathIsValidNumber) - PLAN v0.2 5.1.    |
//|    - Validate()  : coherence du snapshot (PLAN v0.2 5.1) -> ST_READY|
//|                    ou ST_BLOCKED_CONFIG (fonction PURE, testable).  |
//|  AUCUNE primitive d'execution de trading. Arithmetique pure :      |
//|  aucune primitive d'envoi d'ordre, aucune classe ni structure de    |
//|  requete de trading, et pas meme les fonctions de calcul            |
//|  autorisees (inutiles a ce stade).                                  |
//+------------------------------------------------------------------+
#ifndef APEX_CONFIGURATION_MQH
#define APEX_CONFIGURATION_MQH

#include "Types.mqh"
#include "Logger.mqh"

//==================================================================
//  PARAMETRES 'input' (cf. docs/CONFIGURATION.md)
//  Valeurs par defaut = HYPOTHESES EXPERIMENTALES (non optimisees).
//  Tout ce qui est marque "dynamique" est lu au runtime (lots ult.)
//  et jamais code en dur : seules les valeurs ATTENDUES figurent ici.
//==================================================================

//--- General -------------------------------------------------------
input string         InpSymbol             = "EURUSDc";          // symbole reel (SpecGuard resout/valide au runtime ; "" = graphique)
input ulong          InpMagicNumber        = 20260101;           // identifiant des positions de l'EA
input ENUM_APEX_MODE InpMode               = MODE_ANALYSE_SEULE; // ANALYSE_SEULE / BACKTEST / DEMO / REEL
input bool           InpTradingEnabled     = false;              // garde-fou reel (sans effet : aucune execution n'existe)
input long           InpExpectedLeverage   = 100;                // levier attendu (ecart avec ACCOUNT_LEVERAGE => BLOCKED_SPECS, lot ult.)

//--- Unites de temps (multi-timeframe) -----------------------------
input ENUM_TIMEFRAMES InpTF_Context        = PERIOD_M15;         // contexte general
input ENUM_TIMEFRAMES InpTF_Trend          = PERIOD_M5;          // confirmation de tendance / structure
input ENUM_TIMEFRAMES InpTF_Entry          = PERIOD_M1;          // recherche du point d'entree

//--- Gestion du risque ---------------------------------------------
input double         InpRiskPercent            = 0.25;           // % du capital risque par trade
input double         InpMaxDailyLossPercent    = 1.0;            // arret de la journee si atteint
input double         InpMaxDrawdownPercent     = 10.0;           // suspension si DD global depasse
input int            InpMaxOpenPositions       = 1;              // v0.1 : une seule position
input int            InpMaxConsecutiveLosses   = 4;              // suspension apres N pertes d'affilee
input int            InpMaxTradesPerDay        = 6;              // plafond de frequence
input double         InpLotCapManual           = 0;              // 0 = pas de plafond manuel (specs dynamiques)
input double         InpRiskPercentCap         = 2.0;            // plafond de garde : InpRiskPercent > cap => BLOCKED_CONFIG
input bool           InpEnforceTotalRiskBudget = false;          // v0.2 : false (flag journalise seulement)

//--- MarketAnalyzer : indicateurs ----------------------------------
input int            InpEMA_Fast          = 9;                   // EMA rapide (M15, M5)
input int            InpEMA_Mid           = 20;                  // EMA moyenne (M15, M5)
input int            InpEMA_Slow          = 50;                  // EMA lente (M15, M5)
input int            InpRSI_Period        = 14;                  // RSI (M1)
input int            InpATR_Period        = 14;                  // ATR (M15, M5, M1)
input int            InpADX_Period        = 14;                  // ADX (M15)

//--- MarketAnalyzer : structure ------------------------------------
input double         InpADX_TrendMin      = 20.0;                // ADX >= => candidat tendance
input double         InpADX_RangeMax      = 18.0;                // ADX <= => candidat range ; ]18,20[ => TRANSITION
input int            InpStruct_LookbackBars = 20;                // fenetre swings / canal ATR
input double         InpRangeChannelATR   = 1.5;                 // demi-largeur canal LATERAL = k x ATR(M5) autour EMA20
input double         InpRangeContainment  = 0.80;                // fraction min de clotures dans le canal pour LATERAL

//--- MarketAnalyzer : volatilite -----------------------------------
input int            InpVol_ATR_MA_Period = 50;                  // moyenne de reference de l'ATR
input double         InpVol_FaibleMax     = 0.70;                // ratio < => FAIBLE
input double         InpVol_NormaleMax    = 1.30;                // ratio < => NORMALE
input double         InpVol_ExtremeMin    = 2.00;                // ratio >= => EXTREME (bloque) ; entre NormaleMax et ce seuil => ELEVEE

//--- Strategie : Trend Pullback (sorties) --------------------------
input int            InpPullbackAnchorEMA = 20;                  // zone dynamique de retracement (EMA M5)
input double         InpSL_ATR_Mult       = 1.5;                 // SL = k x ATR (plancher = stops level broker)
input double         InpTP_RR             = 2.0;                 // TP a R fixe => rrBrut = InpTP_RR (constant)
input double         InpMinRR             = 1.5;                 // R:R brut minimum (gate) ; InpTP_RR >= InpMinRR verifie
input int            InpScoreMin          = 60;                  // score minimal /100 pour emettre un signal

//--- Strategie : conditions formelles du signal (PLAN 7) -----------
input double         InpPullbackTolATR    = 0.10;                // tolerance autour EMA20 (en ATR M5) - retracement (A)
input int            InpStruct_FractalDepth = 2;                 // profondeur fractale des swings - cassure (B)
input double         InpRejMinRangeATR    = 0.5;                 // range min de la bougie de rejet (en ATR M1) - (C)
input double         InpRejBodyMinRatio   = 0.20;                // corps min / range - (C)
input double         InpRejWickMinRatio   = 0.50;                // meche min / range - (C)
input double         InpRSI_PullbackMax   = 45.0;                // RSI replie sous ce niveau (haussier) - (D)
input double         InpRSI_PullbackMin   = 55.0;                // RSI replie au-dessus de ce niveau (baissier) - (D)

//--- Scoring du signal (sur 100 ; PLAN 7.6 ; 5 composantes R6) ------
input double         InpW_Align           = 30;                  // poids alignement
input double         InpW_Struct          = 25;                  // poids structure
input double         InpW_Momentum        = 15;                  // poids momentum
input double         InpW_Pullback        = 20;                  // poids retracement
input double         InpW_Exec            = 10;                  // poids execution (Somme = 100)
input double         InpAlignRefATR       = 1.0;                 // reference de normalisation alignement (> 0)
input double         InpADX_RefHigh       = 35;                  // reference ADX haute (> InpADX_TrendMin)
input double         InpSwingRefATR       = 3.0;                 // reference amplitude de swing (> 0)
input double         InpRSI_SlopeRef      = 10;                  // reference de pente RSI (> 0)

//--- Donnees / warm-up (PLAN 5.4) ----------------------------------
input int            InpWarmupMargin      = 10;                  // barres de marge ajoutees au minimum requis par TF

//--- Modele de couts (journalisation seule en v0.2) ----------------
input double         InpSlippageEstPips   = 0.5;                 // slippage estime par cote (>= 0) ; A-R = x2
input double         InpCommissionPerLotPerSide = -1;            // < 0 = INDISPONIBLE (jamais supposee nulle) ; >= 0 = valeur manuelle

//--- Filtres de securite -------------------------------------------
input double         InpMaxSpreadPips     = 1.5;                 // abstention si spread > seuil (pips reels)
input double         InpMaxSlippagePips   = 1.0;                 // deviation max toleree
// Heures de session : "a confirmer" (docs/CONFIGURATION.md) ; AUCUNE regle
// de validation en PLAN 5.1 (le filtre de session est traite au Lot 5).
// Placeholder neutre 0/0 : non interprete ni valide au Lot 1.
input int            InpSessionStartHour  = 0;                   // heure serveur (0-23) - placeholder Lot 5 (a confirmer)
input int            InpSessionEndHour    = 0;                   // heure serveur (0-23) - placeholder Lot 5 (a confirmer)
input int            InpServerGmtOffsetHours = 0;                // correspondance serveur<->UTC (jamais appliquee comme conversion)
input bool           InpServerGmtOffsetVerified = true;          // offset confirme (DST a re-verifier - 5.5)
input bool           InpRequireVerifiedSession  = false;         // v0.2 : false (fenetre serveur brute, statut journalise)
input bool           InpUseNewsFilter     = false;               // active ulterieurement (source CSV)

//--- Gestion des positions -----------------------------------------
input bool           InpUseBreakEven      = true;                // passage au break-even
input double         InpBE_TriggerR       = 1.0;                 // declenchement BE a +1R
input bool           InpUseTrailing       = true;                // trailing stop
input double         InpTrail_ATR_Mult    = 1.0;                 // multiple ATR du trailing
input int            InpMaxRetries        = 3;                   // requotes / price changed

//--- Journalisation & tableau de bord ------------------------------
input bool           InpVerboseLog        = true;                // journal detaille
input bool           InpDashboard         = true;                // tableau de bord graphique

//==================================================================
//  SApexConfig : instantane (snapshot) des parametres.
//  Rempli par CApexConfiguration::Load depuis les 'input' ci-dessus.
//  Les lots suivants liront la configuration via ce snapshot valide
//  (jamais en relisant les 'input' dispersees).
//==================================================================
struct SApexConfig
  {
   //--- General
   string            symbol;
   ulong             magic;
   ENUM_APEX_MODE    mode;
   bool              tradingEnabled;
   long              expectedLeverage;
   //--- Unites de temps
   ENUM_TIMEFRAMES   tfContext, tfTrend, tfEntry;
   //--- Risque
   double            riskPercent, maxDailyLossPercent, maxDrawdownPercent, lotCapManual, riskPercentCap;
   int               maxOpenPositions, maxConsecutiveLosses, maxTradesPerDay;
   bool              enforceTotalRiskBudget;
   //--- Indicateurs
   int               emaFast, emaMid, emaSlow, rsiPeriod, atrPeriod, adxPeriod;
   //--- Structure
   double            adxTrendMin, adxRangeMax, rangeChannelATR, rangeContainment;
   int               structLookbackBars;
   //--- Volatilite
   int               volATRMAPeriod;
   double            volFaibleMax, volNormaleMax, volExtremeMin;
   //--- Sorties
   int               pullbackAnchorEMA;
   double            slATRMult, tpRR, minRR;
   int               scoreMin;
   //--- Signal
   double            pullbackTolATR;
   int               structFractalDepth;
   double            rejMinRangeATR, rejBodyMinRatio, rejWickMinRatio, rsiPullbackMax, rsiPullbackMin;
   //--- Scoring
   double            wAlign, wStruct, wMomentum, wPullback, wExec;
   double            alignRefATR, adxRefHigh, swingRefATR, rsiSlopeRef;
   //--- Warm-up
   int               warmupMargin;
   //--- Couts
   double            slippageEstPips, commissionPerLotPerSide;
   //--- Filtres
   double            maxSpreadPips, maxSlippagePips;
   int               sessionStartHour, sessionEndHour, serverGmtOffsetHours;
   bool              serverGmtOffsetVerified, requireVerifiedSession, useNewsFilter;
   //--- Positions
   bool              useBreakEven;
   double            beTriggerR;
   bool              useTrailing;
   double            trailATRMult;
   int               maxRetries;
   //--- Journalisation
   bool              verboseLog, dashboard;
  };

//==================================================================
//  CApexConfiguration : Load (snapshot + finitude) + Validate (pur).
//==================================================================
class CApexConfiguration
  {
private:
   //--- controle de finitude d'une valeur numerique
   bool              Finite(const double v, const string name, string &reason) const;

public:
   //--- Load : copie les 'input' dans 'cfg' et controle la finitude de
   //    toutes les valeurs numeriques (PLAN 5.1). true si OK, sinon false
   //    + 'reason' (premier parametre non fini).
   bool              Load(SApexConfig &cfg, string &reason) const;

   //--- CheckFinite : finitude de toutes les valeurs numeriques du
   //    snapshot (MathIsValidNumber ; PLAN 5.1, derniere regle). Appele
   //    par Load ; expose pour test unitaire. true si toutes finies.
   bool              CheckFinite(const SApexConfig &cfg, string &reason) const;

   //--- Validate : coherence du snapshot (PLAN 5.1). FONCTION PURE :
   //    ST_READY si coherent, sinon ST_BLOCKED_CONFIG + 'reason'
   //    (premiere regle violee).
   ENUM_APEX_STATE   Validate(const SApexConfig &cfg, string &reason) const;

   //--- Journalisation d'un apercu des parametres (reproductibilite).
   void              LogSnapshot(const SApexConfig &cfg, CApexLogger &log) const;
  };

//+------------------------------------------------------------------+
//| Controle de finitude d'une valeur                                 |
//+------------------------------------------------------------------+
bool CApexConfiguration::Finite(const double v, const string name, string &reason) const
  {
   if(!MathIsValidNumber(v))
     {
      reason = "parametre numerique non fini : " + name;
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Load : snapshot des 'input' + finitude (MathIsValidNumber)        |
//+------------------------------------------------------------------+
bool CApexConfiguration::Load(SApexConfig &cfg, string &reason) const
  {
   reason = "";
   //--- General
   cfg.symbol                 = InpSymbol;
   cfg.magic                  = InpMagicNumber;
   cfg.mode                   = InpMode;
   cfg.tradingEnabled         = InpTradingEnabled;
   cfg.expectedLeverage       = InpExpectedLeverage;
   //--- Unites de temps
   cfg.tfContext              = InpTF_Context;
   cfg.tfTrend                = InpTF_Trend;
   cfg.tfEntry                = InpTF_Entry;
   //--- Risque
   cfg.riskPercent            = InpRiskPercent;
   cfg.maxDailyLossPercent    = InpMaxDailyLossPercent;
   cfg.maxDrawdownPercent     = InpMaxDrawdownPercent;
   cfg.lotCapManual           = InpLotCapManual;
   cfg.riskPercentCap         = InpRiskPercentCap;
   cfg.maxOpenPositions       = InpMaxOpenPositions;
   cfg.maxConsecutiveLosses   = InpMaxConsecutiveLosses;
   cfg.maxTradesPerDay        = InpMaxTradesPerDay;
   cfg.enforceTotalRiskBudget = InpEnforceTotalRiskBudget;
   //--- Indicateurs
   cfg.emaFast                = InpEMA_Fast;
   cfg.emaMid                 = InpEMA_Mid;
   cfg.emaSlow                = InpEMA_Slow;
   cfg.rsiPeriod              = InpRSI_Period;
   cfg.atrPeriod              = InpATR_Period;
   cfg.adxPeriod              = InpADX_Period;
   //--- Structure
   cfg.adxTrendMin            = InpADX_TrendMin;
   cfg.adxRangeMax            = InpADX_RangeMax;
   cfg.rangeChannelATR        = InpRangeChannelATR;
   cfg.rangeContainment       = InpRangeContainment;
   cfg.structLookbackBars     = InpStruct_LookbackBars;
   //--- Volatilite
   cfg.volATRMAPeriod         = InpVol_ATR_MA_Period;
   cfg.volFaibleMax           = InpVol_FaibleMax;
   cfg.volNormaleMax          = InpVol_NormaleMax;
   cfg.volExtremeMin          = InpVol_ExtremeMin;
   //--- Sorties
   cfg.pullbackAnchorEMA      = InpPullbackAnchorEMA;
   cfg.slATRMult              = InpSL_ATR_Mult;
   cfg.tpRR                   = InpTP_RR;
   cfg.minRR                  = InpMinRR;
   cfg.scoreMin               = InpScoreMin;
   //--- Signal
   cfg.pullbackTolATR         = InpPullbackTolATR;
   cfg.structFractalDepth     = InpStruct_FractalDepth;
   cfg.rejMinRangeATR         = InpRejMinRangeATR;
   cfg.rejBodyMinRatio        = InpRejBodyMinRatio;
   cfg.rejWickMinRatio        = InpRejWickMinRatio;
   cfg.rsiPullbackMax         = InpRSI_PullbackMax;
   cfg.rsiPullbackMin         = InpRSI_PullbackMin;
   //--- Scoring
   cfg.wAlign                 = InpW_Align;
   cfg.wStruct                = InpW_Struct;
   cfg.wMomentum              = InpW_Momentum;
   cfg.wPullback              = InpW_Pullback;
   cfg.wExec                  = InpW_Exec;
   cfg.alignRefATR            = InpAlignRefATR;
   cfg.adxRefHigh             = InpADX_RefHigh;
   cfg.swingRefATR            = InpSwingRefATR;
   cfg.rsiSlopeRef            = InpRSI_SlopeRef;
   //--- Warm-up
   cfg.warmupMargin           = InpWarmupMargin;
   //--- Couts
   cfg.slippageEstPips        = InpSlippageEstPips;
   cfg.commissionPerLotPerSide= InpCommissionPerLotPerSide;
   //--- Filtres
   cfg.maxSpreadPips          = InpMaxSpreadPips;
   cfg.maxSlippagePips        = InpMaxSlippagePips;
   cfg.sessionStartHour       = InpSessionStartHour;
   cfg.sessionEndHour         = InpSessionEndHour;
   cfg.serverGmtOffsetHours   = InpServerGmtOffsetHours;
   cfg.serverGmtOffsetVerified= InpServerGmtOffsetVerified;
   cfg.requireVerifiedSession = InpRequireVerifiedSession;
   cfg.useNewsFilter          = InpUseNewsFilter;
   //--- Positions
   cfg.useBreakEven           = InpUseBreakEven;
   cfg.beTriggerR             = InpBE_TriggerR;
   cfg.useTrailing            = InpUseTrailing;
   cfg.trailATRMult           = InpTrail_ATR_Mult;
   cfg.maxRetries             = InpMaxRetries;
   //--- Journalisation
   cfg.verboseLog             = InpVerboseLog;
   cfg.dashboard              = InpDashboard;

   //--- Finitude de TOUTES les valeurs numeriques (PLAN 5.1, derniere regle)
   return CheckFinite(cfg, reason);
  }

//+------------------------------------------------------------------+
//| CheckFinite : finitude de toutes les valeurs numeriques (snapshot)|
//+------------------------------------------------------------------+
bool CApexConfiguration::CheckFinite(const SApexConfig &cfg, string &reason) const
  {
   reason = "";
   if(!Finite(cfg.riskPercent,            "InpRiskPercent",            reason)) return false;
   if(!Finite(cfg.maxDailyLossPercent,    "InpMaxDailyLossPercent",    reason)) return false;
   if(!Finite(cfg.maxDrawdownPercent,     "InpMaxDrawdownPercent",     reason)) return false;
   if(!Finite(cfg.lotCapManual,           "InpLotCapManual",           reason)) return false;
   if(!Finite(cfg.riskPercentCap,         "InpRiskPercentCap",         reason)) return false;
   if(!Finite(cfg.adxTrendMin,            "InpADX_TrendMin",           reason)) return false;
   if(!Finite(cfg.adxRangeMax,            "InpADX_RangeMax",           reason)) return false;
   if(!Finite(cfg.rangeChannelATR,        "InpRangeChannelATR",        reason)) return false;
   if(!Finite(cfg.rangeContainment,       "InpRangeContainment",       reason)) return false;
   if(!Finite(cfg.volFaibleMax,           "InpVol_FaibleMax",          reason)) return false;
   if(!Finite(cfg.volNormaleMax,          "InpVol_NormaleMax",         reason)) return false;
   if(!Finite(cfg.volExtremeMin,          "InpVol_ExtremeMin",         reason)) return false;
   if(!Finite(cfg.slATRMult,              "InpSL_ATR_Mult",            reason)) return false;
   if(!Finite(cfg.tpRR,                   "InpTP_RR",                  reason)) return false;
   if(!Finite(cfg.minRR,                  "InpMinRR",                  reason)) return false;
   if(!Finite(cfg.pullbackTolATR,         "InpPullbackTolATR",         reason)) return false;
   if(!Finite(cfg.rejMinRangeATR,         "InpRejMinRangeATR",         reason)) return false;
   if(!Finite(cfg.rejBodyMinRatio,        "InpRejBodyMinRatio",        reason)) return false;
   if(!Finite(cfg.rejWickMinRatio,        "InpRejWickMinRatio",        reason)) return false;
   if(!Finite(cfg.rsiPullbackMax,         "InpRSI_PullbackMax",        reason)) return false;
   if(!Finite(cfg.rsiPullbackMin,         "InpRSI_PullbackMin",        reason)) return false;
   if(!Finite(cfg.wAlign,                 "InpW_Align",                reason)) return false;
   if(!Finite(cfg.wStruct,                "InpW_Struct",               reason)) return false;
   if(!Finite(cfg.wMomentum,              "InpW_Momentum",             reason)) return false;
   if(!Finite(cfg.wPullback,              "InpW_Pullback",             reason)) return false;
   if(!Finite(cfg.wExec,                  "InpW_Exec",                 reason)) return false;
   if(!Finite(cfg.alignRefATR,            "InpAlignRefATR",            reason)) return false;
   if(!Finite(cfg.adxRefHigh,             "InpADX_RefHigh",            reason)) return false;
   if(!Finite(cfg.swingRefATR,            "InpSwingRefATR",            reason)) return false;
   if(!Finite(cfg.rsiSlopeRef,            "InpRSI_SlopeRef",           reason)) return false;
   if(!Finite(cfg.slippageEstPips,        "InpSlippageEstPips",        reason)) return false;
   if(!Finite(cfg.commissionPerLotPerSide,"InpCommissionPerLotPerSide",reason)) return false;
   if(!Finite(cfg.maxSpreadPips,          "InpMaxSpreadPips",          reason)) return false;
   if(!Finite(cfg.maxSlippagePips,        "InpMaxSlippagePips",        reason)) return false;
   if(!Finite(cfg.beTriggerR,             "InpBE_TriggerR",            reason)) return false;
   if(!Finite(cfg.trailATRMult,           "InpTrail_ATR_Mult",         reason)) return false;
   return true;
  }

//+------------------------------------------------------------------+
//| Validate : coherence du snapshot (PLAN v0.2 5.1). FONCTION PURE.  |
//|   ST_READY si coherent, sinon ST_BLOCKED_CONFIG + 'reason'        |
//|   decrivant la PREMIERE regle violee.                             |
//+------------------------------------------------------------------+
ENUM_APEX_STATE CApexConfiguration::Validate(const SApexConfig &cfg, string &reason) const
  {
   reason = "";

   //--- Invariant v0.2 : ANALYSE SEULE - 0 ORDRE (strict)
   //    Le mode doit etre exclusivement MODE_ANALYSE_SEULE et le garde-fou
   //    InpTradingEnabled doit etre false. Toute violation => BLOCKED_CONFIG.
   if(cfg.mode != MODE_ANALYSE_SEULE)
     { reason = "InpMode doit etre exclusivement MODE_ANALYSE_SEULE (v0.2 : 0 ordre)"; return ST_BLOCKED_CONFIG; }
   if(cfg.tradingEnabled)
     { reason = "InpTradingEnabled doit etre false (v0.2 : 0 ordre)"; return ST_BLOCKED_CONFIG; }

   //--- Risque : 0 < risk <= cap ; cap > 0 ; maxDaily >= risk
   if(!(cfg.riskPercentCap > 0.0))
     { reason = "InpRiskPercentCap doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.riskPercent > 0.0 && cfg.riskPercent <= cfg.riskPercentCap))
     { reason = "InpRiskPercent doit etre dans ]0, InpRiskPercentCap]"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.maxDailyLossPercent >= cfg.riskPercent))
     { reason = "InpMaxDailyLossPercent doit etre >= InpRiskPercent"; return ST_BLOCKED_CONFIG; }

   //--- ADX : RangeMax < TrendMin ; periode > 0
   if(!(cfg.adxRangeMax < cfg.adxTrendMin))
     { reason = "InpADX_RangeMax doit etre < InpADX_TrendMin"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.adxPeriod > 0))
     { reason = "InpADX_Period doit etre > 0"; return ST_BLOCKED_CONFIG; }

   //--- Volatilite : 0 < Faible < Normale < Extreme ; MA period >= 1
   if(!(cfg.volFaibleMax > 0.0 &&
        cfg.volFaibleMax < cfg.volNormaleMax &&
        cfg.volNormaleMax < cfg.volExtremeMin))
     { reason = "seuils de volatilite incoherents (0 < Faible < Normale < Extreme)"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.volATRMAPeriod >= 1))
     { reason = "InpVol_ATR_MA_Period doit etre >= 1"; return ST_BLOCKED_CONFIG; }

   //--- Periodes : 0 < Fast < Mid < Slow ; ATR > 0 ; RSI > 0
   if(!(cfg.emaFast > 0 && cfg.emaFast < cfg.emaMid && cfg.emaMid < cfg.emaSlow))
     { reason = "periodes EMA incoherentes (0 < Fast < Mid < Slow)"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.atrPeriod > 0))
     { reason = "InpATR_Period doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.rsiPeriod > 0))
     { reason = "InpRSI_Period doit etre > 0"; return ST_BLOCKED_CONFIG; }

   //--- Signal (rejet) : ratios dans ]0,1] ; faisabilite corps+meche <= 1 ; range > 0
   if(!(cfg.rejWickMinRatio > 0.0 && cfg.rejWickMinRatio <= 1.0))
     { reason = "InpRejWickMinRatio doit etre dans ]0, 1]"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.rejBodyMinRatio > 0.0 && cfg.rejBodyMinRatio <= 1.0))
     { reason = "InpRejBodyMinRatio doit etre dans ]0, 1]"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.rejBodyMinRatio + cfg.rejWickMinRatio <= 1.0))
     { reason = "InpRejBodyMinRatio + InpRejWickMinRatio doit etre <= 1 (bougie sinon impossible)"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.rejMinRangeATR > 0.0))
     { reason = "InpRejMinRangeATR doit etre > 0"; return ST_BLOCKED_CONFIG; }

   //--- Signal (autres) : 0 < RSI_PullbackMax < 50 < RSI_PullbackMin < 100 ;
   //    FractalDepth >= 1 ; LookbackBars > 2*FractalDepth ; PullbackTol > 0
   if(!(cfg.rsiPullbackMax > 0.0 && cfg.rsiPullbackMax < 50.0 &&
        cfg.rsiPullbackMin > 50.0 && cfg.rsiPullbackMin < 100.0))
     { reason = "RSI pullback incoherent (0 < Max < 50 < Min < 100)"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.structFractalDepth >= 1))
     { reason = "InpStruct_FractalDepth doit etre >= 1"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.structLookbackBars > 2 * cfg.structFractalDepth))
     { reason = "InpStruct_LookbackBars doit etre > 2 x InpStruct_FractalDepth"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.pullbackTolATR > 0.0))
     { reason = "InpPullbackTolATR doit etre > 0"; return ST_BLOCKED_CONFIG; }

   //--- Sorties / stops : SL>0 ; TP_RR>0 ; MinRR>0 ; TP_RR >= MinRR
   if(!(cfg.slATRMult > 0.0))
     { reason = "InpSL_ATR_Mult doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.tpRR > 0.0))
     { reason = "InpTP_RR doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.minRR > 0.0))
     { reason = "InpMinRR doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.tpRR >= cfg.minRR))
     { reason = "InpTP_RR doit etre >= InpMinRR (gate RR)"; return ST_BLOCKED_CONFIG; }

   //--- Canal range : ChannelATR > 0 ; 0 < Containment <= 1
   if(!(cfg.rangeChannelATR > 0.0))
     { reason = "InpRangeChannelATR doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.rangeContainment > 0.0 && cfg.rangeContainment <= 1.0))
     { reason = "InpRangeContainment doit etre dans ]0, 1]"; return ST_BLOCKED_CONFIG; }

   //--- Filtres & couts : spread > 0 ; slippage >= 0 ; commission finie (Load)
   if(!(cfg.maxSpreadPips > 0.0))
     { reason = "InpMaxSpreadPips doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.slippageEstPips >= 0.0))
     { reason = "InpSlippageEstPips doit etre >= 0"; return ST_BLOCKED_CONFIG; }
   // cfg.commissionPerLotPerSide : < 0 (indisponible) ou >= 0 (manuelle) : les
   // deux sont coherents. Seule la finitude est exigee (verifiee dans Load()).

   //--- Levier attendu
   if(!(cfg.expectedLeverage > 0))
     { reason = "InpExpectedLeverage doit etre > 0"; return ST_BLOCKED_CONFIG; }

   //--- Scoring : chaque poids >= 0 (contribution maximale d'une composante) ;
   //    Somme des poids = 100 (+/- 1e-6) sur 5 composantes ;
   //    references de normalisation strictement positives ; ScoreMin dans [0,100]
   if(!(cfg.wAlign >= 0.0))
     { reason = "InpW_Align doit etre >= 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.wStruct >= 0.0))
     { reason = "InpW_Struct doit etre >= 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.wMomentum >= 0.0))
     { reason = "InpW_Momentum doit etre >= 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.wPullback >= 0.0))
     { reason = "InpW_Pullback doit etre >= 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.wExec >= 0.0))
     { reason = "InpW_Exec doit etre >= 0"; return ST_BLOCKED_CONFIG; }
   double sumW = cfg.wAlign + cfg.wStruct + cfg.wMomentum + cfg.wPullback + cfg.wExec;
   if(MathAbs(sumW - 100.0) > 1e-6)
     { reason = "somme des poids de scoring != 100 (= " + DoubleToString(sumW, 6) + ")"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.alignRefATR > 0.0))
     { reason = "InpAlignRefATR doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.adxRefHigh > cfg.adxTrendMin))
     { reason = "InpADX_RefHigh doit etre > InpADX_TrendMin"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.swingRefATR > 0.0))
     { reason = "InpSwingRefATR doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.rsiSlopeRef > 0.0))
     { reason = "InpRSI_SlopeRef doit etre > 0"; return ST_BLOCKED_CONFIG; }
   if(!(cfg.scoreMin >= 0 && cfg.scoreMin <= 100))
     { reason = "InpScoreMin doit etre dans [0, 100]"; return ST_BLOCKED_CONFIG; }

   //--- Warm-up
   if(!(cfg.warmupMargin >= 0))
     { reason = "InpWarmupMargin doit etre >= 0"; return ST_BLOCKED_CONFIG; }

   return ST_READY;
  }

//+------------------------------------------------------------------+
//| Journalisation d'un apercu des parametres au demarrage            |
//+------------------------------------------------------------------+
void CApexConfiguration::LogSnapshot(const SApexConfig &cfg, CApexLogger &log) const
  {
   log.Info("Config | Symbole=" + cfg.symbol +
            " Magic=" + (string)cfg.magic +
            " Mode="  + EnumToString(cfg.mode) +
            " TradingEnabled=" + (string)cfg.tradingEnabled);
   log.Info("Config | Risque%=" + DoubleToString(cfg.riskPercent, 2) +
            " Cap%=" + DoubleToString(cfg.riskPercentCap, 2) +
            " MaxDaily%=" + DoubleToString(cfg.maxDailyLossPercent, 2) +
            " MaxDD%=" + DoubleToString(cfg.maxDrawdownPercent, 2));
   log.Info("Config | EMA=" + (string)cfg.emaFast + "/" + (string)cfg.emaMid + "/" + (string)cfg.emaSlow +
            " RSI=" + (string)cfg.rsiPeriod + " ATR=" + (string)cfg.atrPeriod + " ADX=" + (string)cfg.adxPeriod);
   log.Info("Config | ADX[Range<=" + DoubleToString(cfg.adxRangeMax, 1) + " Trend>=" + DoubleToString(cfg.adxTrendMin, 1) + "]" +
            " Vol[F<" + DoubleToString(cfg.volFaibleMax, 2) + " N<" + DoubleToString(cfg.volNormaleMax, 2) +
            " X>=" + DoubleToString(cfg.volExtremeMin, 2) + "]");
   log.Info("Config | SL_ATR=" + DoubleToString(cfg.slATRMult, 2) +
            " TP_RR=" + DoubleToString(cfg.tpRR, 2) + " MinRR=" + DoubleToString(cfg.minRR, 2) +
            " ScoreMin=" + (string)cfg.scoreMin);
   log.Info("Config | Poids[Align=" + DoubleToString(cfg.wAlign, 0) + " Struct=" + DoubleToString(cfg.wStruct, 0) +
            " Mom=" + DoubleToString(cfg.wMomentum, 0) + " Pull=" + DoubleToString(cfg.wPullback, 0) +
            " Exec=" + DoubleToString(cfg.wExec, 0) + " Somme=" +
            DoubleToString(cfg.wAlign + cfg.wStruct + cfg.wMomentum + cfg.wPullback + cfg.wExec, 0) + "]");
   log.Info("Config | Commission/lot/cote=" +
            (cfg.commissionPerLotPerSide < 0.0
               ? "INDISPONIBLE(-1)"
               : DoubleToString(cfg.commissionPerLotPerSide, 2)) +
            " SlippageEst=" + DoubleToString(cfg.slippageEstPips, 2) + " pips" +
            " MaxSpread=" + DoubleToString(cfg.maxSpreadPips, 2) + " pips");
   log.Info("Config | Session[" + (string)cfg.sessionStartHour + "h-" + (string)cfg.sessionEndHour +
            "h serveur] offset=" + (string)cfg.serverGmtOffsetHours +
            " verifie=" + (string)cfg.serverGmtOffsetVerified +
            " requireVerified=" + (string)cfg.requireVerifiedSession +
            " (heures a confirmer - Lot 5)");
  }

#endif // APEX_CONFIGURATION_MQH
