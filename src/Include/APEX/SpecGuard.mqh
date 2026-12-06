//+------------------------------------------------------------------+
//|                                                    SpecGuard.mqh  |
//|            Project APEX v0.2 - Lot 2 : SpecGuard + Validate        |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  Lit DYNAMIQUEMENT les specifications du symbole et du compte      |
//|  depuis MT5 (SymbolInfo* / AccountInfo*), jamais de valeur codee   |
//|  en dur, et verifie leur coherence (PLAN v0.2 5.2/5.3/11).         |
//|  En cas d'incompatibilite -> ST_BLOCKED_SPECS (motif explicite).  |
//|  AUCUNE primitive d'execution : lecture seule des proprietes.      |
//+------------------------------------------------------------------+
#ifndef APEX_SPECGUARD_MQH
#define APEX_SPECGUARD_MQH

#include "Types.mqh"
#include "Logger.mqh"
#include "Configuration.mqh"

//==================================================================
//  Structures de donnees (PLAN v0.2 11).
//  SymbolSpecs : champs du plan + proprietes de trading necessaires
//  aux auto-verifications (tradeMode/execMode/fillingFlags) et au
//  journal. Toutes LUES au runtime (jamais codees en dur).
//==================================================================
struct SymbolSpecs
  {
   string            name;
   int               digits;
   double            point, pip, tickValue, tickSize, contractSize;
   double            volMin, volMax, volStep, volMaxGrid;
   long              stopsLevel, freezeLevel;
   long              tradeMode;      // ENUM_SYMBOL_TRADE_MODE (FULL attendu)
   long              execMode;       // ENUM_SYMBOL_TRADE_EXECUTION
   long              fillingFlags;   // masque SYMBOL_FILLING_MODE
  };

struct AccountSpecs
  {
   string            currency;
   double            equity;
   long              leverage;
   int               marginMode;     // ENUM_ACCOUNT_MARGIN_MODE
  };

//==================================================================
//  CApexSpecGuard : resolution + lecture dynamique + Validate pur.
//==================================================================
class CApexSpecGuard
  {
private:
   static const double EPS;          // tolerance d'alignement du volume

public:
   //--- Grille de volume (PLAN 5.3) : plus grand multiple de volStep,
   //    ancre sur volMin, ne depassant pas volMax. Expose pour test.
   double            VolMaxGrid(const double volMin, const double volMax, const double volStep) const;

   //--- Resolution du symbole (PLAN 5.2). Renseigne 'resolved'.
   //    InpSymbol renseigne -> SymbolSelect ; sinon enumeration des
   //    candidats contenant "EURUSD" (1 -> ok ; 0 ou >1 -> echec).
   bool              ResolveSymbol(const string inpSymbol, string &resolved, string &reason) const;

   //--- Lecture DYNAMIQUE des specs du symbole (SymbolInfo*, overloads
   //    booleens : toute lecture en echec -> false + 'reason').
   bool              ReadSymbolSpecs(const string symbol, SymbolSpecs &s, string &reason) const;

   //--- Lecture DYNAMIQUE des specs du compte (AccountInfo*).
   bool              ReadAccountSpecs(AccountSpecs &a, string &reason) const;

   //--- Validate : coherence des specs lues vs contraintes du plan et
   //    attentes du projet (FONCTION PURE, testable). ST_READY ou
   //    ST_BLOCKED_SPECS + 'reason' (premiere incoherence).
   ENUM_APEX_STATE   Validate(const SApexConfig &cfg, const SymbolSpecs &s,
                              const AccountSpecs &a, string &reason) const;

   //--- Run : resolution -> lecture -> Validate (sequence d'OnInit).
   ENUM_APEX_STATE   Run(const SApexConfig &cfg, SymbolSpecs &s, AccountSpecs &a, string &reason) const;

   //--- Journalisation des specs lues (reproductibilite).
   void              LogSpecs(const SymbolSpecs &s, const AccountSpecs &a, CApexLogger &log) const;
  };

const double CApexSpecGuard::EPS = 1e-9;

//+------------------------------------------------------------------+
//| Grille de volume (PLAN 5.3)                                       |
//+------------------------------------------------------------------+
double CApexSpecGuard::VolMaxGrid(const double volMin, const double volMax, const double volStep) const
  {
   if(!(volStep > 0.0))
      return volMin; // garde-fou : sans pas valide, pas d'alignement
   double steps = MathFloor((volMax - volMin) / volStep + EPS);
   if(steps < 0.0)
      steps = 0.0;
   return volMin + steps * volStep;
  }

