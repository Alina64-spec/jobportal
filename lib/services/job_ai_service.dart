import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class JobMatchAnalysis {
  final int score;
  final String level;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final String summarySuggestion;
  final List<String> reasons;
  final bool usedAi;

  const JobMatchAnalysis({
    required this.score,
    required this.level,
    required this.matchedSkills,
    required this.missingSkills,
    required this.summarySuggestion,
    required this.reasons,
    required this.usedAi,
  });
}

class CoverLetterResult {
  final String text;
  final bool usedAi;

  const CoverLetterResult({
    required this.text,
    required this.usedAi,
  });
}

class JobAiService {
  JobAiService({
    FirebaseFirestore? db,
    FirebaseAuth? auth,
  })  : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static const String _apiKey =
      String.fromEnvironment('GEMINI_API_KEY', defaultValue: '');

  static const List<String> _skillKeywords = [
    'flutter',
    'dart',
    'firebase',
    'firestore',
    'realtime database',
    'sql',
    'microsoft sql server',
    'mysql',
    'postgresql',
    'rest api',
    'api integration',
    'android',
    'android sdk',
    'xml',
    'html',
    'css',
    'javascript',
    'typescript',
    'react',
    'node',
    'express',
    'python',
    'java',
    'kotlin',
    '.net',
    'c#',
    'git',
    'agile',
    'ui',
    'ux',
    'figma',
    'cloud storage',
    'authentication',
    'authorization',
    'database design',
    'testing',
    'problem solving',
    'communication',
    'leadership',
  ];

