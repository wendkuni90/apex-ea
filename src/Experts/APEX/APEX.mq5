//+------------------------------------------------------------------+
//|                                                         APEX.mq5  |
//|   Project APEX v0.2 - EA complet (Lots 0 a 7), analyse seule      |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  Aucune primitive d'execution de trading n'est implementee.       |
//|  OnInit : configuration (Lot 1), SpecGuard (Lot 2), MarketAnalyzer|
//|  (Lot 4), SessionFilter (Lot 5), SignalEngine (Lot 6), fichiers   |
//|  papier ExecutionEngine (Lot 7). OnTick, a chaque bougie M1 :     |
//|  structure/volatilite, session, signal et scoring, dimensionnement|
//|  des signaux emis (RiskManager, Lot 3), ligne papier CSV,         |
//|  compteurs PerformanceTracker. OnDeinit : bilans, fermetures.     |
//+------------------------------------------------------------------+
#property copyright   "Project APEX"
#property description "APEX v0.2 - Lot 7 : RiskManager + ExecutionEngine papier + PerformanceTracker. Analyse seule, 0 ordre."
// Version du projet : voir APEX_VERSION dans Types.mqh.
// (#property version omis : MQL5 Market exige un majeur >= 1 ; sans objet ici.)

#include "../../Include/APEX/Types.mqh"
#include "../../Include/APEX/Logger.mqh"
#include "../../Include/APEX/Configuration.mqh"
#include "../../Include/APEX/SpecGuard.mqh"
#include "../../Include/APEX/MarketAnalyzer.mqh"
#include "../../Include/APEX/SessionFilter.mqh"
#include "../../Include/APEX/SignalEngine.mqh"
#include "../../Include/APEX/RiskManager.mqh"
#include "../../Include/APEX/ExecutionEngine.mqh"
#include "../../Include/APEX/PerformanceTracker.mqh"

//--- Journalisation, configuration & specs
CApexLogger        g_logger;
CApexConfiguration g_config;
SApexConfig        g_cfg;
CApexSpecGuard     g_specGuard;
SymbolSpecs        g_symSpecs;
AccountSpecs       g_accSpecs;

//--- Analyse de marche (Lot 4)
CApexMt5MarketData  g_marketData;
CApexMarketAnalyzer g_market;

//--- Filtre de session (Lot 5)
CApexMt5SessionClock g_sessionClock;
CApexSessionFilter   g_session;

//--- Signal + scoring (Lot 6) : fournisseur propre, moteur (journal seul)
CApexMt5SignalData g_signalData;
CApexSignalEngine  g_signal;

//--- Lot 7 : dimensionnement + enregistreur papier (0 ordre) + compteurs
CApexMt5Calc            g_calc;
CApexRiskManager        g_risk;
CApexMt5Account         g_account;
CApexMt5PaperFile       g_specsFile;
CApexMt5PaperFile       g_paperFile;
CApexExecutionEngine    g_exec;
CApexPerformanceTracker g_perf;

//--- Etat global de l'EA (PLAN v0.2 4)
ENUM_APEX_STATE    g_state = ST_READY;