//+------------------------------------------------------------------+
//| Resolution du symbole (PLAN 5.2)                                  |
//+------------------------------------------------------------------+
bool CApexSpecGuard::ResolveSymbol(const string inpSymbol, string &resolved, string &reason) const
  {
   reason   = "";
   resolved = "";

   //--- PLAN 5.2 (comportement litteral) : SymbolSelect(..., true) ; echec
   //    => BLOCKED_SPECS. Preuve reproductible (harnais testeur, revue Lot 2) :
   //    en environnement valide (live, testeur en barres/ticks) SymbolSelect
   //    reussit et SymbolInfo* est lisible ; la seule situation d'echec
   //    observee (testeur en "calculs mathematiques") ne charge pas non plus
   //    les specs (SymbolInfo* echoue aussi) : bloquer y est donc correct.
   if(inpSymbol != "")
     {
      if(!SymbolSelect(inpSymbol, true))
        {
         reason = "symbole '" + inpSymbol + "' introuvable / non selectionnable (SymbolSelect a echoue)";
         return false;
        }
      resolved = inpSymbol;
      return true;
     }

   //--- InpSymbol vide : enumeration des candidats contenant "EURUSD"
   int total = SymbolsTotal(false);
   string candidats[];
   int n = 0;
   for(int i = 0; i < total; i++)
     {
      string nm = SymbolName(i, false);
      if(StringFind(nm, "EURUSD") >= 0)
        {
         ArrayResize(candidats, n + 1);
         candidats[n] = nm;
         n++;
        }
     }
   if(n == 0)
     {
      reason = "aucun symbole contenant 'EURUSD' trouve ; renseigner InpSymbol";
      return false;
     }
   if(n > 1)
     {
      reason = "plusieurs candidats 'EURUSD' (" + (string)n + ") ; renseigner InpSymbol explicitement";
      return false;
     }
   if(!SymbolSelect(candidats[0], true))
     {
      reason = "symbole '" + candidats[0] + "' non selectionnable (SymbolSelect a echoue)";
      return false;
     }
   resolved = candidats[0];
   return true;
  }

//+------------------------------------------------------------------+
//| Lecture dynamique des specs du symbole                            |
//+------------------------------------------------------------------+
bool CApexSpecGuard::ReadSymbolSpecs(const string symbol, SymbolSpecs &s, string &reason) const
  {
   reason = "";
   long   li = 0;
   double dv = 0.0;

   s.name = symbol;

   if(!SymbolInfoInteger(symbol, SYMBOL_DIGITS, li))
     { reason = "SYMBOL_DIGITS illisible"; return false; }
   s.digits = (int)li;

   if(!SymbolInfoDouble(symbol, SYMBOL_POINT, dv))
     { reason = "SYMBOL_POINT illisible"; return false; }
   s.point = dv;

   if(!SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE, dv))
     { reason = "SYMBOL_TRADE_TICK_SIZE illisible"; return false; }
   s.tickSize = dv;

   if(!SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE, dv))
     { reason = "SYMBOL_TRADE_TICK_VALUE illisible"; return false; }
   s.tickValue = dv;

   if(!SymbolInfoDouble(symbol, SYMBOL_TRADE_CONTRACT_SIZE, dv))
     { reason = "SYMBOL_TRADE_CONTRACT_SIZE illisible"; return false; }
   s.contractSize = dv;

   if(!SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN, dv))
     { reason = "SYMBOL_VOLUME_MIN illisible"; return false; }
   s.volMin = dv;

   if(!SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX, dv))
     { reason = "SYMBOL_VOLUME_MAX illisible"; return false; }
   s.volMax = dv;

   if(!SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP, dv))
     { reason = "SYMBOL_VOLUME_STEP illisible"; return false; }
   s.volStep = dv;

   if(!SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL, li))
     { reason = "SYMBOL_TRADE_STOPS_LEVEL illisible"; return false; }
   s.stopsLevel = li;

   if(!SymbolInfoInteger(symbol, SYMBOL_TRADE_FREEZE_LEVEL, li))
     { reason = "SYMBOL_TRADE_FREEZE_LEVEL illisible"; return false; }
   s.freezeLevel = li;

   if(!SymbolInfoInteger(symbol, SYMBOL_TRADE_MODE, li))
     { reason = "SYMBOL_TRADE_MODE illisible"; return false; }
   s.tradeMode = li;

   if(!SymbolInfoInteger(symbol, SYMBOL_TRADE_EXEMODE, li))
     { reason = "SYMBOL_TRADE_EXEMODE illisible"; return false; }
   s.execMode = li;

   if(!SymbolInfoInteger(symbol, SYMBOL_FILLING_MODE, li))
     { reason = "SYMBOL_FILLING_MODE illisible"; return false; }
   s.fillingFlags = li;

   //--- Derives (jamais codes en dur : calcules a partir des lectures)
   int pipFactor = (s.digits == 3 || s.digits == 5) ? 10 : 1;
   s.pip        = s.point * pipFactor;
   s.volMaxGrid = VolMaxGrid(s.volMin, s.volMax, s.volStep);
   return true;
  }

