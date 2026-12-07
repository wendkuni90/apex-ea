//+------------------------------------------------------------------+
//|                                                SessionFilter.mqh  |
//|        Project APEX v0.2 - Lot 5 : SessionFilter (journal seul)   |
//|                                                                   |
//|  ANALYSE SEULE - 0 ORDRE. PLAN v0.2 5.5.                          |
//|  Heure de session = horodatage d'OUVERTURE de la bougie courante  |
//|  [0] du TF d'entree (CopyTime(symbol, tfEntry, 0, 1)), et non      |
//|  l'heure d'arrivee du tick. Heure serveur brute, aucune conversion|
//|  par l'offset : sessionBasis = SERVER_RAW dans tous les cas.      |
//|  Fenetre [start, end[ en heures entieres ; start > end : passage  |
//|  de minuit ; start == end : fenetre complete. Aucune erreur ne    |
//|  peut produire SESS_DANS_FENETRE.                                 |
//+------------------------------------------------------------------+
#ifndef APEX_SESSIONFILTER_MQH
#define APEX_SESSIONFILTER_MQH

#include "Types.mqh"
#include "Logger.mqh"
#include "Configuration.mqh"

enum ENUM_APEX_SESSION
  {
   SESS_DANS_FENETRE     = 0,
   SESS_HORS_FENETRE     = 1,
   SESS_NON_VERIFIEE     = 2,
   SESS_HEURES_INVALIDES = 3,
   SESS_HEURE_ILLISIBLE  = 4,
   SESS_NON_INITIALISE   = 5
  };

//==================================================================
//  Etat journalise. hour = -1 et tDecision = 0 si l'heure n'a pas
//  ete lue (journal "NA"). code = libelle du PLAN 4 ou "OK".
//==================================================================
struct SessionState
  {
   ENUM_APEX_SESSION state;
   string            code, motif;
   datetime          barTime, tDecision;
   int               hour, startHour, endHour, offsetHours;
   bool              offsetVerified, requireVerified;
   string            basis;
  };

//==================================================================
//  Horloge injectee (production : CApexMt5SessionClock).
//  Copie en ordre serie : dst[0] = bougie 'start'.
//==================================================================
interface IApexSessionClock
  {
   int  CopyTimes(const string symbol, const ENUM_TIMEFRAMES tf, const int start, const int count, datetime &dst[]);
  };

class CApexMt5SessionClock : public IApexSessionClock
  {
public:
   int  CopyTimes(const string symbol, const ENUM_TIMEFRAMES tf, const int start, const int count, datetime &dst[])
     { ArraySetAsSeries(dst, true); return CopyTime(symbol, tf, start, count, dst); }
  };

//==================================================================
//  CApexSessionFilter
//==================================================================
class CApexSessionFilter
  {
private:
   bool              m_initCalled, m_hoursOk, m_clockOk;
   int               m_start, m_end, m_offset;
   bool              m_verified, m_require;
   ENUM_TIMEFRAMES   m_tf;
   string            m_symbol, m_initReason;
   IApexSessionClock *m_clk;

   bool              ReadDecisionTime(const datetime barTime, datetime &t, int &h, string &motif);
   ENUM_APEX_SESSION Set(SessionState &ss, const ENUM_APEX_SESSION state, const string code,
                         const string motif) const;

protected:
   //--- Conversion de l'heure (production : TimeToStruct). Point de test
   //    des controles f/g ; aucun effet sur le contrat.
   virtual bool      ToStruct(const datetime t, MqlDateTime &dt) const { return TimeToStruct(t, dt); }

public:
                     CApexSessionFilter(void);
   bool              ValidHour(const int x) const { return (x >= 0 && x <= 23); }
   bool              InWindow(const int start, const int end, const int h) const;
   bool              Init(const SApexConfig &cfg, const string symbol, IApexSessionClock *clk, string &reason);
   ENUM_APEX_SESSION Evaluate(const datetime barTime, SessionState &ss);

   string            StateName(const ENUM_APEX_SESSION s) const;
   string            WindowText(const int start, const int end) const;
   string            StateText(const SessionState &ss) const;
   void              LogConfig(CApexLogger &log) const;
   void              LogState(const SessionState &ss, CApexLogger &log) const;
  };

//+------------------------------------------------------------------+
CApexSessionFilter::CApexSessionFilter(void)
  {
   m_initCalled = false;
   m_hoursOk    = false;
   m_clockOk    = false;
   m_start      = -1;
   m_end        = -1;
   m_offset     = 0;
   m_verified   = false;
   m_require    = false;
   m_tf         = PERIOD_CURRENT;
   m_symbol     = "";
   m_initReason = "";
   m_clk        = NULL;
  }

