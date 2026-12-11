//+------------------------------------------------------------------+
//|                                           PerformanceTracker.mqh  |
//|        Project APEX v0.2 - Lot 7 : PerformanceTracker (compteurs)  |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  Compteurs des evaluations papier (contrat Lot 7 v5.1, 9) :        |
//|  aucun P&L, aucun taux de reussite, aucun drawdown. Aucune         |
//|  fonction MT5 hors langage.                                       |
//+------------------------------------------------------------------+
#ifndef APEX_PERFORMANCETRACKER_MQH
#define APEX_PERFORMANCETRACKER_MQH

#include "ExecutionEngine.mqh"

#define APEX_RISK_NCODES 6

class CApexPerformanceTracker
  {
private:
   int               m_evals, m_emis, m_acceptes, m_riskTotalNA, m_ecrites, m_echecs;
   int               m_parCode[APEX_SIG_NCODES];
   int               m_stage[3];
   int               m_parRisk[APEX_RISK_NCODES];
   //--- statistiques sur acc seulement, effectif propre (E5)
   int               m_nLot, m_nRiskGross;
   double            m_lotMin, m_lotMax, m_lotSum;
   double            m_rgMin, m_rgMax, m_rgSum;

   string            Stat(const int n, const double mn, const double mx, const double sum) const;

public:
                     CApexPerformanceTracker(void);

   void              OnPaper(const SignalResult &sr, const RiskResult &rr, const PaperMeta &pm);
   string            SummaryText(void) const;
   void              LogSummary(CApexLogger &log) const;

   //--- accesseurs
   int               Evals(void) const { return m_evals; }
   int               Emis(void) const { return m_emis; }
   int               Acceptes(void) const { return m_acceptes; }
   int               RiskTotalNA(void) const { return m_riskTotalNA; }
   int               Ecrites(void) const { return m_ecrites; }
   int               Echecs(void) const { return m_echecs; }
   int               ParCode(const int k) const { return (k >= 0 && k < APEX_SIG_NCODES ? m_parCode[k] : 0); }
   int               Stage(const int k) const { return (k >= 0 && k < 3 ? m_stage[k] : 0); }
   int               ParRisk(const int k) const { return (k >= 0 && k < APEX_RISK_NCODES ? m_parRisk[k] : 0); }
   int               NLot(void) const { return m_nLot; }
   int               NRiskGross(void) const { return m_nRiskGross; }
   double            LotMin(void) const { return m_lotMin; }
   double            LotMax(void) const { return m_lotMax; }
   double            LotSum(void) const { return m_lotSum; }
   double            RiskGrossMin(void) const { return m_rgMin; }
   double            RiskGrossMax(void) const { return m_rgMax; }
   double            RiskGrossSum(void) const { return m_rgSum; }
   //--- invariants du 9
   bool              InvariantsOk(void) const;
  };

//+------------------------------------------------------------------+
CApexPerformanceTracker::CApexPerformanceTracker(void)
  {
   m_evals = 0; m_emis = 0; m_acceptes = 0; m_riskTotalNA = 0; m_ecrites = 0; m_echecs = 0;
   for(int k = 0; k < APEX_SIG_NCODES; k++)
      m_parCode[k] = 0;
   for(int k = 0; k < 3; k++)
      m_stage[k] = 0;
   for(int k = 0; k < APEX_RISK_NCODES; k++)
      m_parRisk[k] = 0;
   m_nLot = 0; m_nRiskGross = 0;
   m_lotMin = 0.0; m_lotMax = 0.0; m_lotSum = 0.0;
   m_rgMin = 0.0; m_rgMax = 0.0; m_rgSum = 0.0;
  }