//+------------------------------------------------------------------+
//| Initialisation                                                    |
//+------------------------------------------------------------------+
int OnInit(void)
  {
   g_logger.SetPrefix("APEX");
   g_logger.Info("APEX v" + APEX_VERSION + " - demarrage (Lot 7, dimensionnement + papier CSV, 0 ordre).");
   g_logger.Info("Mode=" + EnumToString(InpMode) + "  TradingEnabled=" + (string)InpTradingEnabled);
   // Invariant v0.2 (ANALYSE SEULE - 0 ORDRE) : controle STRICT dans Validate()
   // ci-dessous (InpMode != MODE_ANALYSE_SEULE ou InpTradingEnabled => BLOCKED_CONFIG).

   //--- 1) Snapshot + controle de finitude de toutes les valeurs numeriques (PLAN 5.1)
   string reason = "";
   if(!g_config.Load(g_cfg, reason))
     {
      g_state = ST_BLOCKED_CONFIG;
      g_logger.Error("Configuration non finie -> BLOCKED_CONFIG : " + reason);
      return(INIT_PARAMETERS_INCORRECT);
     }

   //--- 2) Coherence des parametres (PLAN 5.1)
   g_state = g_config.Validate(g_cfg, reason);
   if(g_state == ST_BLOCKED_CONFIG)
     {
      g_logger.Error("Configuration incoherente -> BLOCKED_CONFIG : " + reason);
      return(INIT_PARAMETERS_INCORRECT);
     }

   //--- 3) Config valide : apercu journalise (reproductibilite)
   g_config.LogSnapshot(g_cfg, g_logger);
   g_logger.Info("Configuration validee -> ST_READY.");

   //--- 4) SpecGuard (Lot 2) : resolution + lecture dynamique + coherence
   //    des specs symbole/compte (PLAN 5.2/5.3). Incompatibilite -> BLOCKED_SPECS.
   g_state = g_specGuard.Run(g_cfg, g_symSpecs, g_accSpecs, reason);
   if(g_state == ST_BLOCKED_SPECS)
     {
      g_logger.Error("Specs symbole/compte incoherentes -> BLOCKED_SPECS : " + reason);
      return(INIT_FAILED);
     }
   g_specGuard.LogSpecs(g_symSpecs, g_accSpecs, g_logger);
   g_logger.Info("Specs validees -> ST_READY. Analyse seule, 0 ordre.");

   //--- 5) MarketAnalyzer (Lot 4) : handles du PLAN 6. Echec -> DATA_INVALIDE a chaque bougie.
   if(!g_market.Init(g_cfg, g_symSpecs.name, GetPointer(g_marketData), reason))
      g_logger.Error("MarketAnalyzer : initialisation impossible (" + reason + ") -> DATA_INVALIDE.");
   g_market.LogRequirements(g_logger);

   //--- 6) SessionFilter (Lot 5) : echec -> etat d'erreur a chaque bougie, jamais DANS_FENETRE.
   if(!g_session.Init(g_cfg, g_symSpecs.name, GetPointer(g_sessionClock), reason))
      g_logger.Error("SessionFilter : initialisation impossible (" + reason + ").");
   g_session.LogConfig(g_logger);

   //--- 7) SignalEngine (Lot 6) : echec -> DATA_INVALIDE a chaque bougie ; LogConfig dans tous les cas.
   if(!g_signal.Init(g_cfg, g_symSpecs, GetPointer(g_signalData), reason))
      g_logger.Error("SignalEngine : initialisation impossible (" + reason + ") -> DATA_INVALIDE.");
   g_signal.LogConfig(g_logger);

   //--- 8) Lot 7 : fichiers papier (echec -> dimensionnement maintenu, papier partiel ou absent)
   datetime serverStamp = TimeCurrent();
   if(!g_exec.Init(g_cfg, g_symSpecs, g_accSpecs, g_market, g_signal,
                   GetPointer(g_specsFile), GetPointer(g_paperFile), serverStamp, reason))
      g_logger.Error("ExecutionEngine : fichiers incomplets (" + reason + ") -> dimensionnement maintenu, papier partiel ou absent.");
   g_exec.LogConfig(g_logger);
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Tick : classification a chaque nouvelle bougie M1, journal seul   |
//+------------------------------------------------------------------+
void OnTick(void)
  {
   if(g_state != ST_READY)
      return;
   datetime bar;
   if(!g_market.NewEntryBar(bar))
      return;
   MarketState ms;
   g_market.Classify(ms);
   g_market.LogState(ms, g_logger);
   SessionState ss;
   g_session.Evaluate(bar, ss);
   g_session.LogState(ss, g_logger);
   SignalResult sr;
   g_signal.Run(ms, ss, sr);
   g_signal.LogResult(sr, g_logger);
   //--- Lot 7 : dimensionnement (SIG_EMIS seulement), ligne papier, compteurs
   RiskResult rr;
   PaperMeta  pm;
   g_exec.Process(g_cfg, g_symSpecs, sr, GetPointer(g_account), GetPointer(g_calc), g_risk, rr, pm, g_logger);
   g_exec.RecordPaper(sr, rr, pm, g_signal, g_logger);
   g_perf.OnPaper(sr, rr, pm);
  }
//+------------------------------------------------------------------+
//| Arret                                                             |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   g_signal.LogSummary(g_logger);
   g_signal.Release();
   g_perf.LogSummary(g_logger);
   g_exec.Close(g_logger);
   g_market.Release();
   g_logger.Info("APEX - arret (reason=" + (string)reason + ").");
  }
//+------------------------------------------------------------------+
