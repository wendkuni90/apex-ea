//+------------------------------------------------------------------+
//|                                                         APEX.mq5  |
//|               Project APEX v0.2 - Lot 0 (squelette inerte)        |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  Aucune primitive d'execution de trading n'est implementee.       |
//|  OnTick() ne fait rien : ni lecture d'indicateur, ni signal,      |
//|  ni dimensionnement, ni ordre. Les modules d'analyse arriveront   |
//|  dans les lots suivants, apres validation explicite.              |
//+------------------------------------------------------------------+
#property copyright   "Project APEX"
#property description "APEX v0.2 - Lot 0 : squelette inerte. Analyse seule, 0 ordre."
// Version du projet : voir APEX_VERSION dans Types.mqh.
// (#property version omis : MQL5 Market exige un majeur >= 1 ; sans objet ici.)

#include "../../Include/APEX/Types.mqh"
#include "../../Include/APEX/Logger.mqh"

//--- Parametres generaux (cf. CONFIGURATION.md)
input ENUM_APEX_MODE InpMode           = MODE_ANALYSE_SEULE; // mode de fonctionnement
input bool           InpTradingEnabled = false;              // garde-fou (sans effet au Lot 0)

//--- Journalisation
CApexLogger g_logger;

//+------------------------------------------------------------------+
//| Initialisation                                                    |
//+------------------------------------------------------------------+
int OnInit(void)
  {
   g_logger.SetPrefix("APEX");
   g_logger.Info("APEX v" + APEX_VERSION + " - demarrage (Lot 0, squelette inerte).");
   g_logger.Info("Mode=" + EnumToString(InpMode) + "  TradingEnabled=" + (string)InpTradingEnabled);

   if(InpMode != MODE_ANALYSE_SEULE)
      g_logger.Warn("Lot 0 : seul MODE_ANALYSE_SEULE est prevu ; aucune execution n'existe de toute facon.");
   if(InpTradingEnabled)
      g_logger.Warn("InpTradingEnabled=true sans effet : aucune primitive d'execution n'est implementee.");

   g_logger.Info("Analyse seule, 0 ordre. Aucune evaluation au Lot 0.");
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Tick : volontairement inerte                                      |
//+------------------------------------------------------------------+
void OnTick(void)
  {
   // Lot 0 : aucun traitement. Aucun ordre, meme simule.
  }
//+------------------------------------------------------------------+
//| Arret                                                             |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   g_logger.Info("APEX - arret (reason=" + (string)reason + ").");
  }
//+------------------------------------------------------------------+
