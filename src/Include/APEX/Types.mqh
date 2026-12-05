//+------------------------------------------------------------------+
//|                                                        Types.mqh  |
//|               Project APEX v0.2 - types fondamentaux (Lot 0)      |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE. Simples declarations de types, aucune   |
//|  logique, aucune primitive d'execution.                           |
//+------------------------------------------------------------------+
#ifndef APEX_TYPES_MQH
#define APEX_TYPES_MQH

//--- Version du projet (journalisee au demarrage)
#define APEX_VERSION "0.2.0-lot2"

//--- Mode de fonctionnement (cf. CONFIGURATION.md : InpMode)
enum ENUM_APEX_MODE
  {
   MODE_ANALYSE_SEULE = 0,   // analyse seule (defaut) - 0 ordre
   MODE_BACKTEST      = 1,   // rejeu historique (reste 0 ordre en v0.2)
   MODE_DEMO          = 2,   // reserve (v0.8+)
   MODE_REEL          = 3    // reserve (ulterieur)
  };

//--- Etat global de l'EA (cf. PLAN-v0.2 §4 "Etats")
enum ENUM_APEX_STATE
  {
   ST_READY          = 0,    // pret
   ST_BLOCKED_CONFIG = 1,    // configuration incoherente
   ST_BLOCKED_SPECS  = 2,    // specs symbole / compte invalides
   ST_SUSPENDED      = 3     // suspendu
  };

#endif // APEX_TYPES_MQH
