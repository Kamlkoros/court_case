import 'package:court_case/services/court_case_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sampleHtml = r'''
<div class="row">
            <div class="col col-md-12">
            <div class="table-responsive">
                <table class="table table-bordered">
                    <thead class="bg-primary text-white">
                        <tr>
                            <th colspan="4">Case Detail</th>
                        </tr>
                    </thead>
                    <tbody>
                        <tr>
                            <th>Case No</th>
                            <td>
                                PPC 46/2023, The State V/S Zulfiqar &amp; others <br>
                                <small class="text-muted">4602023000335770</small>
                                <br>

                                                                    <span class="badge bg-secondary">
                                        <i class="fa fa-clock"></i> Not Scanned
                                    </span>
                                                            </td>

                            <th>Court</th>
                            <td>Consumer Protection Court/CJJM,Tando Muhammad Khan</td>
                        </tr>
                        <tr>
                            <th>Advocate 1</th>
                            <td>ADPP(ADVO-003-SBC-LRK)</td>
                            <th>Advocate 2</th>
                            <td></td>
                        </tr>
                        <tr>
                            <th>Under Section</th>
                            <td colspan="4">PPC-420,PPC-489-F</td>
                        </tr>
                                            </tbody>
                </table>
            </div>
        </div>
                    <div class="col col-md-12">
                <div class="table-responsive">
                    <table class="table table-bordered">
                        <thead class="bg-success text-white">
                            <tr>
                                <th colspan="4">Crime Detail</th>
                            </tr>
                        </thead>
                        <tbody>
                            <tr>
                                <th>Fir No</th>
                                <td>166/2022, Tando Muhammad Khan City</td>
                                <th>Last/Next Hearing Date</th>
                                <td>Dated: 10-OCT-2023 Before: Consumer Protection Court/CJJM, Tando Allahyar</td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </div>
                    
    <div class="col col-md-12">
        <div class="table-responsive">
            <table class="table table-bordered">
                <thead class="bg-primary text-white text-center">
                    <th>S.No</th>
                    <th>Diary</th>
                    <th>Date</th>
                </thead>
                <tbody>
                                            <tr class="text-justify">
                            <td>1</td>
                            <td>
                                                                    
                                                            </td>
                            <td><kbd>18/Apr/2024</kbd></td>
                        </tr>
                                            <tr class="text-justify">
                            <td>2</td>
                            <td>
                                                                    Case is pending before this court  on dormant file. Letter was issued to SSP, Tando Muhammad Khan for passing Strict direction to SHOs/IOs for arrest of proclaimed accused persons and ensuring the attendane of the PWs. Put of to ���������.18.04.2023 For progress report.
			
        					

                                                            </td>
                            <td><kbd>18/Jan/2024</kbd></td>
                        </tr>
                                            <tr class="text-justify">
                            <td>3</td>
                            <td>
                                                                    Case Called. Accused persons namely Muhammad Aslam, Mumtaz Ali  & Zulfiqar  Lashari are already declared as proclaimed offender. Today matter is fixed for evidence. Summon returned partial-served.  Complainant appeared and moved application for stop proceedings. Order passed thereon. Proceedings Stop. However, accused person Muhammad Aslam, Mumtaz Ali  & Zulfiqar  Lashari are already  declared ���PROCLAIMED OFFENDER���, hence their case is kept on dormant till his arrest or surrender. The R&PS of this Case is consigned to record keeper.
			

                                                            </td>
                            <td><kbd>18/Oct/2023</kbd></td>
                        </tr>
                                            <tr class="text-justify">
                            <td>4</td>
                            <td>
                                                                    Accused persons namely Muhammad Aslam and Mumtaz Ali are called absent. However, accused namely Zulfiqar  Lashari is already declared as proclaimed offender. Counsel for Accused filed application u/s 249-A. order passed thereon. Notice to ADPP. ADPP Receive the same. Put off to 18.10.2023, for Evidence as well as hearing on both application u/s 249-A.
                                                            </td>
                            <td><kbd>16/Oct/2023</kbd></td>
                        </tr>
                    
                </tbody>
            </table>
        </div>
    </div>
</div>
''';

  test('parses case profile HTML', () {
    final profile = CourtCaseService.parseCaseProfileHtml(
      sampleHtml,
      requestedCaseCode: '4602023000335770',
    );

    expect(profile.caseCode, '4602023000335770');
    expect(profile.caseTitle, contains('PPC 46/2023'));
    expect(profile.caseTitle, contains('The State V/S Zulfiqar'));
    expect(profile.court, 'Consumer Protection Court/CJJM,Tando Muhammad Khan');
    expect(profile.advocate1, 'ADPP(ADVO-003-SBC-LRK)');
    expect(profile.advocate2, '');
    expect(profile.underSection, 'PPC-420,PPC-489-F');
    expect(profile.scannedStatus.toLowerCase(), contains('not scanned'));

    expect(profile.crime, isNotNull);
    expect(profile.crime!.firNo, '166/2022, Tando Muhammad Khan City');
    expect(profile.crime!.lastNextHearing, contains('10-OCT-2023'));

    expect(profile.diaries, hasLength(4));
    expect(profile.diaries[0].serial, '1');
    expect(profile.diaries[0].date, '18/Apr/2024');
    expect(profile.diaries[0].text, '');
    expect(profile.diaries[1].date, '18/Jan/2024');
    expect(profile.diaries[1].text, contains('dormant file'));
    expect(profile.diaries[3].text, contains('application u/s 249-A'));
  });
}
