//+------------------------------------------------------------------+
//|                                              ExecutionEngine.mqh  |
//|   Project APEX v0.2 - Lot 7 : ExecutionEngine (enregistreur papier)|
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE.                                         |
//|  "Execution" designe ici un ENREGISTREUR PAPIER : ce module n'agit |
//|  jamais sur le marche. Deux responsabilites separees (contrat      |
//|  Lot 7 v5.1, 1) :                                                 |
//|   (1) Process : decision A2, lecture du compte A1 (fournisseur     |
//|       injecte), requete A3, delegation au RiskManager (Lot 3) ;    |
//|       independant de tout etat cree par Init ;                     |
//|   (2) fichiers CSV apex_specs / apex_paper (8), via un fournisseur |
//|       de fichier injecte.                                          |
//|  Fonctions MT5 : AccountInfoDouble (CApexMt5Account::Read),        |
//|  FileIsExist/FileOpen/FileWrite/FileClose (CApexMt5PaperFile).     |
//+------------------------------------------------------------------+
#ifndef APEX_EXECUTIONENGINE_MQH
#define APEX_EXECUTIONENGINE_MQH

#include "Types.mqh"
#include "Logger.mqh"
#include "Configuration.mqh"
#include "SpecGuard.mqh"
#include "MarketAnalyzer.mqh"
#include "SessionFilter.mqh"
#include "SignalEngine.mqh"
#include "RiskManager.mqh"

#define APEX_PAPER_NCOLS   59      // colonnes de apex_paper (annexe A)
#define APEX_SPECS_NLINES  104     // en-tete + 103 lignes (annexe B)
#define APEX_NAME_MAXSUFX  999     // suffixes _001 .. _999

//--- Etape du dimensionnement (ce ne sont pas des refus)
enum ENUM_APEX_RISK_STAGE
  {
   STAGE_NON_APPLICABLE   = 0,   // signal non emis : rien a dimensionner
   STAGE_COMPTE_ILLISIBLE = 1,   // signal emis, compte illisible : Size non appele
   STAGE_DIMENSIONNE      = 2    // compte lu et Size appele (accepte ou refuse)
  };

//--- Etat d'un fichier CSV
enum ENUM_APEX_FILE_STATE
  {
   FSTATE_NON_OUVERT = 0,
   FSTATE_OUVERT     = 1,
   FSTATE_DEGRADE    = 2,
   FSTATE_FERME      = 3
  };

//--- Metadonnees d'une evaluation papier
struct PaperMeta
  {
   int                  seq;
   ENUM_APEX_RISK_STAGE stage;
   bool                 accountOk;            // lecture reussie (stage DIMENSIONNE)
   double               equity, marginFree;   // significatifs ssi accountOk
   string               accountMotif;         // ssi COMPTE_ILLISIBLE
   bool                 written;              // ligne ecrite en entier
  };

//==================================================================
//  Fournisseur de compte (A1). Production : CApexMt5Account.
//==================================================================
interface IApexAccount
  {
   bool Read(double &equity, double &marginFree, int &err);
  };

//--- Sans etat : les deux lectures sont toujours tentees ; une seule
//    erreur relevee apres les deux.
class CApexMt5Account : public IApexAccount
  {
public:
   bool Read(double &equity, double &marginFree, int &err)
     {
      ResetLastError();
      equity     = AccountInfoDouble(ACCOUNT_EQUITY);
      marginFree = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      err        = GetLastError();
      return (err == 0);
     }
  };

//==================================================================
//  Fournisseur de fichier (8.3). Production : CApexMt5PaperFile.
//==================================================================
interface IApexPaperFile
  {
   bool Exists(const string name);
   bool Open(const string name);
   uint Write(const string line);
   void Close(void);
   bool IsOpen(void);
  };

//--- Un handle ; aucune autre logique. Bac a sable local seulement.
class CApexMt5PaperFile : public IApexPaperFile
  {
private:
   int               m_h;
public:
                     CApexMt5PaperFile(void) { m_h = INVALID_HANDLE; }
   bool Exists(const string name)
     { return FileIsExist(name); }
   bool Open(const string name)
     {
      if(m_h != INVALID_HANDLE)
         return false;
      m_h = FileOpen(name, FILE_WRITE | FILE_TXT | FILE_ANSI, (short)';', 1252);
      return (m_h != INVALID_HANDLE);
     }
   uint Write(const string line)
     {
      if(m_h == INVALID_HANDLE)
         return 0;
      return FileWrite(m_h, line);
     }
   void Close(void)
     {
      if(m_h != INVALID_HANDLE)
        {
         FileClose(m_h);
         m_h = INVALID_HANDLE;
        }
     }
   bool IsOpen(void)
     { return (m_h != INVALID_HANDLE); }
  };

