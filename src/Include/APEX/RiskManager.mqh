//+------------------------------------------------------------------+
//|                                                  RiskManager.mqh  |
//|       Project APEX v0.2 - Lot 3 : RiskManager (dimensionnement)    |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  Implemente PLAN v0.2 8.0 (preconditions), 8.1 (dimensionnement   |
//|  ancre sur volMin), 8.2 (couts aller-retour, NA si commission     |
//|  indisponible), 8.3 (marge) et la convention de prix 8.4.         |
//|  Seuls calculs MT5 utilises : OrderCalcProfit / OrderCalcMargin    |
//|  (calcul pur, liste blanche). AUCUNE primitive d'execution.        |
//|                                                                   |
//|  L'equite et la marge libre sont INJECTEES par l'appelant :        |
//|  en exploitation, APEX.mq5 transmettra ACCOUNT_EQUITY et           |
//|  ACCOUNT_MARGIN_FREE ; dans les tests, des valeurs FICTIVES.       |
//|  Ce module ne lit aucune propriete du compte et n'expose aucun     |
//|  parametre permettant de remplacer l'equite reelle.                |
//+------------------------------------------------------------------+
#ifndef APEX_RISKMANAGER_MQH
#define APEX_RISKMANAGER_MQH

#include "Types.mqh"
#include "Logger.mqh"
#include "Configuration.mqh"
#include "SpecGuard.mqh"

//==================================================================
//  Codes de refus risque (PLAN v0.2 4).
//  REFUS_INVALID_STOPS_DISTANCE est declare pour completude de la
//  liste du plan, mais il est produit par le controle stopsLevel
//  du 7.5 (rejet du signal, SignalEngine) : Size() ne l'emet pas.
//==================================================================
enum ENUM_APEX_RISK_CODE
  {
   RISK_ACCEPTE                 = 0,  // dimensionnement accepte
   REFUS_RISQUE_MIN_LOT         = 1,  // volMin depasse le budget (jamais force)
   REFUS_RISQUE                 = 2,  // volume / risque final hors regles
   REFUS_MARGE                  = 3,  // marge requise > marge libre
   REFUS_CALC_INVALIDE          = 4,  // precondition ou calcul invalide
   REFUS_INVALID_STOPS_DISTANCE = 5   // 7.5 (SignalEngine) - non emis ici
  };

//--- Source de la commission (PLAN 9, CostSource du 11)
enum ENUM_APEX_COST_SOURCE
  {
   COST_UNAVAILABLE = 0,   // defaut : commission inconnue (jamais supposee nulle)
   COST_MANUAL      = 1,   // InpCommissionPerLotPerSide >= 0
   COST_VERIFIED    = 2    // reserve (commission qualifiee verifiee)
  };

//==================================================================
//  Requete de dimensionnement : snapshot Bid/Ask unique (PLAN 8,
//  7.5) + niveaux du signal. direction : +1 = BUY, -1 = SELL.
//==================================================================
struct RiskRequest
  {
   int               direction;
   double            bid, ask;
   double            sl, tp;
  };

//==================================================================
//  Resultat (PLAN 11 RiskResult) + champs de diagnostic journalises
//  (code, entryFill, lossMin, volCand, pipMoney).
//  riskTotalEst n'a de sens QUE si riskTotalAvailable == true ; sinon
//  il n'est jamais affecte et doit etre rendu "NA" (RiskTotalEstText).
//  Sur refus : lot = 0 et accepte = false (aucun volume force).
//==================================================================
struct RiskResult
  {
   double                lot, riskBudget, riskGross;
   double                commissionEst;
   ENUM_APEX_COST_SOURCE commissionSrc;
   double                slippageEst, riskTotalEst;
   bool                  riskTotalAvailable, flagTotalOverBudget, calcValide;
   double                margeRequise, margeLibre;
   bool                  accepte;
   string                motif;
   //--- diagnostic
   ENUM_APEX_RISK_CODE   code;
   double                entryFill, lossMin, volCand, pipMoney;
  };