//+------------------------------------------------------------------+
//| OnPaper : appele apres RecordPaper                                |
//+------------------------------------------------------------------+
void CApexPerformanceTracker::OnPaper(const SignalResult &sr, const RiskResult &rr, const PaperMeta &pm)
  {
   m_evals++;
   int c = (int)sr.code;
   if(c >= 0 && c < APEX_SIG_NCODES)
      m_parCode[c]++;
   if(sr.code == SIG_EMIS)
      m_emis++;
   int st = (int)pm.stage;
   if(st >= 0 && st < 3)
      m_stage[st]++;
   if(pm.stage == STAGE_DIMENSIONNE)
     {
      int rc = (int)rr.code;
      if(rc >= 0 && rc < APEX_RISK_NCODES)
         m_parRisk[rc]++;
     }
   bool acc = (pm.stage == STAGE_DIMENSIONNE && rr.accepte);
   if(acc)
     {
      m_acceptes++;
      if(MathIsValidNumber(rr.lot))
        {
         if(m_nLot == 0) { m_lotMin = rr.lot; m_lotMax = rr.lot; }
         else { m_lotMin = MathMin(m_lotMin, rr.lot); m_lotMax = MathMax(m_lotMax, rr.lot); }
         m_lotSum += rr.lot;
         m_nLot++;
        }
      if(MathIsValidNumber(rr.riskGross))
        {
         if(m_nRiskGross == 0) { m_rgMin = rr.riskGross; m_rgMax = rr.riskGross; }
         else { m_rgMin = MathMin(m_rgMin, rr.riskGross); m_rgMax = MathMax(m_rgMax, rr.riskGross); }
         m_rgSum += rr.riskGross;
         m_nRiskGross++;
        }
      if(!rr.riskTotalAvailable || !MathIsValidNumber(rr.riskTotalEst))
         m_riskTotalNA++;
     }
   if(pm.written)
      m_ecrites++;
   else
      m_echecs++;
  }

//+------------------------------------------------------------------+
bool CApexPerformanceTracker::InvariantsOk(void) const
  {
   int sc = 0;
   for(int k = 0; k < APEX_SIG_NCODES; k++)
      sc += m_parCode[k];
   int sr = 0;
   for(int k = 0; k < APEX_RISK_NCODES; k++)
      sr += m_parRisk[k];
   return (sc == m_evals &&
           m_stage[STAGE_COMPTE_ILLISIBLE] + m_stage[STAGE_DIMENSIONNE] == m_emis &&
           sr == m_stage[STAGE_DIMENSIONNE] &&
           m_ecrites + m_echecs == m_evals);
  }

//--- min/max/moyenne ; NA si effectif propre nul
string CApexPerformanceTracker::Stat(const int n, const double mn, const double mx, const double sum) const
  {
   if(n <= 0)
      return "NA/NA/NA";
   return ApexSigNum(mn) + "/" + ApexSigNum(mx) + "/" + ApexSigNum(sum / n);
  }

//+------------------------------------------------------------------+
string CApexPerformanceTracker::SummaryText(void) const
  {
   string s = "Perf | evals=" + IntegerToString(m_evals) + " emis=" + IntegerToString(m_emis) + " codes=";
   for(int k = 0; k < APEX_SIG_NCODES; k++)
      s += (k == 0 ? "" : ",") + EnumToString((ENUM_APEX_SIGNAL_CODE)k) + ":" + IntegerToString(m_parCode[k]);
   s += " stages=NA:" + IntegerToString(m_stage[STAGE_NON_APPLICABLE]) +
        ",CI:" + IntegerToString(m_stage[STAGE_COMPTE_ILLISIBLE]) +
        ",DIM:" + IntegerToString(m_stage[STAGE_DIMENSIONNE]);
   s += " risque=";
   for(int k = 0; k < APEX_RISK_NCODES; k++)
      s += (k == 0 ? "" : ",") + EnumToString((ENUM_APEX_RISK_CODE)k) + ":" + IntegerToString(m_parRisk[k]);
   s += " acceptes=" + IntegerToString(m_acceptes) +
        " lot=" + Stat(m_nLot, m_lotMin, m_lotMax, m_lotSum) +
        " riskGross=" + Stat(m_nRiskGross, m_rgMin, m_rgMax, m_rgSum) +
        " riskTotalNA=" + IntegerToString(m_riskTotalNA) +
        " csv=" + IntegerToString(m_ecrites) + "/" + IntegerToString(m_echecs);
   return s;
  }

void CApexPerformanceTracker::LogSummary(CApexLogger &log) const
  {
   log.Info(SummaryText());
  }

#endif // APEX_PERFORMANCETRACKER_MQH