//==================================================================
//  CApexExecutionEngine
//==================================================================
class CApexExecutionEngine
  {
private:
   int                  m_seq;
   bool                 m_initCalled, m_closeDone;
   IApexPaperFile      *m_specsF, *m_paperF;
   ENUM_APEX_FILE_STATE m_specsState, m_paperState;
   string               m_specsName, m_paperName;
   int                  m_written, m_failed;
   //--- copies pour apex_specs (fixees par Init, lues par SpecsLine)
   SApexConfig          m_cfg;
   SymbolSpecs          m_specs;
   AccountSpecs         m_acc;
   datetime             m_stamp;
   int                  m_bars[7];

   string            Num(const double v) const { return ApexSigNum(v); }
   string            Tf(const bool b) const { return (b ? "true" : "false"); }
   string            Kv(const string section, const string key, const string value) const
     { return section + ";" + key + ";" + value; }
   string            FileStateText(const ENUM_APEX_FILE_STATE s) const;
   string            StructStateText(const ENUM_APEX_STRUCT_STATE s) const;
   string            ConfigLine(const int k) const;
   bool              WriteChecked(IApexPaperFile *f, const string line, uint &ret, uint &expected) const;

public:
                     CApexExecutionEngine(void);

   bool              Init(const SApexConfig &cfg, const SymbolSpecs &specs, const AccountSpecs &acc,
                          const CApexMarketAnalyzer &ma, const CApexSignalEngine &se,
                          IApexPaperFile *specsFile, IApexPaperFile *paperFile,
                          const datetime serverStamp, string &reason);
   void              BuildRequest(const SignalResult &sr, RiskRequest &req) const;
   ENUM_APEX_RISK_STAGE Process(const SApexConfig &cfg, const SymbolSpecs &specs,
                                const SignalResult &sr, IApexAccount *account, IApexCalc *calc,
                                const CApexRiskManager &risk, RiskResult &rr, PaperMeta &pm, CApexLogger &log);
   string            HeaderLine(void) const;
   string            PaperLine(const SignalResult &sr, const RiskResult &rr, const PaperMeta &pm,
                               const CApexSignalEngine &se) const;
   string            SpecsLine(const int i) const;
   bool              RecordPaper(const SignalResult &sr, const RiskResult &rr, PaperMeta &pm,
                                 const CApexSignalEngine &se, CApexLogger &log);
   string            StageText(const ENUM_APEX_RISK_STAGE s) const;
   string            RiskCodeText(const ENUM_APEX_RISK_CODE c) const;
   string            CostSrcText(const ENUM_APEX_COST_SOURCE c) const;
   string            FileStamp(const datetime serverStamp) const;
   string            Clean(const string s) const;
   void              LogConfig(CApexLogger &log) const;
   void              Close(CApexLogger &log);
   ENUM_APEX_FILE_STATE SpecsState(void) const { return m_specsState; }
   ENUM_APEX_FILE_STATE PaperState(void) const { return m_paperState; }
   int               Written(void) const { return m_written; }
   int               Failed(void) const { return m_failed; }
   int               Seq(void) const { return m_seq; }
   string            PaperName(void) const { return m_paperName; }
  };

//+------------------------------------------------------------------+
//| Construction : aucun appel MT5, aucun fichier                     |
//+------------------------------------------------------------------+
CApexExecutionEngine::CApexExecutionEngine(void)
  {
   m_seq        = 0;
   m_initCalled = false;
   m_closeDone  = false;
   m_specsF     = NULL;
   m_paperF     = NULL;
   m_specsState = FSTATE_NON_OUVERT;
   m_paperState = FSTATE_NON_OUVERT;
   m_specsName  = "";
   m_paperName  = "";
   m_written    = 0;
   m_failed     = 0;
   m_stamp      = 0;
   for(int k = 0; k < 7; k++)
      m_bars[k] = 0;
  }

//+------------------------------------------------------------------+
//| Textes                                                            |
//+------------------------------------------------------------------+
string CApexExecutionEngine::StageText(const ENUM_APEX_RISK_STAGE s) const
  {
   switch(s)
     {
      case STAGE_NON_APPLICABLE:   return "NON_APPLICABLE";
      case STAGE_COMPTE_ILLISIBLE: return "COMPTE_ILLISIBLE";
      case STAGE_DIMENSIONNE:      return "DIMENSIONNE";
     }
   return "?";
  }

string CApexExecutionEngine::RiskCodeText(const ENUM_APEX_RISK_CODE c) const
  {
   switch(c)
     {
      case RISK_ACCEPTE:                 return "RISK_ACCEPTE";
      case REFUS_RISQUE_MIN_LOT:         return "REFUS_RISQUE_MIN_LOT";
      case REFUS_RISQUE:                 return "REFUS_RISQUE";
      case REFUS_MARGE:                  return "REFUS_MARGE";
      case REFUS_CALC_INVALIDE:          return "REFUS_CALC_INVALIDE";
      case REFUS_INVALID_STOPS_DISTANCE: return "REFUS_INVALID_STOPS_DISTANCE";
     }
   return "?";
  }

string CApexExecutionEngine::CostSrcText(const ENUM_APEX_COST_SOURCE c) const
  {
   switch(c)
     {
      case COST_UNAVAILABLE: return "UNAVAILABLE";
      case COST_MANUAL:      return "MANUAL";
      case COST_VERIFIED:    return "VERIFIED";
     }
   return "?";
  }

