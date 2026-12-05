//+------------------------------------------------------------------+
//|                                                         APEX.mq5  |
//|               Project APEX v0.2 - Lot 2 (SpecGuard + Validate)    |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  Aucune primitive d'execution de trading n'est implementee.       |
//|  OnTick() ne fait rien : ni lecture d'indicateur, ni signal,      |
//|  ni dimensionnement, ni ordre. OnInit enchaine : configuration     |
//|  (Lot 1) puis SpecGuard (Lot 2, lecture dynamique + coherence des  |
//|  specs symbole/compte -> BLOCKED_SPECS). Les modules d'analyse     |
//|  arriveront dans les lots suivants, apres validation explicite.   |
//+------------------------------------------------------------------+
#property copyright   "Project APEX"
#property description "APEX v0.2 - Lot 2 : SpecGuard + Validate. Analyse seule, 0 ordre."
// Version du projet : voir APEX_VERSION dans Types.mqh.
// (#property version omis : MQL5 Market exige un majeur >= 1 ; sans objet ici.)

#include "../../Include/APEX/Types.mqh"
#include "../../Include/APEX/Logger.mqh"
#include "../../Include/APEX/Configuration.mqh"
#include "../../Include/APEX/SpecGuard.mqh"

//--- Journalisation, configuration & specs
CApexLogger        g_logger;
CApexConfiguration g_config;
SApexConfig        g_cfg;
CApexSpecGuard     g_specGuard;
SymbolSpecs        g_symSpecs;
AccountSpecs       g_accSpecs;

//--- Etat global de l'EA (PLAN v0.2 4)
ENUM_APEX_STATE    g_state = ST_READY;

//+------------------------------------------------------------------+
//| Initialisation                                                    |
//+------------------------------------------------------------------+
int OnInit(void)
  {
   g_logger.SetPrefix("APEX");
   g_logger.Info("APEX v" + APEX_VERSION + " - demarrage (Lot 2, SpecGuard + Validate).");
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
   g_logger.Info("Specs validees -> ST_READY. Analyse seule, 0 ordre. Aucune evaluation au Lot 2.");
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Tick : volontairement inerte                                      |
//+------------------------------------------------------------------+
void OnTick(void)
  {
   // Lot 2 : aucun traitement. Aucun ordre, meme simule.
   // (Config + specs validees au demarrage ; aucune evaluation ici.)
  }
//+------------------------------------------------------------------+
//| Arret                                                             |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   g_logger.Info("APEX - arret (reason=" + (string)reason + ").");
  }
//+------------------------------------------------------------------+