//==================================================================
//  Calculateur financier injecte. En exploitation : CApexMt5Calc
//  (OrderCalcProfit / OrderCalcMargin). L'injection permet de tester
//  les retours invalides (false / NaN / Inf) sans compte reel.
//==================================================================
interface IApexCalc
  {
   bool Profit(const ENUM_ORDER_TYPE type, const string symbol, const double volume,
               const double priceOpen, const double priceClose, double &profit);
   bool Margin(const ENUM_ORDER_TYPE type, const string symbol, const double volume,
               const double price, double &margin);
  };

class CApexMt5Calc : public IApexCalc
  {
public:
   bool Profit(const ENUM_ORDER_TYPE type, const string symbol, const double volume,
               const double priceOpen, const double priceClose, double &profit)
     { return OrderCalcProfit(type, symbol, volume, priceOpen, priceClose, profit); }
   bool Margin(const ENUM_ORDER_TYPE type, const string symbol, const double volume,
               const double price, double &margin)
     { return OrderCalcMargin(type, symbol, volume, price, margin); }
  };

//==================================================================
//  CApexRiskManager
//==================================================================
class CApexRiskManager
  {
private:
   static const double EPS;          // tolerance flottante sur volume (PLAN 8.1)

   ENUM_APEX_RISK_CODE Refuse(RiskResult &r, const ENUM_APEX_RISK_CODE code, const string motif) const;

public:
   //--- Nombre de decimales du pas de volume (VolumeDigits du 8.1).
   int               VolumeDigits(const double volStep) const;

   //--- Validation finale MIN/MAX/STEP d'un volume (8.1). true si conforme.
   bool              CheckVolumeGrid(const double V, const double volMin, const double volMax,
                                     const double volStep) const;

   //--- Dimensionnement (PLAN 8.0 -> 8.3). Renseigne 'r' et renvoie r.code.
   ENUM_APEX_RISK_CODE Size(const SApexConfig &cfg, const SymbolSpecs &s, const RiskRequest &req,
                            const double equity, const double marginFree, IApexCalc *calc,
                            RiskResult &r) const;

   //--- Rendu de riskTotalEst : nombre si disponible, sinon "NA" (PLAN 8.2).
   string            RiskTotalEstText(const RiskResult &r) const;

   //--- Journalisation d'un resultat (reproductibilite).
   void              LogResult(const RiskResult &r, CApexLogger &log) const;
  };

const double CApexRiskManager::EPS = 1e-9;

//+------------------------------------------------------------------+
ENUM_APEX_RISK_CODE CApexRiskManager::Refuse(RiskResult &r, const ENUM_APEX_RISK_CODE code,
                                             const string motif) const
  {
   r.code       = code;
   r.motif      = motif;
   r.accepte    = false;
   r.lot        = 0.0;                         // jamais de volume force sur refus
   r.calcValide = (code != REFUS_CALC_INVALIDE);
   return code;
  }

//+------------------------------------------------------------------+
int CApexRiskManager::VolumeDigits(const double volStep) const
  {
   for(int d = 0; d <= 8; d++)
     {
      double x = volStep * MathPow(10.0, d);
      if(MathAbs(x - MathRound(x)) < 1e-8)
         return d;
     }
   return 8;
  }

//+------------------------------------------------------------------+
bool CApexRiskManager::CheckVolumeGrid(const double V, const double volMin, const double volMax,
                                       const double volStep) const
  {
   if(!MathIsValidNumber(V) || !(volStep > 0.0))
      return false;
   if(V < volMin - EPS || V > volMax + EPS)
      return false;
   double rem = MathAbs(MathMod(V - volMin, volStep));
   if(rem > EPS && MathAbs(volStep - rem) > EPS)
      return false;                            // non aligne sur volMin + k*volStep
   return true;
  }