string CApexExecutionEngine::FileStateText(const ENUM_APEX_FILE_STATE s) const
  {
   switch(s)
     {
      case FSTATE_NON_OUVERT: return "NON_OUVERT";
      case FSTATE_OUVERT:     return "OUVERT";
      case FSTATE_DEGRADE:    return "DEGRADE";
      case FSTATE_FERME:      return "FERME";
     }
   return "?";
  }

string CApexExecutionEngine::StructStateText(const ENUM_APEX_STRUCT_STATE s) const
  {
   switch(s)
     {
      case SST_INTACTE: return "INTACTE";
      case SST_MENACEE: return "MENACEE";
      case SST_CASSEE:  return "CASSEE";
      case SST_ABSENTE: return "ABSENTE";
      default:          break;
     }
   return "NA";
  }

//--- "AAAAMMJJ_HHMMSS"
string CApexExecutionEngine::FileStamp(const datetime serverStamp) const
  {
   MqlDateTime t;
   TimeToStruct(serverStamp, t);
   return StringFormat("%04d%02d%02d_%02d%02d%02d", t.year, t.mon, t.day, t.hour, t.min, t.sec);
  }

//--- 8.4 : ';' -> ',' ; CR, LF -> espace ; autre code < 32 ou > 126 -> '?' ;
//    chaine vide -> '-'. Sortie ASCII imprimable.
string CApexExecutionEngine::Clean(const string s) const
  {
   int n = StringLen(s);
   if(n == 0)
      return "-";
   string out = s;
   for(int i = 0; i < n; i++)
     {
      ushort c = StringGetCharacter(s, i);
      ushort r = c;
      if(c == ';')
         r = ',';
      else if(c == 13 || c == 10)
         r = ' ';
      else if(c < 32 || c > 126)
         r = '?';
      if(r != c)
         StringSetCharacter(out, i, r);
     }
   return out;
  }

//+------------------------------------------------------------------+
//| BuildRequest (7.2) : affectations exactes, aucune cotation        |
//+------------------------------------------------------------------+
void CApexExecutionEngine::BuildRequest(const SignalResult &sr, RiskRequest &req) const
  {
   req.direction = sr.direction;
   req.bid       = sr.bid;
   req.ask       = sr.ask;
   req.sl        = sr.sl;
   req.tp        = sr.tp;
  }

//+------------------------------------------------------------------+
//| Process (7.1) : ne depend d'aucun etat cree par Init              |
//+------------------------------------------------------------------+
ENUM_APEX_RISK_STAGE CApexExecutionEngine::Process(const SApexConfig &cfg, const SymbolSpecs &specs,
                                                   const SignalResult &sr, IApexAccount *account,
                                                   IApexCalc *calc, const CApexRiskManager &risk,
                                                   RiskResult &rr, PaperMeta &pm, CApexLogger &log)
  {
   //--- 1) reinitialisation (meme etat initial que Size)
   m_seq++;
   pm.seq          = m_seq;
   pm.stage        = STAGE_NON_APPLICABLE;
   pm.accountOk    = false;
   pm.equity       = 0.0;
   pm.marginFree   = 0.0;
   pm.accountMotif = "";
   pm.written      = false;
   ZeroMemory(rr);
   rr.commissionSrc      = COST_UNAVAILABLE;
   rr.riskTotalAvailable = false;
   rr.code               = REFUS_CALC_INVALIDE;

   //--- 2) signal non emis : aucun appel, aucune ligne de journal
   if(sr.code != SIG_EMIS)
      return pm.stage;

   //--- 3a) compte illisible : Size non appele
   if(account == NULL)
     {
      pm.stage        = STAGE_COMPTE_ILLISIBLE;
      pm.accountMotif = "fournisseur de compte absent";
      log.Warn("Risk | compte illisible : " + pm.accountMotif + " (Size non appele)");
      return pm.stage;
     }
   double eq = 0.0, mf = 0.0;
   int    err = 0;
   bool   ok = account.Read(eq, mf, err);
   if(!ok || err != 0)
     {
      pm.stage        = STAGE_COMPTE_ILLISIBLE;
      pm.accountMotif = "lecture du compte en echec (GetLastError=" + IntegerToString(err) + ")";
      log.Warn("Risk | compte illisible : " + pm.accountMotif + " (Size non appele)");
      return pm.stage;
     }

   //--- 3b/3c) compte lisible : valeurs brutes, aucun filtrage ni remplacement
   pm.accountOk  = true;
   pm.equity     = eq;
   pm.marginFree = mf;
   RiskRequest req;
   BuildRequest(sr, req);
   risk.Size(cfg, specs, req, eq, mf, calc, rr);
   pm.stage = STAGE_DIMENSIONNE;
   risk.LogResult(rr, log);
   return pm.stage;
  }

