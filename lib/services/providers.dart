import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_service.dart';
import 'job_ai_service.dart';
import 'job_service.dart';


final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final jobServiceProvider = Provider<JobService>((ref) => JobService());
final jobAiServiceProvider = Provider<JobAiService>((ref) => JobAiService());

// Track if the instruction dialog has been shown in this session
final homeDialogShownProvider = StateProvider<bool>((ref) => false);