//+------------------------------------------------------------------+
//| Lecture dynamique des specs du compte                             |
//+------------------------------------------------------------------+
bool CApexSpecGuard::ReadAccountSpecs(AccountSpecs &a, string &reason) const
  {
   reason = "";
   //--- Les AccountInfo* n'ont pas d'overload booleen : on ne peut pas
   //    presumer qu'une lecture est valide "parce qu'elle renvoie une valeur".
   //    On reinitialise l'erreur, on lit, puis on verifie GetLastError() ; la
   //    coherence des VALEURS (equite finie > 0, levier == attendu, devise non
   //    vide, etc.) est en plus controlee par Validate() AVANT tout usage.
   ResetLastError();
   a.currency   = AccountInfoString(ACCOUNT_CURRENCY);
   a.equity     = AccountInfoDouble(ACCOUNT_EQUITY);
   a.leverage   = AccountInfoInteger(ACCOUNT_LEVERAGE);
   a.marginMode = (int)AccountInfoInteger(ACCOUNT_MARGIN_MODE); // journalise ; non bloquant (PLAN : pas de contrainte)
   int err = GetLastError();
   if(err != 0)
     {
      reason = "lecture des proprietes du compte en echec (GetLastError=" + (string)err + ")";
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Validate : coherence des specs (PLAN 5.3 + attentes projet).     |
//|   FONCTION PURE. ST_READY ou ST_BLOCKED_SPECS + 'reason'.        |
//+------------------------------------------------------------------+
ENUM_APEX_STATE CApexSpecGuard::Validate(const SApexConfig &cfg, const SymbolSpecs &s,
                                         const AccountSpecs &a, string &reason) const
  {
   reason = "";

   //--- Symbole : nom lisible ; si InpSymbol renseigne, correspondance EXACTE
   if(s.name == "")
     { reason = "nom de symbole vide / non resolu"; return ST_BLOCKED_SPECS; }
   if(cfg.symbol != "" && s.name != cfg.symbol)
     { reason = "symbole resolu '" + s.name + "' != InpSymbol '" + cfg.symbol + "'"; return ST_BLOCKED_SPECS; }

   //--- Proprietes de prix : FINIES (MathIsValidNumber, rejette +/-inf et nan)
   //    et strictement positives. (value>0 seul ne rejette PAS +inf.)
   if(!(s.digits > 0))
     { reason = "digits invalide (<= 0)"; return ST_BLOCKED_SPECS; }
   if(!MathIsValidNumber(s.point) || !(s.point > 0.0))
     { reason = "point invalide / indisponible (non fini ou <= 0)"; return ST_BLOCKED_SPECS; }
   if(!MathIsValidNumber(s.pip) || !(s.pip > 0.0))
     { reason = "pip invalide (non fini ou <= 0)"; return ST_BLOCKED_SPECS; }
   if(!MathIsValidNumber(s.tickSize) || !(s.tickSize > 0.0))
     { reason = "tickSize invalide / indisponible (non fini ou <= 0)"; return ST_BLOCKED_SPECS; }
   if(!MathIsValidNumber(s.tickValue) || !(s.tickValue > 0.0))
     { reason = "tickValue invalide / indisponible (non fini ou <= 0)"; return ST_BLOCKED_SPECS; }
   if(!MathIsValidNumber(s.contractSize) || !(s.contractSize > 0.0))
     { reason = "contractSize invalide / indisponible (non fini ou <= 0)"; return ST_BLOCKED_SPECS; }

   //--- Volumes : finis ; volMin>0, volStep>0, volMin<=volMax, volMaxGrid>=volMin
   if(!MathIsValidNumber(s.volMin) || !(s.volMin > 0.0))
     { reason = "volMin invalide (non fini ou <= 0)"; return ST_BLOCKED_SPECS; }
   if(!MathIsValidNumber(s.volStep) || !(s.volStep > 0.0))
     { reason = "volStep invalide (non fini ou <= 0)"; return ST_BLOCKED_SPECS; }
   if(!MathIsValidNumber(s.volMax) || !(s.volMax >= s.volMin))
     { reason = "volMax non fini ou < volMin (grille de volume incoherente)"; return ST_BLOCKED_SPECS; }
   if(!MathIsValidNumber(s.volMaxGrid) || !(s.volMaxGrid >= s.volMin))
     { reason = "volMaxGrid non fini ou < volMin (alignement de volume incoherent)"; return ST_BLOCKED_SPECS; }

   //--- Niveaux stops / freeze : lisibles et >= 0
   if(!(s.stopsLevel >= 0))
     { reason = "stopsLevel invalide (< 0)"; return ST_BLOCKED_SPECS; }
   if(!(s.freezeLevel >= 0))
     { reason = "freezeLevel invalide (< 0)"; return ST_BLOCKED_SPECS; }

   //--- Mode de trading : doit etre FULL (PLAN 5.3)
   if(s.tradeMode != SYMBOL_TRADE_MODE_FULL)
     { reason = "SYMBOL_TRADE_MODE != FULL (valeur=" + (string)s.tradeMode + ")"; return ST_BLOCKED_SPECS; }

   //--- Mode d'execution : valeur connue (REQUEST/INSTANT/MARKET/EXCHANGE)
   if(!(s.execMode >= SYMBOL_TRADE_EXECUTION_REQUEST && s.execMode <= SYMBOL_TRADE_EXECUTION_EXCHANGE))
     { reason = "SYMBOL_TRADE_EXEMODE inconnu / invalide (valeur=" + (string)s.execMode + ")"; return ST_BLOCKED_SPECS; }

   //--- Modes de remplissage : au moins un mode disponible (masque != 0)
   if(s.fillingFlags == 0)
     { reason = "SYMBOL_FILLING_MODE = 0 (aucun mode de remplissage disponible)"; return ST_BLOCKED_SPECS; }

   //--- Levier : lu > 0 et egal a l'attendu (PLAN 5.3)
   if(!(a.leverage > 0))
     { reason = "ACCOUNT_LEVERAGE invalide (<= 0)"; return ST_BLOCKED_SPECS; }
   if(a.leverage != cfg.expectedLeverage)
     { reason = "ACCOUNT_LEVERAGE (" + (string)a.leverage + ") != InpExpectedLeverage (" +
                (string)cfg.expectedLeverage + ")"; return ST_BLOCKED_SPECS; }

   //--- Equite : finie et strictement positive (PLAN 5.3)
   if(!(a.equity > 0.0) || !MathIsValidNumber(a.equity))
     { reason = "ACCOUNT_EQUITY non finie ou <= 0 (= " + DoubleToString(a.equity, 2) + ")"; return ST_BLOCKED_SPECS; }

   //--- Devise du compte lisible
   if(a.currency == "")
     { reason = "ACCOUNT_CURRENCY vide / illisible"; return ST_BLOCKED_SPECS; }

   return ST_READY;
  }

//+------------------------------------------------------------------+
//| Run : resolution -> lecture -> Validate                           |
//+------------------------------------------------------------------+
ENUM_APEX_STATE CApexSpecGuard::Run(const SApexConfig &cfg, SymbolSpecs &s, AccountSpecs &a, string &reason) const
  {
   string resolved = "";
   if(!ResolveSymbol(cfg.symbol, resolved, reason))
      return ST_BLOCKED_SPECS;
   if(!ReadSymbolSpecs(resolved, s, reason))
      return ST_BLOCKED_SPECS;
   if(!ReadAccountSpecs(a, reason))
      return ST_BLOCKED_SPECS;
   return Validate(cfg, s, a, reason);
  }

//+------------------------------------------------------------------+
//| Journalisation des specs lues                                     |
//+------------------------------------------------------------------+
void CApexSpecGuard::LogSpecs(const SymbolSpecs &s, const AccountSpecs &a, CApexLogger &log) const
  {
   log.Info("Specs | Symbole=" + s.name + " digits=" + (string)s.digits +
            " point=" + DoubleToString(s.point, 8) + " pip=" + DoubleToString(s.pip, 8) +
            " tickSize=" + DoubleToString(s.tickSize, 8) + " tickValue=" + DoubleToString(s.tickValue, 5));
   log.Info("Specs | contrat=" + DoubleToString(s.contractSize, 2) +
            " vol[min=" + DoubleToString(s.volMin, 2) + " max=" + DoubleToString(s.volMax, 2) +
            " step=" + DoubleToString(s.volStep, 2) + " maxGrid=" + DoubleToString(s.volMaxGrid, 2) + "]" +
            " stops=" + (string)s.stopsLevel + " freeze=" + (string)s.freezeLevel);
   string fill = "";
   if((s.fillingFlags & SYMBOL_FILLING_FOK) != 0) fill += "FOK ";
   if((s.fillingFlags & SYMBOL_FILLING_IOC) != 0) fill += "IOC ";
   if(fill == "") fill = "(aucun)";
   log.Info("Specs | tradeMode=" + (string)s.tradeMode + " execMode=" + (string)s.execMode +
            " filling=" + (string)s.fillingFlags + " [" + fill + "]");
   log.Info("Specs | Compte devise=" + a.currency + " equite=" + DoubleToString(a.equity, 2) +
            " levier=" + (string)a.leverage + " marginMode=" + (string)a.marginMode);
  }

#endif // APEX_SPECGUARD_MQH