//+------------------------------------------------------------------+
//| En-tete apex_paper (annexe A, 59 noms)                            |
//+------------------------------------------------------------------+
string CApexExecutionEngine::HeaderLine(void) const
  {
   return "seq;bar;tDecision;session;offsetVerified;sessionBasis;structure;volatility;sigCode;sigMotif;"
          "direction;setupCount;structState;condA;pullbackDist;swingRef;room;condC;rejBodyRatio;rejWickRatio;"
          "condD;rsiCurr;rsiPrev;bid;ask;spreadPips;entry;sl;tp;rrBrut;"
          "stopsOk;freezeLevel;score;scoreAlign;scoreStruct;scoreMom;scorePull;scoreExec;riskStage;equity;"
          "marginFree;riskCode;riskAccepte;riskMotif;lot;riskBudget;riskGross;slippageEst;commissionSrc;commissionEst;"
          "riskTotalAvailable;riskTotalEst;flagTotalOverBudget;margeRequise;margeLibre;lossMin;volCand;pipMoney;entryFill";
  }

//+------------------------------------------------------------------+
//| Ligne apex_paper (annexe A) - pure                                |
//+------------------------------------------------------------------+
string CApexExecutionEngine::PaperLine(const SignalResult &sr, const RiskResult &rr, const PaperMeta &pm,
                                       const CApexSignalEngine &se) const
  {
   bool reached  = (sr.code != SIG_DATA_INVALIDE && sr.code != SIG_DATA_INSUFFISANTE &&
                    sr.code != SIG_ABST_SESSION && sr.code != SIG_ABST_SESSION_UNVERIFIED &&
                    sr.code != SIG_ABST_VOL_EXTREME && sr.code != SIG_ABST_STRUCTURE);
   bool snap     = (sr.rejCalcOk && sr.sync[0] && sr.sync[1] && sr.sync[2] && sr.sync[3] && sr.sync[4] && sr.sync[5]);
   bool sw       = (sr.swingShift >= 0);
   bool roomFini = (sw && MathIsValidNumber(sr.room));
   bool dim      = (pm.stage == STAGE_DIMENSIONNE);
   bool ci       = (pm.stage == STAGE_COMPTE_ILLISIBLE);
   bool acc      = (dim && rr.accepte);
   string NA = "NA";

   //--- 1-12
   string s = IntegerToString(pm.seq);
   s += ";" + (sr.barTime > 0 ? TimeToString(sr.barTime, TIME_DATE | TIME_MINUTES) : NA);
   s += ";" + (sr.tDecision > 0 ? TimeToString(sr.tDecision, TIME_DATE | TIME_MINUTES) : NA);
   s += ";" + (sr.sessionCode == "" ? NA : Clean(sr.sessionCode));
   s += ";" + Tf(sr.offsetVerified);
   s += ";" + (sr.sessionBasis == "" ? NA : Clean(sr.sessionBasis));
   s += ";" + EnumToString(sr.structure);
   s += ";" + EnumToString(sr.volatility);
   s += ";" + Clean(se.CodeText(sr.code));
   s += ";" + Clean(sr.motif);
   s += ";" + (sr.direction > 0 ? "+1" : (sr.direction < 0 ? "-1" : NA));
   s += ";" + (sr.code == SIG_EMIS ? IntegerToString(sr.setupCount) : NA);
   //--- 13-38 (predicats de ResultText)
   s += ";" + (reached ? StructStateText(sr.structState) : NA);
   s += ";" + (reached ? ApexSigBool(sr.condA) : NA);
   s += ";" + (reached ? Num(sr.pullbackDist) : NA);
   s += ";" + (reached && sw ? Num(sr.swingRef) : NA);
   s += ";" + (reached && roomFini ? Num(sr.room) : NA);
   s += ";" + (reached ? ApexSigBool(sr.condC) : NA);
   s += ";" + (reached && sr.rejRatiosOk ? Num(sr.rejBodyRatio) : NA);
   s += ";" + (reached && sr.rejRatiosOk ? Num(sr.rejWickRatio) : NA);
   s += ";" + (reached ? ApexSigBool(sr.condD) : NA);
   s += ";" + (reached ? Num(sr.rsiCurr) : NA);
   s += ";" + (reached ? Num(sr.rsiPrev) : NA);
   s += ";" + (reached || snap ? Num(sr.bid) : NA);
   s += ";" + (reached || snap ? Num(sr.ask) : NA);
   s += ";" + (reached ? Num(sr.spreadPips) : NA);
   s += ";" + (reached ? Num(sr.entry) : NA);
   s += ";" + (reached ? Num(sr.sl) : NA);
   s += ";" + (reached ? Num(sr.tp) : NA);
   s += ";" + (reached ? Num(sr.rrBrut) : NA);
   s += ";" + (reached ? ApexSigBool(sr.stopsOk) : NA);
   s += ";" + (reached ? IntegerToString(sr.freezeLevel) : NA);
   s += ";" + (reached && sr.scoreDisponible ? Num(sr.score) : NA);
   s += ";" + (reached && sr.availAlign ? Num(sr.scoreAlign) : NA);
   s += ";" + (reached && sr.availStruct ? Num(sr.scoreStruct) : NA);
   s += ";" + (reached && sr.availMom ? Num(sr.scoreMom) : NA);
   s += ";" + (reached && sr.availPull ? Num(sr.scorePull) : NA);
   s += ";" + (reached && sr.availExec ? Num(sr.scoreExec) : NA);
   //--- 39-44
   s += ";" + StageText(pm.stage);
   s += ";" + (pm.accountOk ? Num(pm.equity) : NA);
   s += ";" + (pm.accountOk ? Num(pm.marginFree) : NA);
   s += ";" + (ci ? "REFUS_CALC_INVALIDE" : (dim ? RiskCodeText(rr.code) : NA));
   s += ";" + (ci ? "false" : (dim ? Tf(rr.accepte) : NA));
   s += ";" + (ci ? Clean(pm.accountMotif) : (dim ? Clean(rr.motif) : NA));
   //--- 45-59 : NA si non accepte (B4)
   if(!acc)
     {
      for(int k = 45; k <= 59; k++)
         s += ";" + NA;
      return s;
     }
   s += ";" + Num(rr.lot);
   s += ";" + Num(rr.riskBudget);
   s += ";" + Num(rr.riskGross);
   s += ";" + Num(rr.slippageEst);
   s += ";" + CostSrcText(rr.commissionSrc);
   s += ";" + (rr.commissionSrc == COST_UNAVAILABLE ? NA : Num(rr.commissionEst));
   s += ";" + Tf(rr.riskTotalAvailable);
   s += ";" + (rr.riskTotalAvailable ? Num(rr.riskTotalEst) : NA);
   s += ";" + Tf(rr.flagTotalOverBudget);
   s += ";" + Num(rr.margeRequise);
   s += ";" + Num(rr.margeLibre);
   s += ";" + Num(rr.lossMin);
   s += ";" + Num(rr.volCand);
   s += ";" + Num(rr.pipMoney);
   s += ";" + Num(rr.entryFill);
   return s;
  }