//+------------------------------------------------------------------+
//| Regle pure : false si un argument est invalide (jamais true par   |
//| defaut) ; start == end : complete ; start < end : [start, end[ ;  |
//| start > end : [start, 24[ U [0, end[ (PLAN 5.5).                  |
//+------------------------------------------------------------------+
bool CApexSessionFilter::InWindow(const int start, const int end, const int h) const
  {
   if(!ValidHour(start) || !ValidHour(end) || !ValidHour(h))
      return false;
   if(start == end)
      return true;
   if(start < end)
      return (h >= start && h < end);
   return (h >= start || h < end);
  }

//+------------------------------------------------------------------+
//| Init : m_initCalled = true des l'appel, parametres memorises meme |
//| en cas d'echec ; echec si heures invalides ou horloge/symbole     |
//| absent (toutes les causes dans 'reason'). Offset non controle.    |
//+------------------------------------------------------------------+
bool CApexSessionFilter::Init(const SApexConfig &cfg, const string symbol, IApexSessionClock *clk, string &reason)
  {
   m_initCalled = true;
   m_hoursOk    = false;
   m_clockOk    = false;
   m_start      = cfg.sessionStartHour;
   m_end        = cfg.sessionEndHour;
   m_offset     = cfg.serverGmtOffsetHours;
   m_verified   = cfg.serverGmtOffsetVerified;
   m_require    = cfg.requireVerifiedSession;
   m_tf         = cfg.tfEntry;
   m_symbol     = symbol;
   m_clk        = clk;
   reason       = "";

   m_hoursOk = (ValidHour(m_start) && ValidHour(m_end));
   if(!m_hoursOk)
      reason = "heures de session invalides (start=" + (string)m_start + " end=" + (string)m_end + ", attendu 0-23)";

   bool clkOk = (CheckPointer(clk) != POINTER_INVALID);
   bool symOk = (symbol != "");
   m_clockOk  = (clkOk && symOk);
   if(!clkOk)
      reason += (reason == "" ? "" : " ; ") + "horloge absente";
   if(!symOk)
      reason += (reason == "" ? "" : " ; ") + "symbole vide";

   m_initReason = reason;
   return (m_hoursOk && m_clockOk);
  }

//+------------------------------------------------------------------+
//| Lecture controlee de tDecision (non pure). Ordre a -> g ; le      |
//| premier echec renvoie false + motif, sans modifier t ni h.        |
//+------------------------------------------------------------------+
bool CApexSessionFilter::ReadDecisionTime(const datetime barTime, datetime &t, int &h, string &motif)
  {
   t = 0;
   h = -1;
   motif = "";
   if(!(barTime > 0))
     { motif = "heure de la bougie precedente nulle"; return false; }
   datetime a[];
   int n = m_clk.CopyTimes(m_symbol, m_tf, 0, 1, a);
   if(n != 1)
     { motif = "copie de l'heure courante != 1 (n=" + (string)n + ")"; return false; }
   if(ArraySize(a) != 1)
     { motif = "taille du tableau != 1 (taille=" + (string)ArraySize(a) + ")"; return false; }
   datetime x = a[0];
   if(!(x > 0))
     { motif = "heure courante nulle"; return false; }
   if(!(x > barTime))
     { motif = "heure courante <= heure precedente (bar0=" + (string)(long)x + " bar1=" + (string)(long)barTime + ")"; return false; }
   MqlDateTime dt;
   ZeroMemory(dt);
   if(!ToStruct(x, dt))
     { motif = "conversion de l'heure impossible (TimeToStruct)"; return false; }
   if(!ValidHour(dt.hour))
     { motif = "heure hors [0,23] (h=" + (string)dt.hour + ")"; return false; }
   t = x;
   h = dt.hour;
   return true;
  }

//+------------------------------------------------------------------+
ENUM_APEX_SESSION CApexSessionFilter::Set(SessionState &ss, const ENUM_APEX_SESSION state,
                                          const string code, const string motif) const
  {
   ss.state = state;
   ss.code  = code;
   ss.motif = motif;
   return state;
  }

