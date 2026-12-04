//+------------------------------------------------------------------+
//|                                                       Logger.mqh  |
//|                 Project APEX v0.2 - journalisation (Lot 0)        |
//|                                                                   |
//|  Ecrit dans le journal "Experts" (Print) et, optionnellement,     |
//|  dans un fichier texte du dossier MQL5/Files. Utilitaire pur :    |
//|  aucune primitive d'execution de trading.                         |
//+------------------------------------------------------------------+
#ifndef APEX_LOGGER_MQH
#define APEX_LOGGER_MQH

#include "Types.mqh"

//+------------------------------------------------------------------+
//| CApexLogger : journalisation simple (console + fichier optionnel) |
//+------------------------------------------------------------------+
class CApexLogger
  {
private:
   string            m_prefix;      // prefixe des lignes de journal
   int               m_handle;      // handle de fichier (INVALID_HANDLE si ferme)
   bool              m_fileOpen;    // etat du fichier

public:
                     CApexLogger(void);
                    ~CApexLogger(void);

   void              SetPrefix(const string prefix);

   void              Info (const string msg);
   void              Warn (const string msg);
   void              Error(const string msg);

   bool              OpenFile(const string filename);
   void              WriteLine(const string line);
   void              CloseFile(void);
  };

//+------------------------------------------------------------------+
CApexLogger::CApexLogger(void)
  {
   m_prefix   = "APEX";
   m_handle   = INVALID_HANDLE;
   m_fileOpen = false;
  }
//+------------------------------------------------------------------+
CApexLogger::~CApexLogger(void)
  {
   CloseFile();
  }
//+------------------------------------------------------------------+
void CApexLogger::SetPrefix(const string prefix)
  {
   m_prefix = prefix;
  }
//+------------------------------------------------------------------+
void CApexLogger::Info(const string msg)
  {
   Print(m_prefix, "|INFO |", msg);
  }
//+------------------------------------------------------------------+
void CApexLogger::Warn(const string msg)
  {
   Print(m_prefix, "|WARN |", msg);
  }
//+------------------------------------------------------------------+
void CApexLogger::Error(const string msg)
  {
   Print(m_prefix, "|ERROR|", msg);
  }
//+------------------------------------------------------------------+
//| Ouvre un fichier texte dans MQL5/Files (ecrasement).              |
//+------------------------------------------------------------------+
bool CApexLogger::OpenFile(const string filename)
  {
   m_handle   = FileOpen(filename, FILE_WRITE | FILE_TXT | FILE_ANSI);
   m_fileOpen = (m_handle != INVALID_HANDLE);
   if(!m_fileOpen)
      Error("Ouverture impossible du fichier : " + filename);
   return m_fileOpen;
  }
//+------------------------------------------------------------------+
void CApexLogger::WriteLine(const string line)
  {
   if(m_fileOpen)
      FileWrite(m_handle, line);
  }
//+------------------------------------------------------------------+
void CApexLogger::CloseFile(void)
  {
   if(m_fileOpen)
     {
      FileClose(m_handle);
      m_handle   = INVALID_HANDLE;
      m_fileOpen = false;
     }
  }
//+------------------------------------------------------------------+

#endif // APEX_LOGGER_MQH