//+------------------------------------------------------------------+
//| CONFIG (annexe B) : 71 cles, ordre de SApexConfig                 |
//+------------------------------------------------------------------+
string CApexExecutionEngine::ConfigLine(const int k) const
  {
   string C = "CONFIG";
   switch(k)
     {
      case 0:  return Kv(C, "symbol", Clean(m_cfg.symbol));
      case 1:  return Kv(C, "magic", StringFormat("%I64u", m_cfg.magic));
      case 2:  return Kv(C, "mode", EnumToString(m_cfg.mode));
      case 3:  return Kv(C, "tradingEnabled", Tf(m_cfg.tradingEnabled));
      case 4:  return Kv(C, "expectedLeverage", IntegerToString(m_cfg.expectedLeverage));
      case 5:  return Kv(C, "tfContext", EnumToString(m_cfg.tfContext));
      case 6:  return Kv(C, "tfTrend", EnumToString(m_cfg.tfTrend));
      case 7:  return Kv(C, "tfEntry", EnumToString(m_cfg.tfEntry));
      case 8:  return Kv(C, "riskPercent", Num(m_cfg.riskPercent));
      case 9:  return Kv(C, "maxDailyLossPercent", Num(m_cfg.maxDailyLossPercent));
      case 10: return Kv(C, "maxDrawdownPercent", Num(m_cfg.maxDrawdownPercent));
      case 11: return Kv(C, "lotCapManual", Num(m_cfg.lotCapManual));
      case 12: return Kv(C, "riskPercentCap", Num(m_cfg.riskPercentCap));
      case 13: return Kv(C, "maxOpenPositions", IntegerToString(m_cfg.maxOpenPositions));
      case 14: return Kv(C, "maxConsecutiveLosses", IntegerToString(m_cfg.maxConsecutiveLosses));
      case 15: return Kv(C, "maxTradesPerDay", IntegerToString(m_cfg.maxTradesPerDay));
      case 16: return Kv(C, "enforceTotalRiskBudget", Tf(m_cfg.enforceTotalRiskBudget));
      case 17: return Kv(C, "emaFast", IntegerToString(m_cfg.emaFast));
      case 18: return Kv(C, "emaMid", IntegerToString(m_cfg.emaMid));
      case 19: return Kv(C, "emaSlow", IntegerToString(m_cfg.emaSlow));
      case 20: return Kv(C, "rsiPeriod", IntegerToString(m_cfg.rsiPeriod));
      case 21: return Kv(C, "atrPeriod", IntegerToString(m_cfg.atrPeriod));
      case 22: return Kv(C, "adxPeriod", IntegerToString(m_cfg.adxPeriod));
      case 23: return Kv(C, "adxTrendMin", Num(m_cfg.adxTrendMin));
      case 24: return Kv(C, "adxRangeMax", Num(m_cfg.adxRangeMax));
      case 25: return Kv(C, "rangeChannelATR", Num(m_cfg.rangeChannelATR));
      case 26: return Kv(C, "rangeContainment", Num(m_cfg.rangeContainment));
      case 27: return Kv(C, "structLookbackBars", IntegerToString(m_cfg.structLookbackBars));
      case 28: return Kv(C, "volATRMAPeriod", IntegerToString(m_cfg.volATRMAPeriod));
      case 29: return Kv(C, "volFaibleMax", Num(m_cfg.volFaibleMax));
      case 30: return Kv(C, "volNormaleMax", Num(m_cfg.volNormaleMax));
      case 31: return Kv(C, "volExtremeMin", Num(m_cfg.volExtremeMin));
      case 32: return Kv(C, "pullbackAnchorEMA", IntegerToString(m_cfg.pullbackAnchorEMA));
      case 33: return Kv(C, "slATRMult", Num(m_cfg.slATRMult));
      case 34: return Kv(C, "tpRR", Num(m_cfg.tpRR));
      case 35: return Kv(C, "minRR", Num(m_cfg.minRR));
      case 36: return Kv(C, "scoreMin", IntegerToString(m_cfg.scoreMin));
      case 37: return Kv(C, "pullbackTolATR", Num(m_cfg.pullbackTolATR));
      case 38: return Kv(C, "structFractalDepth", IntegerToString(m_cfg.structFractalDepth));
      case 39: return Kv(C, "rejMinRangeATR", Num(m_cfg.rejMinRangeATR));
      case 40: return Kv(C, "rejBodyMinRatio", Num(m_cfg.rejBodyMinRatio));
      case 41: return Kv(C, "rejWickMinRatio", Num(m_cfg.rejWickMinRatio));
      case 42: return Kv(C, "rsiPullbackMax", Num(m_cfg.rsiPullbackMax));
      case 43: return Kv(C, "rsiPullbackMin", Num(m_cfg.rsiPullbackMin));
      case 44: return Kv(C, "wAlign", Num(m_cfg.wAlign));
      case 45: return Kv(C, "wStruct", Num(m_cfg.wStruct));
      case 46: return Kv(C, "wMomentum", Num(m_cfg.wMomentum));
      case 47: return Kv(C, "wPullback", Num(m_cfg.wPullback));
      case 48: return Kv(C, "wExec", Num(m_cfg.wExec));
      case 49: return Kv(C, "alignRefATR", Num(m_cfg.alignRefATR));
      case 50: return Kv(C, "adxRefHigh", Num(m_cfg.adxRefHigh));
      case 51: return Kv(C, "swingRefATR", Num(m_cfg.swingRefATR));
      case 52: return Kv(C, "rsiSlopeRef", Num(m_cfg.rsiSlopeRef));
      case 53: return Kv(C, "warmupMargin", IntegerToString(m_cfg.warmupMargin));
      case 54: return Kv(C, "slippageEstPips", Num(m_cfg.slippageEstPips));
      case 55: return Kv(C, "commissionPerLotPerSide", Num(m_cfg.commissionPerLotPerSide));
      case 56: return Kv(C, "maxSpreadPips", Num(m_cfg.maxSpreadPips));
      case 57: return Kv(C, "maxSlippagePips", Num(m_cfg.maxSlippagePips));
      case 58: return Kv(C, "sessionStartHour", IntegerToString(m_cfg.sessionStartHour));
      case 59: return Kv(C, "sessionEndHour", IntegerToString(m_cfg.sessionEndHour));
      case 60: return Kv(C, "serverGmtOffsetHours", IntegerToString(m_cfg.serverGmtOffsetHours));
      case 61: return Kv(C, "serverGmtOffsetVerified", Tf(m_cfg.serverGmtOffsetVerified));
      case 62: return Kv(C, "requireVerifiedSession", Tf(m_cfg.requireVerifiedSession));
      case 63: return Kv(C, "useNewsFilter", Tf(m_cfg.useNewsFilter));
      case 64: return Kv(C, "useBreakEven", Tf(m_cfg.useBreakEven));
      case 65: return Kv(C, "beTriggerR", Num(m_cfg.beTriggerR));
      case 66: return Kv(C, "useTrailing", Tf(m_cfg.useTrailing));
      case 67: return Kv(C, "trailATRMult", Num(m_cfg.trailATRMult));
      case 68: return Kv(C, "maxRetries", IntegerToString(m_cfg.maxRetries));
      case 69: return Kv(C, "verboseLog", Tf(m_cfg.verboseLog));
      case 70: return Kv(C, "dashboard", Tf(m_cfg.dashboard));
     }
   return "";
  }