//+------------------------------------------------------------------+
//| Evaluate (NON pure : lit l'horloge). Tous les champs sont         |
//| reinitialises avant toute branche. Priorite stricte :             |
//| 1 non initialise, 2 heures invalides, 3 horloge/symbole absent,   |
//| 4 heure illisible, 5 offset non verifie exige, 6/7 fenetre.       |
//+------------------------------------------------------------------+
ENUM_APEX_SESSION CApexSessionFilter::Evaluate(const datetime barTime, SessionState &ss)
  {
   ss.state           = SESS_NON_INITIALISE;
   ss.code            = "DATA_INVALIDE";
   ss.motif           = "";
   ss.barTime         = barTime;
   ss.tDecision       = 0;
   ss.hour            = -1;
   ss.startHour       = m_start;
   ss.endHour         = m_end;
   ss.offsetHours     = m_offset;
   ss.offsetVerified  = m_verified;
   ss.requireVerified = m_require;
   ss.basis           = "SERVER_RAW";

   if(!m_initCalled)
      return Set(ss, SESS_NON_INITIALISE, "DATA_INVALIDE", "filtre non initialise");
   if(!m_hoursOk)
      return Set(ss, SESS_HEURES_INVALIDES, "ABST_SESSION",
                 "heures invalides start=" + (string)m_start + " end=" + (string)m_end + " (attendu 0-23)");
   if(!m_clockOk)
      return Set(ss, SESS_HEURE_ILLISIBLE, "DATA_INVALIDE", "horloge ou symbole absent");

   datetime t;
   int      h;
   string   motif;
   if(!ReadDecisionTime(barTime, t, h, motif))
      return Set(ss, SESS_HEURE_ILLISIBLE, "DATA_INVALIDE", motif);
   ss.tDecision = t;
   ss.hour      = h;

   if(m_require && !m_verified)
      return Set(ss, SESS_NON_VERIFIEE, "ABST_SESSION_UNVERIFIED", "offset serveur non verifie (verification exigee)");
   if(InWindow(m_start, m_end, h))
      return Set(ss, SESS_DANS_FENETRE, "OK", "");
   return Set(ss, SESS_HORS_FENETRE, "ABST_SESSION", "hors fenetre");
  }

//+------------------------------------------------------------------+
string CApexSessionFilter::StateName(const ENUM_APEX_SESSION s) const
  {
   switch(s)
     {
      case SESS_DANS_FENETRE:     return "DANS_FENETRE";
      case SESS_HORS_FENETRE:     return "HORS_FENETRE";
      case SESS_NON_VERIFIEE:     return "NON_VERIFIEE";
      case SESS_HEURES_INVALIDES: return "HEURES_INVALIDES";
      case SESS_HEURE_ILLISIBLE:  return "HEURE_ILLISIBLE";
      case SESS_NON_INITIALISE:   return "NON_INITIALISE";
     }
   return "?";
  }

string CApexSessionFilter::WindowText(const int start, const int end) const
  {
   if(ValidHour(start) && ValidHour(end) && start == end)
      return "COMPLETE";
   return "[" + (string)start + "," + (string)end + "[";
  }

string CApexSessionFilter::StateText(const SessionState &ss) const
  {
   string bar1 = (ss.barTime > 0 ? TimeToString(ss.barTime, TIME_DATE | TIME_MINUTES) : "NA");
   string bar0 = (ss.tDecision > 0 ? TimeToString(ss.tDecision, TIME_DATE | TIME_MINUTES) : "NA");
   string hour = (ss.hour >= 0 ? (string)ss.hour : "NA");
   return "Session | bar1=" + bar1 + " bar0=" + bar0 + " h=" + hour +
          " fenetre=" + WindowText(ss.startHour, ss.endHour) +
          " etat=" + StateName(ss.state) + " code=" + ss.code +
          (ss.motif == "" ? "" : " motif=" + ss.motif) +
          " offsetVerified=" + (ss.offsetVerified ? "true" : "false") +
          " sessionBasis=" + ss.basis;
  }

void CApexSessionFilter::LogConfig(CApexLogger &log) const
  {
   log.Info("Session | config fenetre=" + WindowText(m_start, m_end) +
            " offset=" + (m_offset >= 0 ? "+" : "") + (string)m_offset +
            " offsetVerified=" + (m_verified ? "true" : "false") +
            " requireVerified=" + (m_require ? "true" : "false") +
            " sessionBasis=SERVER_RAW base=ouverture bougie [0] " + EnumToString(m_tf) +
            " init=" + (!m_initCalled ? "NON_APPELE" : (m_hoursOk && m_clockOk ? "OK" : "ECHEC (" + m_initReason + ")")));
  }

void CApexSessionFilter::LogState(const SessionState &ss, CApexLogger &log) const
  {
   if(ss.state == SESS_DANS_FENETRE || ss.state == SESS_HORS_FENETRE || ss.state == SESS_NON_VERIFIEE)
      log.Info(StateText(ss));
   else
      log.Warn(StateText(ss));
  }

#endif // APEX_SESSIONFILTER_MQH