  bool get _canUseAi => _apiKey.trim().isNotEmpty;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not logged in');
    return user.uid;
  }

  Future<JobMatchAnalysis> analyzeJobMatch(Map<String, dynamic> job) async {
    final portfolio = await _loadPortfolioSnapshot();
    final fallback = _buildFallbackAnalysis(job, portfolio);

    if (!_canUseAi) {
      return fallback;
    }

    try {
      final aiAnalysis = await _analyzeWithGemini(
        job: job,
        portfolio: portfolio,
        fallback: fallback,
      );
      return aiAnalysis;
    } catch (_) {
      return fallback;
    }
  }

  Future<CoverLetterResult> generateCoverLetter(
    Map<String, dynamic> job,
  ) async {
    final portfolio = await _loadPortfolioSnapshot();
    final fallbackText = _buildFallbackCoverLetter(job, portfolio);

    if (!_canUseAi) {
      return CoverLetterResult(text: fallbackText, usedAi: false);
    }

    try {
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: _apiKey,
      );

      final response = await model.generateContent([
        Content.text(
          _buildCoverLetterPrompt(
            job: job,
            portfolio: portfolio,
            fallbackText: fallbackText,
          ),
        ),
      ]);

      final responseText = response.text;
      if (responseText == null || responseText.trim().isEmpty) {
        return CoverLetterResult(text: fallbackText, usedAi: false);
      }

      final decoded = _decodeJsonObject(responseText);
      final letter = _text(decoded['coverLetter']);
      if (letter.isEmpty) {
        return CoverLetterResult(text: fallbackText, usedAi: false);
      }

      return CoverLetterResult(text: letter, usedAi: true);
    } catch (_) {
      return CoverLetterResult(text: fallbackText, usedAi: false);
    }
  }

  Future<Map<String, dynamic>> _loadPortfolioSnapshot() async {
    final base = _db.collection('users').doc(_uid).collection('portfolio');

    final mainSnap = await base.doc('main').get();
    final educationSnap = await base.doc('education').collection('items').get();
    final experienceSnap =
        await base.doc('experience').collection('items').get();
    final projectsSnap = await base.doc('projects').collection('items').get();
    final skillsSnap = await base.doc('skills').collection('items').get();
    final languagesMainSnap = await base.doc('languages').get();
    final languagesOtherSnap =
        await base.doc('languages').collection('items').get();

    return {
      'main': mainSnap.data() ?? <String, dynamic>{},
      'education': educationSnap.docs.map((d) => d.data()).toList(),
      'experience': experienceSnap.docs.map((d) => d.data()).toList(),
      'projects': projectsSnap.docs.map((d) => d.data()).toList(),
      'skills': skillsSnap.docs.map((d) => d.data()).toList(),
      'motherTongue':
          (languagesMainSnap.data()?['motherTongue'] ?? '').toString(),
      'languages': languagesOtherSnap.docs.map((d) => d.data()).toList(),
    };
  }

  JobMatchAnalysis _buildFallbackAnalysis(
    Map<String, dynamic> job,
    Map<String, dynamic> portfolio,
  ) {
    final portfolioSkills = _extractPortfolioSkills(portfolio);
    final jobSkills = _extractJobSkills(job);

    final matchedSkills = jobSkills
        .where((skill) => portfolioSkills.contains(skill))
        .toList();
    final missingSkills = jobSkills
        .where((skill) => !portfolioSkills.contains(skill))
        .take(6)
        .toList();

    final main = (portfolio['main'] as Map<String, dynamic>? ?? {});
    final experiences =
        (portfolio['experience'] as List? ?? const []).cast<Map<String, dynamic>>();
    final projects =
        (portfolio['projects'] as List? ?? const []).cast<Map<String, dynamic>>();
    final education =
        (portfolio['education'] as List? ?? const []).cast<Map<String, dynamic>>();

    final skillCoverage = jobSkills.isEmpty
        ? 0.45
        : matchedSkills.length / jobSkills.length;
    final hasExperience = experiences.isNotEmpty ? 0.22 : 0.0;
    final hasProjects = projects.isNotEmpty ? 0.14 : 0.0;
    final hasEducation = education.isNotEmpty ? 0.12 : 0.0;
    final hasSummary = _text(main['aboutMe']).isNotEmpty ? 0.10 : 0.0;

    final rawScore = ((skillCoverage * 42) +
            (hasExperience * 100) +
            (hasProjects * 100) +
            (hasEducation * 100) +
            (hasSummary * 100))
        .round();
    final score = rawScore.clamp(18, 96) as int;

    final level = _scoreLevel(score);
    final reasons = <String>[
      if (matchedSkills.isNotEmpty)
        'Your portfolio already matches ${matchedSkills.length} relevant skills from this job.',
      if (experiences.isNotEmpty)
        'Your saved experience gives the application stronger context.',
      if (projects.isNotEmpty)
        'Your project history supports role-specific examples.',
      if (missingSkills.isNotEmpty)
        'You may want to address ${missingSkills.take(3).join(', ')} before applying.',
    ];

    final title = _text(job['title']);
    final department = _text(job['department']);
    final summarySuggestion =
        'Tailor your summary for ${title.isEmpty ? 'this role' : title}'
        '${department.isEmpty ? '' : ' in $department'} by highlighting '
        '${matchedSkills.take(3).join(', ').ifEmpty('your most relevant technical strengths')}'
        '${missingSkills.isNotEmpty ? ' and briefly addressing your readiness to handle ${missingSkills.first}.' : '.'}';

    return JobMatchAnalysis(
      score: score,
      level: level,
      matchedSkills: matchedSkills.take(6).toList(),
      missingSkills: missingSkills,
      summarySuggestion: summarySuggestion,
      reasons: reasons.isEmpty
          ? ['Your current profile has limited matching information for this role.']
          : reasons.take(4).toList(),
      usedAi: false,
    );
  }

  Future<JobMatchAnalysis> _analyzeWithGemini({
    required Map<String, dynamic> job,
    required Map<String, dynamic> portfolio,
    required JobMatchAnalysis fallback,
  }) async {
    final model = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: _apiKey,
    );

    final response = await model.generateContent([
      Content.text(_buildPrompt(job: job, portfolio: portfolio, fallback: fallback)),
    ]);

    final responseText = response.text;
    if (responseText == null || responseText.trim().isEmpty) {
      return fallback;
    }

    final decoded = _decodeJsonObject(responseText);
    final score = int.tryParse('${decoded['score'] ?? fallback.score}') ??
        fallback.score;
    final matchedSkills = _stringList(decoded['matchedSkills']);
    final missingSkills = _stringList(decoded['missingSkills']);
    final reasons = _stringList(decoded['reasons']);
    final summarySuggestion =
        _text(decoded['summarySuggestion']).isNotEmpty
            ? _text(decoded['summarySuggestion'])
            : fallback.summarySuggestion;

    final normalizedScore = score.clamp(0, 100) as int;

    return JobMatchAnalysis(
      score: normalizedScore,
      level: _scoreLevel(normalizedScore),
      matchedSkills:
          matchedSkills.isNotEmpty ? matchedSkills.take(6).toList() : fallback.matchedSkills,
      missingSkills:
          missingSkills.isNotEmpty ? missingSkills.take(6).toList() : fallback.missingSkills,
      summarySuggestion: summarySuggestion,
      reasons: reasons.isNotEmpty ? reasons.take(4).toList() : fallback.reasons,
      usedAi: true,
    );
  }

  String _buildPrompt({
    required Map<String, dynamic> job,
    required Map<String, dynamic> portfolio,
    required JobMatchAnalysis fallback,
  }) {
    return '''
Analyze how well this saved portfolio matches the job.
Return only one valid JSON object with this exact structure:
{
  "score": 0,
  "matchedSkills": ["", ""],
  "missingSkills": ["", ""],
  "summarySuggestion": "",
  "reasons": ["", ""]
}

Rules:
- score must be an integer from 0 to 100
- matchedSkills and missingSkills should be short skill phrases only
- summarySuggestion should be 2 to 4 concise sentences
- reasons should be 2 to 4 short bullet-style statements without markdown
- do not invent experience that is not in the portfolio

Job:
${jsonEncode(_jsonSafe(job))}

Portfolio:
${jsonEncode(_jsonSafe(portfolio))}

Deterministic baseline:
${jsonEncode({
      'score': fallback.score,
      'matchedSkills': fallback.matchedSkills,
      'missingSkills': fallback.missingSkills,
      'summarySuggestion': fallback.summarySuggestion,
      'reasons': fallback.reasons,
    })}
''';
  }

  String _buildCoverLetterPrompt({
    required Map<String, dynamic> job,
    required Map<String, dynamic> portfolio,
    required String fallbackText,
  }) {
    return '''
Write a concise professional cover letter for this job.
Return only one valid JSON object with this exact structure:
{
  "coverLetter": ""
}

Rules:
- use only information supported by the portfolio
- keep the tone professional and confident
- keep it to 3 or 4 short paragraphs
- mention the job title when possible
- do not include placeholders like [Company Name]
- do not use markdown

Job:
${jsonEncode(_jsonSafe(job))}

Portfolio:
${jsonEncode(_jsonSafe(portfolio))}

Fallback direction:
${jsonEncode({'coverLetter': fallbackText})}
''';
  }

  Map<String, dynamic> _decodeJsonObject(String input) {
    var clean = input.trim();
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

  dynamic _jsonSafe(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }
    if (value is Map) {
      return value.map(
        (key, val) => MapEntry(key.toString(), _jsonSafe(val)),
      );
    }
    if (value is Iterable) {
      return value.map(_jsonSafe).toList();
    }
    return value;
  }

  Set<String> _extractPortfolioSkills(Map<String, dynamic> portfolio) {
    final main = (portfolio['main'] as Map<String, dynamic>? ?? {});
    final experiences =
        (portfolio['experience'] as List? ?? const []).cast<Map<String, dynamic>>();
    final projects =
        (portfolio['projects'] as List? ?? const []).cast<Map<String, dynamic>>();
    final skills =
        (portfolio['skills'] as List? ?? const []).cast<Map<String, dynamic>>();
    final education =
        (portfolio['education'] as List? ?? const []).cast<Map<String, dynamic>>();

    final candidates = <String>{
      ...skills
          .map((skill) => _text(skill['name']))
          .where((value) => value.isNotEmpty),
    };

    final largeText = [
      _text(main['aboutMe']),
      ...experiences.map((item) => _text(item['responsibilities'])),
      ...experiences.map((item) => _text(item['designation'])),
      ...projects.map((item) => _text(item['projectName'])),
      ...projects.map((item) => _text(item['description'])),
      ...education.map((item) => _text(item['degree'])),
    ].join(' ');

    for (final keyword in _skillKeywords) {
      if (largeText.toLowerCase().contains(keyword.toLowerCase())) {
        candidates.add(keyword);
      }
    }

    return candidates
        .map((skill) => skill.toLowerCase().trim())
        .where((skill) => skill.isNotEmpty)
        .toSet();
  }

  String _buildFallbackCoverLetter(
    Map<String, dynamic> job,
    Map<String, dynamic> portfolio,
  ) {
    final main = (portfolio['main'] as Map<String, dynamic>? ?? {});
    final experiences =
        (portfolio['experience'] as List? ?? const []).cast<Map<String, dynamic>>();
    final projects =
        (portfolio['projects'] as List? ?? const []).cast<Map<String, dynamic>>();
    final skills =
        (portfolio['skills'] as List? ?? const []).cast<Map<String, dynamic>>();

    final name = _text(main['name']).ifEmpty('I');
    final title = _text(job['title']).ifEmpty('this role');
    final department = _text(job['department']);
    final project = _text(job['project']);
    final about = _text(main['aboutMe']);

    final primarySkills = skills
        .map((item) => _text(item['name']))
        .where((item) => item.isNotEmpty)
        .take(3)
        .toList();

    final experienceLine = experiences.isNotEmpty
        ? [
            _text(experiences.first['designation']),
            _text(experiences.first['employer']),
          ].where((item) => item.isNotEmpty).join(' at ')
        : '';

    final projectLine = projects.isNotEmpty
        ? _text(projects.first['projectName'])
        : '';

    final intro =
        'Dear Hiring Team,\n\nI am writing to express my interest in ${department.isEmpty ? title : '$title in $department'}.';

    final backgroundBits = <String>[
      if (about.isNotEmpty) about,
      if (experienceLine.isNotEmpty)
        'My recent experience as $experienceLine has strengthened my ability to deliver practical, user-focused solutions.',
      if (projectLine.isNotEmpty)
        'I have also worked on projects such as $projectLine, which helped me apply my skills in real scenarios.',
      if (primarySkills.isNotEmpty)
        'My strongest relevant skills include ${primarySkills.join(', ')}.',
    ];

    final middle = backgroundBits.isEmpty
        ? 'I believe my background and motivation can add value to your team.'
        : backgroundBits.join(' ');

    final closingContext = project.isNotEmpty
        ? 'I would welcome the opportunity to contribute to work connected to $project.'
        : 'I would welcome the opportunity to contribute to your team.';

    return '$intro\n\n$middle\n\n$closingContext I am confident that my profile can support the responsibilities of this position, and I would be glad to discuss my application further.\n\nSincerely,\n${_text(main['name']).ifEmpty('The Applicant')}';
  }

  List<String> _extractJobSkills(Map<String, dynamic> job) {
    final jobText = [
      _text(job['title']),
      _text(job['department']),
      _text(job['project']),
      _text(job['degreeLevel']),
      _text(job['degreeArea']),
      _text(job['description']),
      _text(job['responsibilities']),
    ].join(' ').toLowerCase();

    final matches = <String>[];
    for (final keyword in _skillKeywords) {
      if (jobText.contains(keyword.toLowerCase())) {
        matches.add(keyword);
      }
    }

    return matches.toSet().toList();
  }

  List<String> _stringList(dynamic value) {
    if (value is List) {
      return value
          .map((item) => _text(item))
          .where((item) => item.isNotEmpty)
          .toList();
    }
    return const [];
  }

  String _scoreLevel(int score) {
    if (score >= 75) return 'Strong match';
    if (score >= 50) return 'Moderate match';
    return 'Needs work';
  }

  String _text(dynamic value) => (value ?? '').toString().trim();
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}