//+------------------------------------------------------------------+
//| Ligne apex_specs i = 0..103 (annexe B) - pure                     |
//+------------------------------------------------------------------+
string CApexExecutionEngine::SpecsLine(const int i) const
  {
   if(i == 0)
      return "section;cle;valeur";
   //--- META (1-5)
   string M = "META";
   switch(i)
     {
      case 1: return Kv(M, "apexVersion", Clean(APEX_VERSION));
      case 2: return Kv(M, "lot", "7");
      case 3: return Kv(M, "serverStamp", TimeToString(m_stamp, TIME_DATE | TIME_SECONDS));
      case 4: return Kv(M, "paperFile", Clean(m_paperName));
      case 5: return Kv(M, "paperColonnes", IntegerToString(APEX_PAPER_NCOLS));
     }
   //--- SYMBOLE (6-21)
   string S = "SYMBOLE";
   switch(i)
     {
      case 6:  return Kv(S, "name", Clean(m_specs.name));
      case 7:  return Kv(S, "digits", IntegerToString(m_specs.digits));
      case 8:  return Kv(S, "point", Num(m_specs.point));
      case 9:  return Kv(S, "pip", Num(m_specs.pip));
      case 10: return Kv(S, "tickValue", Num(m_specs.tickValue));
      case 11: return Kv(S, "tickSize", Num(m_specs.tickSize));
      case 12: return Kv(S, "contractSize", Num(m_specs.contractSize));
      case 13: return Kv(S, "volMin", Num(m_specs.volMin));
      case 14: return Kv(S, "volMax", Num(m_specs.volMax));
      case 15: return Kv(S, "volStep", Num(m_specs.volStep));
      case 16: return Kv(S, "volMaxGrid", Num(m_specs.volMaxGrid));
      case 17: return Kv(S, "stopsLevel", IntegerToString(m_specs.stopsLevel));
      case 18: return Kv(S, "freezeLevel", IntegerToString(m_specs.freezeLevel));
      case 19: return Kv(S, "tradeMode", IntegerToString(m_specs.tradeMode));
      case 20: return Kv(S, "execMode", IntegerToString(m_specs.execMode));
      case 21: return Kv(S, "fillingFlags", IntegerToString(m_specs.fillingFlags));
     }
   //--- COMPTE (22-25) : aucun identifiant de compte
   string A = "COMPTE";
   switch(i)
     {
      case 22: return Kv(A, "currency", Clean(m_acc.currency));
      case 23: return Kv(A, "equityInit", Num(m_acc.equity));
      case 24: return Kv(A, "leverage", IntegerToString(m_acc.leverage));
      case 25: return Kv(A, "marginMode", IntegerToString(m_acc.marginMode));
     }
   //--- CONFIG (26-96)
   if(i >= 26 && i <= 96)
      return ConfigLine(i - 26);
   //--- BARS (97-103)
   string B = "BARS";
   switch(i)
     {
      case 97:  return Kv(B, "marche.ctx", IntegerToString(m_bars[0]));
      case 98:  return Kv(B, "marche.trend", IntegerToString(m_bars[1]));
      case 99:  return Kv(B, "marche.entry", IntegerToString(m_bars[2]));
      case 100: return Kv(B, "marche.channel", IntegerToString(m_bars[3]));
      case 101: return Kv(B, "signal.ctx", IntegerToString(m_bars[4]));
      case 102: return Kv(B, "signal.trend", IntegerToString(m_bars[5]));
      case 103: return Kv(B, "signal.entry", IntegerToString(m_bars[6]));
     }
   return "";
  }

