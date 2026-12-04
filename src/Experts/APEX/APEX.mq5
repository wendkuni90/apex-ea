//+------------------------------------------------------------------+
//|                                                         APEX.mq5  |
//|               Project APEX v0.2 - Lot 1 (configuration & Validate)|
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  Aucune primitive d'execution de trading n'est implementee.       |
//|  OnTick() ne fait rien : ni lecture d'indicateur, ni signal,      |
//|  ni dimensionnement, ni ordre. Le Lot 1 ajoute uniquement le       |
//|  module de configuration et sa validation (BLOCKED_CONFIG). Les    |
//|  modules d'analyse arriveront dans les lots suivants, apres        |
//|  validation explicite.                                            |
//+------------------------------------------------------------------+
#property copyright   "Project APEX"
#property description "APEX v0.2 - Lot 1 : configuration & Validate. Analyse seule, 0 ordre."
// Version du projet : voir APEX_VERSION dans Types.mqh.
// (#property version omis : MQL5 Market exige un majeur >= 1 ; sans objet ici.)

#include "../../Include/APEX/Types.mqh"
#include "../../Include/APEX/Logger.mqh"
#include "../../Include/APEX/Configuration.mqh"

//--- Journalisation & configuration
CApexLogger        g_logger;
CApexConfiguration g_config;
SApexConfig        g_cfg;

//--- Etat global de l'EA (PLAN v0.2 4)
ENUM_APEX_STATE    g_state = ST_READY;

//+------------------------------------------------------------------+
//| Initialisation                                                    |
//+------------------------------------------------------------------+
int OnInit(void)
  {
   g_logger.SetPrefix("APEX");
   g_logger.Info("APEX v" + APEX_VERSION + " - demarrage (Lot 1, configuration & Validate).");
   g_logger.Info("Mode=" + EnumToString(InpMode) + "  TradingEnabled=" + (string)InpTradingEnabled);

   if(InpMode != MODE_ANALYSE_SEULE)
      g_logger.Warn("Lot 1 : seul MODE_ANALYSE_SEULE est prevu ; aucune execution n'existe de toute facon.");
   if(InpTradingEnabled)
      g_logger.Warn("InpTradingEnabled=true sans effet : aucune primitive d'execution n'est implementee.");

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
   g_logger.Info("Configuration validee -> ST_READY. Analyse seule, 0 ordre. Aucune evaluation au Lot 1.");
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Tick : volontairement inerte                                      |
//+------------------------------------------------------------------+
void OnTick(void)
  {
   // Lot 1 : aucun traitement. Aucun ordre, meme simule.
   // (La configuration est validee au demarrage ; aucune evaluation ici.)
  }
//+------------------------------------------------------------------+
//| Arret                                                             |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   g_logger.Info("APEX - arret (reason=" + (string)reason + ").");
  }
//+------------------------------------------------------------------+
