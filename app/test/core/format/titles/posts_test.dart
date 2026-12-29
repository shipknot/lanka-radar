import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';
import 'package:lanka_radar/core/format/titles/posts.dart';

import 'titled.dart';

const commission = 'Public Service Commission';
const health = 'Ministry of Health and Mass Media';
const registrar = "Registrar General's Department";
const publicAdministration =
    'Ministry of Public Administration, Provincial Councils and Local '
    'Government';

CardLines lines(String headline, {String? issuer = commission}) =>
    postLines(titled(headline, topic: 'jobs', issuer: issuer));

String title(String headline, {String? issuer = commission}) =>
    lines(headline, issuer: issuer).title;

void main() {
  group('a vacancy', () {
    test('goes by its post, without the grade, category, stream and year', () {
      expect(
        lines(
          'Limited Recruitment of Post of the Assistant Commissioner of '
          'Agrarian (Departmental) Department of Agrarian (2026)',
        ),
        (
          title: 'Assistant Commissioner of Agrarian Development',
          detail: 'Limited recruitment, $commission',
        ),
      );
      expect(
        lines(
          'Recruitment to the post of Marine Engineer (Fisheries and Aquatic '
          'Resources) Grade III (in the Departmental Executive Category) of '
          'the Department of Fisheries and Aquatic Resources - 2026',
          issuer: 'Ministry of Fisheries, Aquatic and Ocean Resources',
        ),
        (title: 'Marine Engineer', detail: 'Fisheries Department'),
      );
      expect(
        lines(
          'Recruitment on contract basis to the post of Bungalow Keeper in '
          'the Primary Semi Skilled Service Category 2026 - Nuwara Eliya '
          'Circuit Bungalow',
          issuer: 'Inland Revenue Department',
        ),
        (title: 'Bungalow Keeper', detail: 'Inland Revenue Department'),
      );
      expect(
        title(
          'Recruitment to Grade III of the Primary Semi- Skilled Service '
          'Category (Book Binder) Post',
          issuer: registrar,
        ),
        'Book Binder',
      );
    });

    test('says when it is for those already in the service', () {
      expect(
        lines(
          'Recruitment (Limited) To The Post of Nutritionist In Grade II '
          'Belonging To The Field / Office Based Officer Segment - 02 Service '
          'Category (M N 05 - 2006 a) - 2026',
          issuer: health,
        ),
        (title: 'Nutritionist', detail: 'Limited recruitment, $health'),
      );
      expect(
        lines(
          'Internal Recruitment of Post of the Assistant Superintendent of '
          'Prison (Disciplinary) - Appointment Date 2026.11.02',
        ),
        (
          title: 'Assistant Superintendent of Prison (Disciplinary)',
          detail: 'Internal recruitment, $commission',
        ),
      );
      expect(
        lines(
          'Recruitment to the Post of Superintendent of Excise (Executive '
          'Service) in Department of Excise - Merit Stream',
        ),
        (
          title: 'Superintendent of Excise',
          detail: 'Merit stream, $commission',
        ),
      );
      expect(
        lines(
          'Open/limited interview for Recruitment to the post of Laboratory '
          'Aide, Grade III of the Primary Grade Semi-Skilled Service '
          'Category - 2026',
          issuer: health,
        ),
        (title: 'Laboratory Aide', detail: health),
      );
    });

    test('of a service goes by the service and its grade', () {
      expect(
        title(
          'Recruitment to the Grade III Posts of Sri Lanka Engineering '
          'Service - 2024(2026) Open Stream - Second Round',
        ),
        'Engineering Service, Grade III',
      );
      expect(
        title(
          'Open Recruitment of Sri Lanka Education Administrative Service '
          'Grade III - 2021- 03rd round',
        ),
        'Education Administrative Service, Grade III',
      );
      expect(
        title(
          "Recruitment for vacancies in the Office Employees' Service",
          issuer: null,
        ),
        "Office Employees' Service",
      );
    });

    test('of a category without a post goes by the category', () {
      expect(
        lines(
          'Recruitment on open basis to the posts in Primary Level '
          'Semi-skilled Service Category fallen vacant in the Irrigation '
          'Department - 2026',
          issuer: 'Ministry of Agriculture, Livestock, Land and Irrigation',
        ),
        (title: 'Semi-skilled posts', detail: 'Irrigation Department'),
      );
      expect(
        title(
          'Open Recruitment To Posts In The Primary Unskilled Service '
          'Category (PL 1) - 2026',
          issuer: 'Department of Government Factory',
        ),
        'Unskilled posts',
      );
    });

    test('names its office when the commission recruits for others', () {
      expect(
        lines(
          'Recruitment to the Post of Legal Officer Grade III Department of '
          'Public Trustee',
        ),
        (
          title: 'Legal Officer, Department of Public Trustee',
          detail: commission,
        ),
      );
      // Not twice: the post says it is at the Excise Department.
      expect(
        title(
          'Recruitment to the Post of Superintendent of Excise (Executive '
          'Service) in Department of Excise - Merit Stream - 2026',
        ),
        'Superintendent of Excise',
      );
    });

    test("keeps a post's own bracket, and the language it is for", () {
      expect(
        title(
          'Recruitment to the Post of Assistant Secretary (Legal) Grade III '
          'in the Executive Service Category in the Ministry of Justice & '
          'National Integration - 2026',
        ),
        'Assistant Secretary (Legal), Ministry of Justice',
      );
      expect(
        title(
          'Post of Registrar of Births, Deaths and Marriages/ Additional '
          'Marriages (Kandyan/ General) Sinhala Medium',
          issuer: registrar,
        ),
        'Registrar of Births, Deaths and Marriages (Sinhala)',
      );
      expect(
        title(
          'Recruitment for Language Translator (Sinhala / Tamil - Tamil / '
          'Sinhala) Class 1',
          issuer: 'Sri Lanka Excise Department',
        ),
        'Language Translator',
      );
    });

    test('says when its closing date moved', () {
      expect(
        lines(
          'Amendment of closing date of Applications for Recruitment of '
          'Registrar of Births, Deaths and Marriages/ Additional Marriages',
          issuer: registrar,
        ),
        (
          title: 'Registrar of Births, Deaths and Marriages',
          detail: 'New closing date, $registrar',
        ),
      );
      expect(
        lines(
          'Extension of The Closing Date For Applications',
          issuer: 'Constitutional Council',
        ),
        (title: 'Closing date extended', detail: 'Constitutional Council'),
      );
      const course =
          'Extension of the Closing Date for Applications - Course in Nursing';
      expect(title(course), course);
    });

    test('goes by its post however its title asks for applications', () {
      for (final asked in [
        'Application for the Post of Cook',
        'Applications are invited for the Post of Cook',
        'Calling Applications for Recruitment to the Post of Cook - 2026',
      ]) {
        expect(title(asked), 'Cook', reason: asked);
      }
    });

    test('stays whole when its title says more than that it is open', () {
      for (final headline in [
        'Cancellation of the Recruitment to the Post of Legal Officer',
        'Recruitment to the Post of Legal Officer - 2026 (Cancelled)',
        'Postponement of the Open Competitive Examination for Recruitment to '
            'Grade III of Sri Lanka Planning Service - 2026',
        'Postponing the Examination for the Post of Legal Officer',
        'Results of the Efficiency Bar Examination for Grade III Officers',
        'Merit List - Recruitment to the Post of Legal Officer, Grade III',
        'Calling for Interviews - Post of Legal Officer',
      ]) {
        expect(title(headline), headline);
      }
    });

    test('for the members of a board names the board', () {
      const council = 'Constitutional Council';
      for (final headline in [
        'Appointment of Members to the National Police Commission',
        'Recommendation to the post of Members of the National Police '
            'Commission',
      ]) {
        expect(lines(headline, issuer: council), (
          title: 'Members of the National Police Commission',
          detail: council,
        ));
      }
    });

    test('that names no post says what it can', () {
      expect(
        lines(
          'Applications are called from Sri Lankan citizens to fill the '
          'following vacancies in the National Dangerous Drugs Control Board',
          issuer: 'National Dangerous Drugs Control Board',
        ),
        (title: 'Vacancies', detail: 'National Dangerous Drugs Control Board'),
      );
      expect(
        lines('Department of Technical Education and Training', issuer: null),
        (title: 'Vacancies', detail: 'Technical Education Department'),
      );
      expect(lines('Notice Calling for Applications', issuer: null), (
        title: 'Call for applications',
        detail: 'Job gazette',
      ));
    });
  });

  group('a recruitment exam', () {
    test('goes by its post, with who may sit it', () {
      expect(
        lines(
          'Open Competitive Examination for Recruitment to the Post of '
          'Technical Officer (Biomedical) in Grade III of the Supervisory '
          'Management Assistant Non-Technical/Technical Service Category '
          '(MN 03 - 2006 - A), Ministry of Health and Mass Media - 2026',
          issuer: health,
        ),
        (title: 'Technical Officer (Biomedical)', detail: 'Open exam, $health'),
      );
      expect(
        lines(
          'Limited Competitive Examination for Recruitment to Grade III of '
          "Sri Lanka Accountants' Service - 2026",
          issuer: publicAdministration,
        ),
        (
          title: "Accountants' Service, Grade III",
          detail: 'Limited exam, Ministry of Public Administration',
        ),
      );
      // Open to all, though the title says it later.
      expect(
        lines(
          'Competitive Examination for Recruitment on an open basis to the '
          'Post of Junior Radio Officer Trainee Grade in the Management '
          'Assistant Technical Category - Segment 3 of the Department of '
          'Fisheries and Aquatic Resources - 2026',
          issuer: 'Ministry of Fisheries, Aquatic and Ocean Resources',
        ),
        (
          title: 'Junior Radio Officer',
          detail: 'Open exam, Fisheries Department',
        ),
      );
    });

    test('for several services names one and counts the rest', () {
      expect(
        lines(
          'Common Competitive Examination for the Recruitment Grade III posts '
          'in Sri Lanka Education Administrative Service, Sri Lanka '
          'Administrative Service and Sri Lanka Planning Service',
          issuer: publicAdministration,
        ),
        (
          title: 'Education Administrative Service, and 2 more',
          detail: 'Common exam, Grade III',
        ),
      );
    });
  });

  test('a post is found behind a training grade, a category and vacancies', () {
    const labour = 'Department of Labour';
    const foreign =
        'Ministry of Foreign Affairs, Foreign Employment and '
        'Tourism';
    expect(
      lines(
        'Open Competitive Examination for Recruitment to the Training Grade '
        'of Draughtsman (Civil / Signaling / Mechanical) In The Supervisory '
        'Management Assistant - Technical Service Category of The Sri Lanka '
        'Railway Department - 2026',
        issuer: 'Sri Lanka Railway Department',
      ),
      (title: 'Draughtsman', detail: 'Open exam, Railway Department'),
    );
    expect(
      lines(
        'Limited Competitive Examination For Recruitment To The Post of '
        'Assistant Commissioner of Labour (Departmental) Executive Service '
        'Category (Grade III) of The Department of Labour- 2026',
        issuer: labour,
      ),
      (
        title: 'Assistant Commissioner of Labour',
        detail: 'Limited exam, $labour',
      ),
    );
    expect(
      lines(
        'Limited Competitive Examination for Fillng of Vacancies in the Home '
        "Based Personal Assistants' Posts in Sri Lanka Missions/Posts Abroad "
        '- 2026',
        issuer: foreign,
      ),
      (
        title: 'Home Based Personal Assistants',
        detail: 'Limited exam, Ministry of Foreign Affairs',
      ),
    );
    // Where the office's name ends and the post's begins, nobody can tell.
    expect(
      title(
        'Department of Social Services Vocational Instructor (Grade III)',
        issuer: null,
      ),
      'Department of Social Services Vocational Instructor (Grade III)',
    );
  });

  test('an efficiency bar exam says which, and whose', () {
    expect(
      lines(
        'Third Efficiency Bar Examination for Grade I Officers of the Sri '
        'Lanka Grama Niladhari Service-2026',
        issuer: publicAdministration,
      ),
      (
        title: 'Third efficiency bar exam, Grama Niladhari Service',
        detail: 'Grade I, Ministry of Public Administration',
      ),
    );
    expect(
      lines(
        'Efficiency Bar Examinations for Officers in Grade III of Class 3, '
        'Grade II of Class 3, Grade I of Class 3, Grade II of Class 2 and '
        'Grade I of Class 2 of Sri Lanka Information and Communication '
        'Technology Service - 2026',
        issuer: publicAdministration,
      ),
      (
        title: 'Efficiency bar exams, ICT Service',
        detail: 'Classes 2 and 3, Ministry of Public Administration',
      ),
    );
    expect(
      title(
        'Efficiency Bar Examination III for Pirivena Teachers, Approved '
        'Appointment-Holding Teachers in Government-Approved Private Schools, '
        'and Approved Appointment-Holding Teachers in Assisted Special '
        'Schools - 2026',
      ),
      'Third efficiency bar exam, Pirivena Teachers and others',
    );
  });

  test('courses', () {
    expect(
      title('Food Technology Sector - Full time Courses', issuer: null),
      'Food Technology, full-time courses',
    );
    expect(
      lines(
        'Details of courses to be conducted in Colleges of Technology/ '
        'Technical Colleges NVQ Level 3/4 courses in the Academic Year 2027',
        issuer: null,
      ),
      (title: 'NVQ Level 3/4 courses 2027', detail: 'Colleges of Technology'),
    );
    expect(
      lines(
        'National Institute of Sports Science Diploma In Sports 2026/2027',
        issuer: 'Ministry of Youth Affairs and Sports',
      ),
      (
        title: 'Diploma in Sports',
        detail: 'National Institute of Sports Science',
      ),
    );
    expect(
      title(
        'Recruitment of Graduates for the Orientation and Coordination Course '
        'for the Post of Radiographer belonging to the Service of Professions '
        'Supplementary to Medicine - 2026',
        issuer: health,
      ),
      'Orientation course, Radiographer',
    );
    expect(
      title(
        'Third Examination for the Registration of Homeopathic Medical '
        'Practitioners - 2026',
      ),
      'Third registration exam, Homeopathic Medical Practitioners',
    );
  });

  test('the forces', () {
    expect(
      lines(
        'Sri Lanka Navy Regular & Volunteer Short Service and Direct Entry '
        'Officers Vacancies - 2026',
        issuer: null,
      ),
      (
        title: 'Regular and Volunteer Short Service and Direct Entry Officers',
        detail: 'Sri Lanka Navy',
      ),
    );
    expect(
      lines(
        'Sri Lanka Regular / Volunteer Air Force Airwomen Vacancies',
        issuer: 'Sri Lanka Air Force',
      ),
      (title: 'Regular and Volunteer Airwomen', detail: 'Sri Lanka Air Force'),
    );
    expect(
      lines(
        'Enlistment Officer Cadets to The Regular Force of The Sri Lanka Army',
        issuer: 'Sri Lanka Army Regular Force',
      ),
      (title: 'Officer Cadets', detail: 'Sri Lanka Army, regular force'),
    );
  });

  test('a title no rule knows stays, in title case if all in capitals', () {
    expect(title('HEAD OF THE CONTROL ROOM'), 'Head of the Control Room');
    for (final headline in [
      'Note to those who applied before',
      'Examination for Promotion to Grade II of the Planning Service',
      'Trade Test for Drivers at the Department of Motor Traffic',
    ]) {
      expect(title(headline), headline);
    }
    // The grade alone is known.
    expect(
      title('Technical Officer - Grade III - 01 Post'),
      'Technical Officer',
    );
  });
}