//--- Ecriture controlee : succes ssi retour == StringLen + 2 (8.3)
bool CApexExecutionEngine::WriteChecked(IApexPaperFile *f, const string line, uint &ret, uint &expected) const
  {
   expected = (uint)StringLen(line) + 2;
   ret      = f.Write(line);
   return (ret == expected);
  }

//+------------------------------------------------------------------+
//| Init (8.5) : fichiers seulement                                    |
//+------------------------------------------------------------------+
bool CApexExecutionEngine::Init(const SApexConfig &cfg, const SymbolSpecs &specs, const AccountSpecs &acc,
                                const CApexMarketAnalyzer &ma, const CApexSignalEngine &se,
                                IApexPaperFile *specsFile, IApexPaperFile *paperFile,
                                const datetime serverStamp, string &reason)
  {
   if(m_initCalled)
     {
      reason = "Init deja appele";
      return false;
     }
   m_initCalled = true;
   reason       = "";

   //--- copies pour apex_specs
   m_cfg   = cfg;
   m_specs = specs;
   m_acc   = acc;
   m_stamp = serverStamp;
   ma.BarsRequired(cfg, m_bars[0], m_bars[1], m_bars[2]);
   m_bars[3] = ma.ChannelBarsRequired(cfg);
   se.BarsNeeded(cfg, m_bars[4], m_bars[5], m_bars[6]);

   //--- 1) horodatage
   if(serverStamp <= 0)
     {
      reason = "serverStamp <= 0 : aucun fichier";
      return false;
     }

   //--- 2) fournisseurs absents (E4) : jamais appeles
   m_specsF = specsFile;
   m_paperF = paperFile;
   if(m_specsF == NULL)
      reason += (reason == "" ? "" : " ; ") + "fournisseur specs absent";
   if(m_paperF == NULL)
      reason += (reason == "" ? "" : " ; ") + "fournisseur paper absent";
   if(m_specsF == NULL && m_paperF == NULL)
      return false;

   //--- 3) recherche du nom (8.2) : candidat libre ssi aucun fichier present connu
   string base = FileStamp(serverStamp);
   int    found = -1;
   for(int k = 0; k <= APEX_NAME_MAXSUFX && found < 0; k++)
     {
      string sfx = (k == 0 ? "" : StringFormat("_%03d", k));
      bool   busy = false;
      if(m_specsF != NULL && m_specsF.Exists("apex_specs_" + base + sfx + ".csv"))
         busy = true;
      if(!busy && m_paperF != NULL && m_paperF.Exists("apex_paper_" + base + sfx + ".csv"))
         busy = true;
      if(!busy)
         found = k;
     }
   if(found < 0)
     {
      reason += (reason == "" ? "" : " ; ") + "aucun nom libre";
      return false;
     }
   string sfxFound = (found == 0 ? "" : StringFormat("_%03d", found));
   if(m_specsF != NULL)
      m_specsName = "apex_specs_" + base + sfxFound + ".csv";
   if(m_paperF != NULL)
      m_paperName = "apex_paper_" + base + sfxFound + ".csv";

   //--- 4) apex_specs : 104 lignes controlees, puis fermeture
   uint ret = 0, expected = 0;
   if(m_specsF != NULL)
     {
      if(!m_specsF.Open(m_specsName))
        {
         m_specsState = FSTATE_NON_OUVERT;
         reason += (reason == "" ? "" : " ; ") + "ouverture specs en echec";
        }
      else
        {
         m_specsState = FSTATE_OUVERT;
         for(int i = 0; i < APEX_SPECS_NLINES; i++)
           {
            if(!WriteChecked(m_specsF, SpecsLine(i), ret, expected))
              {
               m_specsF.Close();
               m_specsState = FSTATE_DEGRADE;
               reason += (reason == "" ? "" : " ; ") + "ecriture specs en echec ligne " + IntegerToString(i) +
                         " (octets=" + IntegerToString(ret) + "/" + IntegerToString(expected) + ")";
               break;
              }
           }
         if(m_specsState == FSTATE_OUVERT)
           {
            m_specsF.Close();
            m_specsState = FSTATE_FERME;
           }
        }
     }

   //--- 5) apex_paper : en-tete, puis OUVERT (independant de specs)
   if(m_paperF != NULL)
     {
      if(!m_paperF.Open(m_paperName))
        {
         m_paperState = FSTATE_NON_OUVERT;
         reason += (reason == "" ? "" : " ; ") + "ouverture paper en echec";
        }
      else if(!WriteChecked(m_paperF, HeaderLine(), ret, expected))
        {
         m_paperF.Close();
         m_paperState = FSTATE_DEGRADE;
         reason += (reason == "" ? "" : " ; ") + "en-tete paper en echec (octets=" + IntegerToString(ret) +
                   "/" + IntegerToString(expected) + ")";
        }
      else
         m_paperState = FSTATE_OUVERT;
     }

   //--- 6)
   return (m_specsState == FSTATE_FERME && m_paperState == FSTATE_OUVERT);
  }

