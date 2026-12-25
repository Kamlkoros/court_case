class CaseProfile {
  final String caseCode;
  final String caseNo;
  final String caseTitle;
  final String court;
  final String advocate1;
  final String advocate2;
  final String underSection;
  final String scannedStatus;
  final CrimeDetail? crime;
  final List<DiaryEntry> diaries;

  const CaseProfile({
    required this.caseCode,
    required this.caseNo,
    required this.caseTitle,
    required this.court,
    required this.advocate1,
    required this.advocate2,
    required this.underSection,
    required this.scannedStatus,
    required this.crime,
    required this.diaries,
  });
}

class CrimeDetail {
  final String firNo;
  final String lastNextHearing;

  const CrimeDetail({
    required this.firNo,
    required this.lastNextHearing,
  });
}

class DiaryEntry {
  final String serial;
  final String date;
  final String text;

  const DiaryEntry({
    required this.serial,
    required this.date,
    required this.text,
  });
}