//+------------------------------------------------------------------+
//| Dimensionnement : PLAN v0.2 8.0 -> 8.3                            |
//+------------------------------------------------------------------+
ENUM_APEX_RISK_CODE CApexRiskManager::Size(const SApexConfig &cfg, const SymbolSpecs &s,
                                           const RiskRequest &req, const double equity,
                                           const double marginFree, IApexCalc *calc,
                                           RiskResult &r) const
  {
   ZeroMemory(r);
   r.commissionSrc      = COST_UNAVAILABLE;
   r.riskTotalAvailable = false;
   r.code               = REFUS_CALC_INVALIDE;

   //================ 8.0 Preconditions financieres ================
   //  Toute precondition fausse => REFUS_CALC_INVALIDE + motif,
   //  jamais de montant arbitraire (PLAN 8.0 et principe du 4).
   if(calc == NULL)
      return Refuse(r, REFUS_CALC_INVALIDE, "calculateur financier absent");

   //--- Parametres de risque / couts (regles 5.1 re-appliquees en defense :
   //    le module ne presume pas qu'il recoit un snapshot deja valide).
   if(!MathIsValidNumber(cfg.riskPercentCap) || !(cfg.riskPercentCap > 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "InpRiskPercentCap non fini ou <= 0");
   if(!MathIsValidNumber(cfg.riskPercent) || !(cfg.riskPercent > 0.0) ||
      cfg.riskPercent > cfg.riskPercentCap)
      return Refuse(r, REFUS_CALC_INVALIDE, "InpRiskPercent non fini ou hors ]0, InpRiskPercentCap]");
   if(!MathIsValidNumber(cfg.slippageEstPips) || !(cfg.slippageEstPips >= 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "InpSlippageEstPips non fini ou < 0");
   if(!MathIsValidNumber(cfg.commissionPerLotPerSide))
      return Refuse(r, REFUS_CALC_INVALIDE, "InpCommissionPerLotPerSide non fini");

   //--- Specs du symbole utilisees par le calcul (deja controlees par
   //    SpecGuard ; re-verifiees ici car elles sont des denominateurs).
   if(s.name == "")
      return Refuse(r, REFUS_CALC_INVALIDE, "symbole non renseigne");
   if(!MathIsValidNumber(s.pip) || !(s.pip > 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "pip non fini ou <= 0");
   if(!MathIsValidNumber(s.volMin) || !(s.volMin > 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "volMin non fini ou <= 0");
   if(!MathIsValidNumber(s.volStep) || !(s.volStep > 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "volStep non fini ou <= 0");
   if(!MathIsValidNumber(s.volMax) || !(s.volMax >= s.volMin))
      return Refuse(r, REFUS_CALC_INVALIDE, "volMax non fini ou < volMin");

   //--- Direction
   if(req.direction != 1 && req.direction != -1)
      return Refuse(r, REFUS_CALC_INVALIDE, "direction invalide (attendu +1 ou -1)");

   //--- Equite (injectee) : finie et strictement positive
   if(!MathIsValidNumber(equity) || !(equity > 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "equite non finie ou <= 0 (" + DoubleToString(equity, 2) + ")");

   //--- Snapshot Bid/Ask : finis, > 0, spread >= 0
   if(!MathIsValidNumber(req.bid) || !(req.bid > 0.0) ||
      !MathIsValidNumber(req.ask) || !(req.ask > 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "Bid/Ask non finis ou <= 0");
   double spread = req.ask - req.bid;
   if(!MathIsValidNumber(spread) || !(spread >= 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "spread non fini ou < 0 (Ask < Bid)");

   //--- Prix d'entree cote execution (8.4) : BUY -> Ask, SELL -> Bid
   double entryFill = (req.direction > 0 ? req.ask : req.bid);
   r.entryFill = entryFill;
   ENUM_ORDER_TYPE type = (req.direction > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);

   //--- SL / TP finis, |entry - SL| > 0, et coherents avec le sens
   //    (SL du cote perte, TP du cote gain) : incoherent => refus (4).
   if(!MathIsValidNumber(req.sl) || !MathIsValidNumber(req.tp))
      return Refuse(r, REFUS_CALC_INVALIDE, "SL ou TP non fini");
   double dist = MathAbs(entryFill - req.sl);
   if(!MathIsValidNumber(dist) || !(dist > 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "|entry - SL| non fini ou nul");
   if(req.direction * (entryFill - req.sl) <= 0.0)
      return Refuse(r, REFUS_CALC_INVALIDE, "SL incoherent avec le sens (doit etre du cote perte)");
   if(req.direction * (req.tp - entryFill) <= 0.0)
      return Refuse(r, REFUS_CALC_INVALIDE, "TP incoherent avec le sens (doit etre du cote gain)");

   //--- Marge libre (injectee) : finie et >= 0
   if(!MathIsValidNumber(marginFree) || !(marginFree >= 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "marge libre non finie ou < 0");
   r.margeLibre = marginFree;

   //--- Budget = fraction de l'equite, fini et > 0
   double budget = (cfg.riskPercent / 100.0) * equity;
   if(!MathIsValidNumber(budget) || !(budget > 0.0))
      return Refuse(r, REFUS_CALC_INVALIDE, "budget de risque non fini ou <= 0");
   r.riskBudget = budget;

   //================ 8.1 Dimensionnement ancre sur volMin ================
   double pnlMin = 0.0;
   if(!calc.Profit(type, s.name, s.volMin, entryFill, req.sl, pnlMin) || !MathIsValidNumber(pnlMin))
      return Refuse(r, REFUS_CALC_INVALIDE, "OrderCalcProfit(volMin) en echec ou non fini");
   double lossMin = MathAbs(pnlMin);
   if(!(lossMin > 0.0) || !MathIsValidNumber(lossMin))
      return Refuse(r, REFUS_CALC_INVALIDE, "perte a volMin non finie ou nulle");
   r.lossMin = lossMin;
   if(lossMin > budget)
      return Refuse(r, REFUS_RISQUE_MIN_LOT, "perte a volMin (" + DoubleToString(lossMin, 2) +
                    ") > budget (" + DoubleToString(budget, 2) + ") : volume minimal non force");

   double volCand = budget * s.volMin / lossMin;      // volume theorique au budget
   r.volCand = volCand;
   if(!MathIsValidNumber(volCand))
      return Refuse(r, REFUS_CALC_INVALIDE, "volume theorique non fini");
   if(volCand < s.volMin - EPS)
      return Refuse(r, REFUS_RISQUE_MIN_LOT, "volume theorique < volMin : volume minimal non force");

   //--- alignement ancre sur volMin (arrondi vers le bas)
   double steps = MathFloor((volCand - s.volMin) / s.volStep + EPS);
   double V     = s.volMin + steps * s.volStep;

   //--- borne haute alignee sur la grille (reduction seule)
   double volMaxGrid = s.volMin + MathFloor((s.volMax - s.volMin) / s.volStep + EPS) * s.volStep;
   if(!MathIsValidNumber(volMaxGrid))
      return Refuse(r, REFUS_CALC_INVALIDE, "volMaxGrid non fini");
   if(V > volMaxGrid)
      V = volMaxGrid;

   V = NormalizeDouble(V, VolumeDigits(s.volStep));

   //--- validation finale MIN / MAX / STEP apres normalisation
   if(!CheckVolumeGrid(V, s.volMin, s.volMax, s.volStep))
      return Refuse(r, REFUS_RISQUE, "volume final hors MIN/MAX/STEP (" + DoubleToString(V, 8) + ")");

   //--- recalcul OBLIGATOIRE du risque au volume final
   double pnl = 0.0;
   if(!calc.Profit(type, s.name, V, entryFill, req.sl, pnl) || !MathIsValidNumber(pnl))
      return Refuse(r, REFUS_CALC_INVALIDE, "OrderCalcProfit(volume final) en echec ou non fini");
   double riskGross = MathAbs(pnl);
   r.riskGross = riskGross;
   if(riskGross > budget)
      return Refuse(r, REFUS_RISQUE, "risque recalcule (" + DoubleToString(riskGross, 2) +
                    ") > budget (" + DoubleToString(budget, 2) + ") au volume " + DoubleToString(V, 2));

   //================ 8.2 Couts aller-retour (sans NaN financier) ================
   double pnlPip = 0.0;
   if(!calc.Profit(type, s.name, V, entryFill, entryFill + s.pip, pnlPip) || !MathIsValidNumber(pnlPip))
      return Refuse(r, REFUS_CALC_INVALIDE, "OrderCalcProfit(1 pip) en echec ou non fini");
   double pipMoney = MathAbs(pnlPip);
   r.pipMoney = pipMoney;
   double slippageEst = cfg.slippageEstPips * 2.0 * pipMoney;
   if(!MathIsValidNumber(slippageEst))
      return Refuse(r, REFUS_CALC_INVALIDE, "slippage estime non fini");
   r.slippageEst = slippageEst;

   if(cfg.commissionPerLotPerSide < 0.0)
     {
      //--- commission indisponible : le total N'EST PAS calcule ni affecte
      r.commissionSrc      = COST_UNAVAILABLE;
      r.riskTotalAvailable = false;
     }
   else
     {
      r.commissionSrc  = COST_MANUAL;
      double commissionEst = cfg.commissionPerLotPerSide * V * 2.0;
      double riskTotalEst  = riskGross + commissionEst + slippageEst;
      if(!MathIsValidNumber(commissionEst) || !MathIsValidNumber(riskTotalEst))
         return Refuse(r, REFUS_CALC_INVALIDE, "risque total estime non fini");
      r.commissionEst      = commissionEst;
      r.riskTotalEst       = riskTotalEst;
      r.riskTotalAvailable = true;
     }
   r.flagTotalOverBudget = (r.riskTotalAvailable && r.riskTotalEst > budget);

   //--- InpEnforceTotalRiskBudget (CONFIGURATION.md) : si true, refus quand
   //    riskTotalEst > budget ; sinon flag journalise seulement (v0.2 : false).
   if(cfg.enforceTotalRiskBudget && r.flagTotalOverBudget)
      return Refuse(r, REFUS_RISQUE, "risque total estime (" + DoubleToString(r.riskTotalEst, 2) +
                    ") > budget (" + DoubleToString(budget, 2) + ") avec InpEnforceTotalRiskBudget");

   //================ 8.3 Marge ================
   double marge = 0.0;
   if(!calc.Margin(type, s.name, V, entryFill, marge) || !MathIsValidNumber(marge) || marge < 0.0)
      return Refuse(r, REFUS_CALC_INVALIDE, "OrderCalcMargin en echec, non fini ou < 0");
   r.margeRequise = marge;
   if(marge > marginFree)
      return Refuse(r, REFUS_MARGE, "marge requise (" + DoubleToString(marge, 2) +
                    ") > marge libre (" + DoubleToString(marginFree, 2) + ")");

   //================ Accepte ================
   r.lot        = V;
   r.accepte    = true;
   r.calcValide = true;
   r.code       = RISK_ACCEPTE;
   r.motif      = "";
   return RISK_ACCEPTE;
  }

//+------------------------------------------------------------------+
string CApexRiskManager::RiskTotalEstText(const RiskResult &r) const
  {
   if(!r.riskTotalAvailable || !MathIsValidNumber(r.riskTotalEst))
      return "NA";
   return DoubleToString(r.riskTotalEst, 2);
  }

//+------------------------------------------------------------------+
void CApexRiskManager::LogResult(const RiskResult &r, CApexLogger &log) const
  {
   string src = (r.commissionSrc == COST_MANUAL ? "MANUAL" :
                 (r.commissionSrc == COST_VERIFIED ? "VERIFIED" : "UNAVAILABLE"));
   log.Info("Risk | code=" + IntegerToString((int)r.code) +
            " accepte=" + (r.accepte ? "true" : "false") +
            " lot=" + DoubleToString(r.lot, 2) +
            " budget=" + DoubleToString(r.riskBudget, 2) +
            " riskGross=" + DoubleToString(r.riskGross, 2) +
            " slippageEst=" + DoubleToString(r.slippageEst, 2) +
            " commissionSrc=" + src +
            " commissionEst=" + (r.commissionSrc == COST_UNAVAILABLE ? "NA" : DoubleToString(r.commissionEst, 2)) +
            " riskTotalEst=" + RiskTotalEstText(r) +
            " flagTotalOverBudget=" + (r.flagTotalOverBudget ? "true" : "false") +
            " marge=" + DoubleToString(r.margeRequise, 2) + "/" + DoubleToString(r.margeLibre, 2) +
            (r.motif == "" ? "" : " motif=" + r.motif));
  }

#endif // APEX_RISKMANAGER_MQH