//+------------------------------------------------------------------+
//| RecordPaper (8.5) : 1 ligne ou 1 echec compte                     |
//+------------------------------------------------------------------+
bool CApexExecutionEngine::RecordPaper(const SignalResult &sr, const RiskResult &rr, PaperMeta &pm,
                                       const CApexSignalEngine &se, CApexLogger &log)
  {
   pm.written = false;
   if(m_paperState != FSTATE_OUVERT || m_paperF == NULL)
     {
      m_failed++;
      return false;
     }
   uint ret = 0, expected = 0;
   if(WriteChecked(m_paperF, PaperLine(sr, rr, pm, se), ret, expected))
     {
      pm.written = true;
      m_written++;
      return true;
     }
   m_failed++;
   m_paperF.Close();
   m_paperState = FSTATE_DEGRADE;
   log.Error("Paper | ecriture " + (ret == 0 ? "en echec" : "partielle") + " seq=" + IntegerToString(pm.seq) +
             " octets=" + IntegerToString(ret) + "/" + IntegerToString(expected) +
             " -> fichier ferme, lignes suivantes non ecrites");
   return false;
  }

//+------------------------------------------------------------------+
//| Configuration des fichiers (journal)                              |
//+------------------------------------------------------------------+
void CApexExecutionEngine::LogConfig(CApexLogger &log) const
  {
   log.Info("ExecutionEngine | papier (0 ordre) paper=" + (m_paperName == "" ? "aucun" : m_paperName) +
            " etat=" + FileStateText(m_paperState) +
            " specs=" + (m_specsName == "" ? "aucun" : m_specsName) +
            " etat=" + FileStateText(m_specsState) +
            " colonnes=" + IntegerToString(APEX_PAPER_NCOLS) + " lignesSpecs=" + IntegerToString(APEX_SPECS_NLINES) +
            " codePage=1252 | precondition : une seule instance par bac a sable");
  }

//+------------------------------------------------------------------+
//| Close (8.5, E1) : fonde sur l'etat reel ; idempotent              |
//+------------------------------------------------------------------+
void CApexExecutionEngine::Close(CApexLogger &log)
  {
   if(m_closeDone)
      return;
   m_closeDone = true;
   log.Info("Paper | bilan ecrites=" + IntegerToString(m_written) + " echecs=" + IntegerToString(m_failed) +
            " fichier=" + (m_paperName == "" ? "aucun" : m_paperName) +
            " etat=" + FileStateText(m_paperState) + " specs=" + FileStateText(m_specsState));
   if(m_paperState == FSTATE_OUVERT && m_paperF != NULL)
     {
      m_paperF.Close();
      m_paperState = FSTATE_FERME;
     }
   if(m_specsState == FSTATE_OUVERT && m_specsF != NULL)
     {
      m_specsF.Close();
      m_specsState = FSTATE_FERME;
     }
  }

#endif // APEX_EXECUTIONENGINE_MQH
