import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:xml/xml.dart';

class CvParserService {
  static const String _apiKey =
      String.fromEnvironment('GEMINI_API_KEY', defaultValue: '');

  Future<PlatformFile?> pickCV() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'doc',
        'docx',
        'txt',
        'rtf',
        'jpg',
        'jpeg',
        'png',
      ],
      withData: true,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }
    return result.files.first;
  }

  Future<Map<String, dynamic>> extractData(PlatformFile file) async {
    final extension = (file.extension ?? '').toLowerCase();
    final bytes = await _getFileBytes(file);

    if (bytes == null || bytes.isEmpty) {
      throw Exception('Unable to read the selected CV file.');
    }

    if (_isImageExtension(extension)) {
      if (!_canUseAi) {
        throw Exception(
          'Image CV parsing needs Gemini. Run the app with --dart-define=GEMINI_API_KEY=your_key to enable OCR-style extraction.',
        );
      }

      final aiResult = await _parseWithGeminiFromBinary(
        bytes: bytes,
        mimeType: extension == 'png' ? 'image/png' : 'image/jpeg',
        sourceLabel: 'image resume',
      );
      final normalized = _normalizeResult(aiResult);
      if (!_hasMeaningfulData(normalized)) {
        throw Exception('Could not extract enough data from this CV file.');
      }
      return normalized;
    }

    final extractedText = _extractTextByType(extension, bytes).trim();

    if (extractedText.isEmpty) {
      if (_canUseAi && extension == 'pdf') {
        final aiResult = await _parseWithGeminiFromBinary(
          bytes: bytes,
          mimeType: 'application/pdf',
          sourceLabel: 'pdf resume',
        );
        final normalized = _normalizeResult(aiResult);
        if (!_hasMeaningfulData(normalized)) {
          throw Exception('Could not extract enough data from this CV file.');
        }
        return normalized;
      }
      throw Exception(
        'No readable text was found in this file. Try a text-based PDF/DOCX or enable Gemini for scanned files.',
      );
    }

    Map<String, dynamic> parsed = {};
    if (_canUseAi) {
      try {
        parsed = await _parseWithGeminiFromText(extractedText);
      } catch (_) {
        parsed = {};
      }
    }

    if (parsed.isEmpty) {
      parsed = _fallbackParseFromText(extractedText);
    }

    final normalized = _normalizeResult(parsed, fallbackText: extractedText);
    if (!_hasMeaningfulData(normalized)) {
      throw Exception('Could not extract enough data from this CV file.');
    }
    return normalized;
  }

  bool get _canUseAi => _apiKey.trim().isNotEmpty;

  bool _isImageExtension(String extension) {
    return extension == 'jpg' || extension == 'jpeg' || extension == 'png';
  }

  Future<List<int>?> _getFileBytes(PlatformFile file) async {
    if (file.bytes != null) return file.bytes!;
    if (file.path != null) return File(file.path!).readAsBytes();
    return null;
  }

  String _extractTextByType(String extension, List<int> bytes) {
    switch (extension) {
      case 'pdf':
        return _extractTextFromPdf(bytes);
      case 'docx':
        return _extractTextFromDocx(bytes);
      case 'rtf':
        return _extractTextFromRtf(bytes);
      case 'txt':
        return utf8.decode(bytes, allowMalformed: true);
      case 'doc':
        return _extractTextFromLegacyDoc(bytes);
      default:
        throw Exception('Unsupported file type: .$extension');
    }
  }

  String _extractTextFromPdf(List<int> bytes) {
    final document = PdfDocument(inputBytes: bytes);
    try {
      return _sanitizeText(PdfTextExtractor(document).extractText());
    } finally {
      document.dispose();
    }
  }

  String _extractTextFromDocx(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final file = archive.files.firstWhere(
      (entry) => entry.name == 'word/document.xml',
      orElse: () => throw Exception('Invalid DOCX file structure.'),
    );

    final xmlString = utf8.decode(file.content as List<int>);
    final document = XmlDocument.parse(xmlString);
    final paragraphs = <String>[];

    for (final paragraph in document.descendants.whereType<XmlElement>()) {
      if (paragraph.name.local != 'p') continue;
      final parts = paragraph.descendants
          .whereType<XmlElement>()
          .where((element) => element.name.local == 't')
          .map((element) => element.innerText)
          .where((text) => text.trim().isNotEmpty)
          .toList();
      if (parts.isNotEmpty) {
        paragraphs.add(parts.join(' ').trim());
      }
    }

    return _sanitizeText(paragraphs.join('\n'));
  }

  String _extractTextFromRtf(List<int> bytes) {
    final raw = latin1.decode(bytes);
    final cleaned = raw
        .replaceAll(RegExp(r'\\par[d]?'), '\n')
        .replaceAll(RegExp(r'\\tab'), ' ')
        .replaceAll(RegExp(r'\\[a-z]+\d* ?'), ' ')
        .replaceAll(RegExp(r'[{}]'), ' ')
        .replaceAll(RegExp(r"\\'([0-9a-fA-F]{2})"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    return _sanitizeText(cleaned);
  }

  String _extractTextFromLegacyDoc(List<int> bytes) {
    final decoded = latin1.decode(bytes);
    final visible = decoded
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), ' ')
        .replaceAll(RegExp(r'[^A-Za-z0-9@\n:/+(),.#&%\- ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    return _sanitizeText(visible);
  }

  String _sanitizeText(String text) {
    return text
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'\u00A0'), ' ')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  Future<Map<String, dynamic>> _parseWithGeminiFromText(String text) async {
    final model = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: _apiKey,
    );

    final response = await model.generateContent([
      Content.text(_buildPrompt(text)),
    ]);

    final responseText = response.text;
    if (responseText == null || responseText.trim().isEmpty) {
      return {};
    }

    return _cleanAndDecodeJson(responseText);
  }

  Future<Map<String, dynamic>> _parseWithGeminiFromBinary({
    required List<int> bytes,
    required String mimeType,
    required String sourceLabel,
  }) async {
    final model = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: _apiKey,
    );

    final response = await model.generateContent([
      Content.multi([
        TextPart(
          _buildPrompt(
            'This resume was uploaded as a $sourceLabel. Extract the information from the original file and return only JSON.',
          ),
        ),
        DataPart(mimeType, Uint8List.fromList(bytes)),
      ]),
    ]);

    final responseText = response.text;
    if (responseText == null || responseText.trim().isEmpty) {
      return {};
    }

    return _cleanAndDecodeJson(responseText);
  }

  String _buildPrompt(String cvContent) {
    return '''
Extract resume information and return only one valid JSON object.
Do not add markdown, comments, or explanation.
If something is missing, return an empty string or empty list.
Do not invent data.

Use this exact structure:
{
  "personal": {
    "name": "",
    "email": "",
    "phone": "",
    "whatsapp": "",
    "linkedin": "",
    "aboutMe": "",
    "address": "",
    "dob": "",
    "gender": ""
  },
  "education": [
    {
      "degree": "",
      "institute": "",
      "from": "",
      "to": "",
      "city": "",
      "country": ""
    }
  ],
  "experience": [
    {
      "designation": "",
      "employer": "",
      "from": "",
      "to": "",
      "responsibilities": ""
    }
  ],
  "projects": [
    {
      "projectName": "",
      "from": "",
      "to": "",
      "link": "",
      "description": ""
    }
  ],
  "skills": [
    {
      "name": "",
      "description": ""
    }
  ],
  "languages": {
    "motherTongue": "",
    "others": [
      {
        "name": "",
        "level": ""
      }
    ]
  }
}

Resume content:
$cvContent
''';
  }

  Map<String, dynamic> _cleanAndDecodeJson(String responseText) {
    var clean = responseText.trim();

    if (clean.startsWith('```json')) {
      clean = clean.substring(7);
    } else if (clean.startsWith('```')) {
      clean = clean.substring(3);
    }
    if (clean.endsWith('```')) {
      clean = clean.substring(0, clean.length - 3);
    }

    final start = clean.indexOf('{');
    final end = clean.lastIndexOf('}');
    if (start != -1 && end != -1 && end > start) {
      clean = clean.substring(start, end + 1);
    }

    return jsonDecode(clean) as Map<String, dynamic>;
  }

  Map<String, dynamic> _normalizeResult(
    Map<String, dynamic> raw, {
    String fallbackText = '',
  }) {
    final fallback = fallbackText.isEmpty
        ? <String, dynamic>{}
        : _fallbackParseFromText(fallbackText);

    final rawPersonal = _asMap(raw['personal']);
    final fallbackPersonal = _asMap(fallback['personal']);

    final rawAboutMe = _pickString(
      rawPersonal,
      const {},
      ['aboutMe', 'summary', 'objective'],
    );
    final fallbackAboutMe = _pickString(
      fallbackPersonal,
      const {},
      ['aboutMe', 'summary', 'objective'],
    );

    final personal = <String, dynamic>{
      'name': _pickString(rawPersonal, fallbackPersonal, ['name']),
      'email': _pickString(rawPersonal, fallbackPersonal, ['email']),
      'phone': _pickString(rawPersonal, fallbackPersonal, ['phone', 'mobile']),
      'whatsapp': _pickString(
        rawPersonal,
        fallbackPersonal,
        ['whatsapp', 'phone', 'mobile'],
      ),
      'linkedin': _pickString(
        rawPersonal,
        fallbackPersonal,
        ['linkedin', 'linkedIn'],
      ),
      'aboutMe': _pickAboutMe(rawAboutMe, fallbackAboutMe),
      'address': _pickString(rawPersonal, fallbackPersonal, ['address']),
      'dob': _pickString(rawPersonal, fallbackPersonal, ['dob', 'dateOfBirth']),
      'gender': _pickString(rawPersonal, fallbackPersonal, ['gender']),
    };

    final education = _normalizeEducation(
      _pickList(raw['education'], fallback['education']),
    );
    final experience = _normalizeExperience(
      _pickList(raw['experience'], fallback['experience']),
    );
    final projects = _normalizeProjects(
      _pickList(raw['projects'], fallback['projects']),
    );
    final skills = _normalizeSkills(
      _pickList(raw['skills'], fallback['skills']),
    );
    final languages = _normalizeLanguages(
      _pickLanguages(raw['languages'], fallback['languages']),
    );

    return {
      'personal': personal,
      'education': education,
      'experience': experience,
      'projects': projects,
      'skills': skills,
      'languages': languages,
    };
  }

  List _pickList(dynamic rawValue, dynamic fallbackValue) {
    final rawList = rawValue is List ? rawValue : const [];
    if (rawList.isNotEmpty) return rawList;
    return fallbackValue is List ? fallbackValue : const [];
  }

  dynamic _pickLanguages(dynamic rawValue, dynamic fallbackValue) {
    final rawMap = _asMap(rawValue);
    final rawOthers = rawMap['others'] as List? ?? const [];
    final rawMotherTongue = (rawMap['motherTongue'] ?? '').toString().trim();
    if (rawMap.isNotEmpty &&
        (rawMotherTongue.isNotEmpty || rawOthers.isNotEmpty)) {
      return rawValue;
    }
    return fallbackValue ?? const {};
  }

  String _pickAboutMe(String rawValue, String fallbackValue) {
    if (rawValue.isEmpty) return fallbackValue;
    if (_looksLikeSectionDump(rawValue)) {
      return fallbackValue;
    }
    return rawValue;
  }

  bool _looksLikeSectionDump(String value) {
    final normalized = value.toLowerCase();
    final headingHits = [
      'education',
      'experience',
      'work experience',
      'projects',
      'skills',
      'languages',
    ].where(normalized.contains).length;

    return headingHits >= 2 || value.length > 700;
  }

  bool _hasMeaningfulData(Map<String, dynamic> data) {
    final personal = _asMap(data['personal']);
    final hasPersonal = personal.values.any(
      (value) => value.toString().trim().isNotEmpty,
    );
    if (hasPersonal) return true;

    if ((data['education'] as List? ?? const []).isNotEmpty) return true;
    if ((data['experience'] as List? ?? const []).isNotEmpty) return true;
    if ((data['projects'] as List? ?? const []).isNotEmpty) return true;
    if ((data['skills'] as List? ?? const []).isNotEmpty) return true;

    final languages = _asMap(data['languages']);
    final motherTongue = (languages['motherTongue'] ?? '').toString().trim();
    if (motherTongue.isNotEmpty) return true;
    if ((languages['others'] as List? ?? const []).isNotEmpty) return true;

    return false;
  }

  List<Map<String, dynamic>> _normalizeEducation(List items) {
    return items
        .map(_asMap)
        .where((item) => item.isNotEmpty)
        .map((item) => {
              'degree': _firstNonEmpty([
                item['degree'],
                item['program'],
                item['qualification'],
              ]),
              'institute': _firstNonEmpty([
                item['institute'],
                item['institution'],
                item['school'],
                item['college'],
                item['university'],
              ]),
              'from': _firstNonEmpty([item['from'], item['start'], item['startDate']]),
              'to': _firstNonEmpty([item['to'], item['end'], item['endDate']]),
              'city': _firstNonEmpty([item['city']]),
              'country': _firstNonEmpty([item['country']]),
            })
        .where((item) =>
            (item['degree'] as String).isNotEmpty ||
            (item['institute'] as String).isNotEmpty)
        .toList();
  }

  List<Map<String, dynamic>> _normalizeExperience(List items) {
    return items
        .map(_asMap)
        .where((item) => item.isNotEmpty)
        .map((item) => {
              'designation': _firstNonEmpty([
                item['designation'],
                item['title'],
                item['role'],
              ]),
              'employer': _firstNonEmpty([
                item['employer'],
                item['company'],
                item['organization'],
              ]),
              'from': _firstNonEmpty([item['from'], item['start'], item['startDate']]),
              'to': _firstNonEmpty([item['to'], item['end'], item['endDate']]),
              'responsibilities': _firstNonEmpty([
                item['responsibilities'],
                item['description'],
                item['details'],
              ]),
            })
        .where((item) =>
            (item['designation'] as String).isNotEmpty ||
            (item['employer'] as String).isNotEmpty)
        .toList();
  }

  List<Map<String, dynamic>> _normalizeProjects(List items) {
    return items
        .map((item) => item is String ? {'projectName': item} : _asMap(item))
        .where((item) => item.isNotEmpty)
        .map((item) => {
              'projectName': _firstNonEmpty([
                item['projectName'],
                item['title'],
                item['name'],
              ]),
              'from': _firstNonEmpty([item['from'], item['start'], item['startDate']]),
              'to': _firstNonEmpty([item['to'], item['end'], item['endDate']]),
              'link': _firstNonEmpty([item['link'], item['url'], item['github']]),
              'description': _firstNonEmpty([
                item['description'],
                item['summary'],
                item['details'],
              ]),
            })
        .where((item) =>
            (item['projectName'] as String).isNotEmpty ||
            (item['description'] as String).isNotEmpty)
        .toList();
  }

  List<Map<String, dynamic>> _normalizeSkills(List items) {
    return items
        .map((item) {
          if (item is String) {
            return {'name': item.trim(), 'description': ''};
          }
          final map = _asMap(item);
          return {
            'name': _firstNonEmpty([map['name'], map['skill']]),
            'description': _firstNonEmpty([map['description'], map['details']]),
          };
        })
        .where((item) => (item['name'] as String).isNotEmpty)
        .toList();
  }

  Map<String, dynamic> _normalizeLanguages(dynamic input) {
    if (input is List) {
      return {
        'motherTongue': '',
        'others': input
            .map((item) {
              if (item is String) {
                return {'name': item.trim(), 'level': 'Intermediate'};
              }
              final map = _asMap(item);
              return {
                'name': _firstNonEmpty([map['name'], map['language']]),
                'level': _firstNonEmpty([
                  map['level'],
                  map['proficiency'],
                  'Intermediate',
                ]),
              };
            })
            .where((item) => (item['name'] as String).isNotEmpty)
            .toList(),
      };
    }

    final map = _asMap(input);
    final othersRaw = map['others'] as List? ?? map['languages'] as List? ?? const [];
    return {
      'motherTongue': _firstNonEmpty([
        map['motherTongue'],
        map['mother_language'],
      ]),
      'others': othersRaw
          .map((item) {
            if (item is String) {
              return {'name': item.trim(), 'level': 'Intermediate'};
            }
            final language = _asMap(item);
            return {
              'name': _firstNonEmpty([
                language['name'],
                language['language'],
              ]),
              'level': _firstNonEmpty([
                language['level'],
                language['proficiency'],
                'Intermediate',
              ]),
            };
          })
          .where((item) => (item['name'] as String).isNotEmpty)
          .toList(),
    };
  }

  Map<String, dynamic> _fallbackParseFromText(String text) {
    final parsingText = _prepareParsingText(text);
    final lines = parsingText
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    final sections = _extractSections(lines);

    final summaryLines =
        sections['summary'] ??
        _extractSectionLines(
          lines,
          const ['summary', 'profile', 'objective', 'about me', 'about'],
          const ['education', 'experience', 'skills', 'projects', 'languages'],
        );
    final summaryText = _buildSummaryText(
      parsingText,
      summaryLines,
    );
    final skillsSection = _linesToParagraph(
      sections['skills'] ??
          _extractSectionLines(
            lines,
            const ['skills', 'technical skills', 'core competencies'],
            const ['experience', 'education', 'projects', 'languages'],
          ),
    );
    final languagesSection = _linesToParagraph(
      sections['languages'] ??
          _extractSectionLines(
            lines,
            const ['languages', 'language'],
            const ['skills', 'experience', 'education', 'projects'],
          ),
    );
    final educationLines = sections['education'] ?? const <String>[];
    final experienceLines = sections['experience'] ?? const <String>[];
    final projectLines = sections['projects'] ?? const <String>[];

    final personal = <String, dynamic>{
      'name': _guessName(lines),
      'email': _extractFirst(
        RegExp(r'[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}', caseSensitive: false),
        parsingText,
      ),
      'phone': _extractFirst(
        RegExp(r'(\+?\d[\d\s().-]{7,}\d)'),
        parsingText,
      ),
      'whatsapp': '',
      'linkedin': _extractFirst(
        RegExp(r'(https?:\/\/)?(www\.)?linkedin\.com\/[^\s]+', caseSensitive: false),
        parsingText,
      ),
      'aboutMe': summaryText,
      'address': _extractLabeledValue(
        parsingText,
        const ['address', 'location', 'residence'],
      ),
      'dob': _extractLabeledValue(
        parsingText,
        const ['date of birth', 'dob', 'birth date'],
      ),
      'gender': _extractLabeledValue(parsingText, const ['gender', 'sex']),
    };

    return {
      'personal': personal,
      'education': _parseEducationEntries(educationLines),
      'experience': _parseExperienceEntries(experienceLines),
      'projects': _parseProjectEntries(projectLines),
      'skills': _splitListLikeSection(skillsSection)
          .map((skill) => {'name': skill, 'description': ''})
          .toList(),
      'languages': {
        'motherTongue': '',
        'others': _splitListLikeSection(languagesSection)
            .map((language) => {
                  'name': language,
                  'level': 'Intermediate',
                })
            .toList(),
      },
    };
  }

  String _prepareParsingText(String text) {
    var value = text.replaceAll('\r', '\n');

    value = value.replaceAllMapped(
      RegExp(
        r'(technicalskills|experience|projects|education|languages|certifications)',
        caseSensitive: false,
      ),
      (match) => '\n${match.group(0)}\n',
    );

    value = value.replaceAllMapped(
      RegExp(
        r'(mobiledevelopment:|backend&databases:|webdevelopment:|frameworks&tools:|concepts:|certifications:)',
        caseSensitive: false,
      ),
      (match) => '\n${match.group(0)}',
    );

    value = value.replaceAllMapped(
      RegExp(
        r'\b(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)(\d{4})',
        caseSensitive: false,
      ),
      (match) => '${match.group(1)} ${match.group(2)}',
    );

    value = value.replaceAllMapped(
      RegExp(
        r'(present|\d{4})([A-Z])',
        caseSensitive: false,
      ),
      (match) => '${match.group(1)}\n${match.group(2)}',
    );

    value = value.replaceAllMapped(
      RegExp(
        r'(?<=[a-z.])(?=[A-Z][A-Za-z&(),|/().-]{4,}(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Sept|Oct|Nov|Dec)\s\d{4})',
      ),
      (_) => '\n',
    );

    value = value.replaceAll('–', '\n- ');

    return _sanitizeText(value);
  }

  String _buildSummaryText(String parsingText, List<String> summaryLines) {
    final explicitSummary = _linesToParagraph(summaryLines);
    if (explicitSummary.isNotEmpty) return explicitSummary;

    final firstHeadingMatch = RegExp(
      r'\b(technicalskills|experience|projects|education|languages|certifications)\b',
      caseSensitive: false,
    ).firstMatch(parsingText);
    if (firstHeadingMatch == null) return '';

    final intro = parsingText.substring(0, firstHeadingMatch.start).trim();
    if (intro.isEmpty) return '';

    return _sanitizeText(intro);
  }

  Map<String, List<String>> _extractSections(List<String> lines) {
    final sections = <String, List<String>>{};
    String? currentSection;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      final section = _matchSectionKey(line);
      if (section != null) {
        currentSection = section;
        sections.putIfAbsent(section, () => <String>[]);
        continue;
      }

      if (currentSection != null) {
        sections.putIfAbsent(currentSection, () => <String>[]).add(line);
      }
    }

    return sections;
  }

  String? _matchSectionKey(String line) {
    final normalized = line
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (normalized.isEmpty || normalized.length > 40) return null;

    const headings = <String, List<String>>{
      'summary': ['summary', 'profile', 'objective', 'about me', 'about'],
      'education': [
        'education',
        'academic background',
        'academic qualification',
        'academic qualifications',
        'qualifications',
      ],
      'experience': [
        'experience',
        'work experience',
        'professional experience',
        'employment history',
        'career history',
      ],
      'projects': [
        'projects',
        'personal projects',
        'academic projects',
        'project experience',
      ],
      'skills': [
        'skills',
        'technical skills',
        'core competencies',
        'competencies',
      ],
      'languages': ['languages', 'language'],
    };

    for (final entry in headings.entries) {
      for (final alias in entry.value) {
        if (normalized == alias || normalized == '$alias :' || normalized.startsWith('$alias ')) {
          return entry.key;
        }
      }
    }

    return null;
  }

  List<String> _extractSectionLines(
    List<String> lines,
    List<String> headings,
    List<String> stopHeadings,
  ) {
    final lowerHeadings = headings.map((e) => e.toLowerCase()).toList();
    final lowerStops = stopHeadings.map((e) => e.toLowerCase()).toList();
    var start = -1;
    var end = lines.length;

    for (var i = 0; i < lines.length; i++) {
      final normalized = lines[i].toLowerCase();
      if (lowerHeadings.any((heading) => normalized.contains(heading))) {
        start = i + 1;
        break;
      }
    }

    if (start == -1) return const [];

    for (var i = start; i < lines.length; i++) {
      final normalized = lines[i].toLowerCase();
      if (lowerStops.any((heading) => normalized.contains(heading))) {
        end = i;
        break;
      }
    }

    return lines.sublist(start, end);
  }

  String _linesToParagraph(List<String> lines) {
    return _sanitizeText(lines.join('\n'));
  }

  String _extractLabeledValue(String text, List<String> labels) {
    for (final label in labels) {
      final pattern = RegExp(
        '${RegExp.escape(label)}\\s*[:\\-]?\\s*([^\\n|,;]{2,50})',
        caseSensitive: false,
      );
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = match.group(1)?.trim() ?? '';
        if (value.isNotEmpty) return value;
      }
    }
    return '';
  }

  List<Map<String, dynamic>> _parseEducationEntries(List<String> lines) {
    final entries = _groupSectionEntries(lines);
    return entries
        .map((entry) {
          final content = entry
              .where((line) => !_looksLikeBulletPoint(line))
              .toList();
          if (content.isEmpty) return <String, dynamic>{};

          final date = _extractDateRange(content.join(' '));
          final coreLines = content.where((line) => !_isLikelyDateLine(line)).toList();
          if (coreLines.isEmpty) return <String, dynamic>{};

          var degree = '';
          var institute = '';

          for (final line in coreLines) {
            if (degree.isEmpty && _looksLikeEducationTitle(line)) {
              degree = line;
              continue;
            }
            if (institute.isEmpty && _looksLikeInstitute(line)) {
              institute = line;
            }
          }

          if (degree.isEmpty && coreLines.isNotEmpty) degree = coreLines.first;
          if (institute.isEmpty && coreLines.length > 1) {
            institute = coreLines.first == degree ? coreLines[1] : coreLines.first;
          }

          return {
            'degree': degree,
            'institute': institute,
            'from': date.$1,
            'to': date.$2,
            'city': '',
            'country': '',
          };
        })
        .where((item) =>
            (item['degree'] as String).trim().isNotEmpty ||
            (item['institute'] as String).trim().isNotEmpty)
        .toList();
  }

  List<Map<String, dynamic>> _parseExperienceEntries(List<String> lines) {
    final entries = _groupSectionEntries(lines);
    return entries
        .map((entry) {
          final date = _extractDateRange(entry.join(' '));
          final url = _extractFirst(RegExp(r'https?:\/\/\S+', caseSensitive: false), entry.join(' '));
          final coreLines = entry
              .where((line) => !_isLikelyDateLine(line) && line != url)
              .toList();
          if (coreLines.isEmpty) return <String, dynamic>{};

          var designation = '';
          var employer = '';

          final firstLine = coreLines.first;
          final atMatch = RegExp(r'^(.*?)\s+at\s+(.*)$', caseSensitive: false)
              .firstMatch(firstLine);
          if (atMatch != null) {
            designation = atMatch.group(1)?.trim() ?? '';
            employer = atMatch.group(2)?.trim() ?? '';
          } else {
            designation = firstLine;
            if (coreLines.length > 1) {
              employer = coreLines[1];
            }
          }

          final descriptionLines = coreLines.where((line) => line != designation && line != employer).toList();

          return {
            'designation': designation,
            'employer': employer,
            'from': date.$1,
            'to': date.$2,
            'responsibilities': _sanitizeText(descriptionLines.join('\n')),
          };
        })
        .where((item) =>
            (item['designation'] as String).trim().isNotEmpty ||
            (item['employer'] as String).trim().isNotEmpty)
        .toList();
  }

  List<Map<String, dynamic>> _parseProjectEntries(List<String> lines) {
    final entries = _groupSectionEntries(lines);
    return entries
        .map((entry) {
          final joined = entry.join(' ');
          final date = _extractDateRange(joined);
          final link = _extractFirst(
            RegExp(r'(https?:\/\/|www\.)\S+', caseSensitive: false),
            joined,
          );
          final coreLines = entry
              .where((line) => !_isLikelyDateLine(line) && line != link)
              .toList();
          if (coreLines.isEmpty) return <String, dynamic>{};

          final projectName = coreLines.first;
          final descriptionLines = coreLines.skip(1).toList();

          return {
            'projectName': projectName,
            'from': date.$1,
            'to': date.$2,
            'link': link,
            'description': _sanitizeText(descriptionLines.join('\n')),
          };
        })
        .where((item) =>
            (item['projectName'] as String).trim().isNotEmpty ||
            (item['description'] as String).trim().isNotEmpty)
        .toList();
  }

  List<List<String>> _groupSectionEntries(List<String> lines) {
    final cleaned = lines
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return const [];

    final entries = <List<String>>[];
    var current = <String>[];

    for (final line in cleaned) {
      final shouldStartNew =
          current.isNotEmpty &&
          ((_isLikelyDateLine(line) && current.any(_isLikelyDateLine)) ||
              (_looksLikeStrongEntryStart(line) && current.length >= 2));

      if (shouldStartNew) {
        entries.add(current);
        current = <String>[];
      }
      current.add(line);
    }

    if (current.isNotEmpty) {
      entries.add(current);
    }

    return entries;
  }

  bool _looksLikeStrongEntryStart(String line) {
    return _looksLikeEducationTitle(line) ||
        _looksLikeInstitute(line) ||
        _looksLikeRoleTitle(line);
  }

  bool _looksLikeEducationTitle(String line) {
    return RegExp(
      r'\b(bachelor|master|matric|intermediate|phd|m\.?s|b\.?s|bsc|msc|mba|degree|diploma|certificate)\b',
      caseSensitive: false,
    ).hasMatch(line);
  }

  bool _looksLikeInstitute(String line) {
    return RegExp(
      r'\b(university|college|school|institute|academy)\b',
      caseSensitive: false,
    ).hasMatch(line);
  }

  bool _looksLikeRoleTitle(String line) {
    return RegExp(
      r'\b(engineer|developer|designer|manager|intern|analyst|officer|assistant|consultant|specialist|lead)\b',
      caseSensitive: false,
    ).hasMatch(line);
  }

  bool _looksLikeBulletPoint(String line) {
    return RegExp(r'^[\-•*]').hasMatch(line.trim());
  }

  bool _isLikelyDateLine(String line) {
    return _extractDateRange(line).$1.isNotEmpty;
  }

  (String, String) _extractDateRange(String text) {
    final pattern = RegExp(
      r'((?:jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*[\s,/-]*)?(20\d{2}|19\d{2})\s*(?:-|–|to)\s*((?:present|current|ongoing|'
      r'(?:jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*[\s,/-]*)?(20\d{2}|19\d{2}))',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(text);
    if (match != null) {
      final start = '${match.group(1) ?? ''}${match.group(2) ?? ''}'.trim();
      final end = (match.group(3) ?? '').trim();
      return (start, end);
    }

    final singleYearPattern = RegExp(r'\b(19\d{2}|20\d{2})\b');
    final years = singleYearPattern.allMatches(text).map((m) => m.group(0)!).toList();
    if (years.isNotEmpty) {
      return (
        years.first,
        years.length > 1 ? years[1] : '',
      );
    }

    return ('', '');
  }

  String _guessName(List<String> lines) {
    for (final line in lines.take(6)) {
      final wordCount = line.split(RegExp(r'\s+')).length;
      final looksLikeName = RegExp(r'^[A-Za-z][A-Za-z\s\-.]+$').hasMatch(line);
      if (looksLikeName && wordCount >= 2 && wordCount <= 4) {
        return line;
      }
    }
    return '';
  }

  String _extractSection(
    String text,
    List<String> headings,
    List<String> stopHeadings,
  ) {
    final lower = text.toLowerCase();
    int startIndex = -1;
    for (final heading in headings) {
      final index = lower.indexOf(heading.toLowerCase());
      if (index != -1 && (startIndex == -1 || index < startIndex)) {
        startIndex = index;
      }
    }
    if (startIndex == -1) return '';

    var endIndex = text.length;
    for (final stop in stopHeadings) {
      final index = lower.indexOf(stop.toLowerCase(), startIndex + 1);
      if (index != -1 && index < endIndex) {
        endIndex = index;
      }
    }

    final section = text.substring(startIndex, endIndex);
    return _sanitizeText(section)
        .replaceFirst(RegExp(r'^[A-Za-z ]{2,}:?'), '')
        .trim();
  }

  List<String> _splitListLikeSection(String section) {
    if (section.trim().isEmpty) return const [];
    return section
        .split(RegExp(r'[\n,|•]'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty && item.length > 1)
        .toSet()
        .toList();
  }

  String _extractFirst(RegExp pattern, String text) {
    final match = pattern.firstMatch(text);
    return match == null ? '' : match.group(0)?.trim() ?? '';
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map(
        (key, val) => MapEntry(key.toString(), val),
      );
    }
    return {};
  }

  String _pickString(
    Map<String, dynamic> first,
    Map<String, dynamic> second,
    List<String> keys,
  ) {
    final primary = _firstNonEmpty(keys.map((key) => first[key]).toList());
    if (primary.isNotEmpty) return primary;
    return _firstNonEmpty(keys.map((key) => second[key]).toList());
  }

  String _firstNonEmpty(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty && text.toLowerCase() != 'null') {
        return text;
      }
    }
    return '';
  }
}
