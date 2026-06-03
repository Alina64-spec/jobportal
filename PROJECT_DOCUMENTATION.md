# Job Portal Project Documentation

## 1. Project Summary

This repository contains a Flutter application named `job_portal`. It is a multi-platform app with Firebase-backed authentication and Firestore-backed application data. The product is centered around five main user workflows:

1. User authentication
2. Job discovery
3. Saving jobs
4. Applying to jobs
5. Building and exporting a portfolio/resume

The application is structured as a client-side Flutter app. It does not contain a separate backend service in this repository. Instead, it relies on Firebase services for identity and data storage.

The current implementation is beyond a starter app in terms of UI and workflow coverage, but the repo still shows signs of active development:

- The README is still boilerplate.
- There are no automated tests.
- Some UI values are static placeholders.
- Some dependencies are present but not currently used.
- Some legacy or unused files still exist.

## 2. Core Tech Stack

### Framework and language

- Flutter
- Dart SDK `^3.10.1`

### State management and routing

- `flutter_riverpod` for dependency injection and local app state
- `go_router` for navigation and auth-aware route redirection

### Firebase

- `firebase_core`
- `firebase_auth`
- `cloud_firestore`
- `firebase_storage` included in dependencies, but not currently used in the inspected code

### File and document processing

- `file_picker` for CV file selection
- `syncfusion_flutter_pdf` for PDF text extraction
- `pdf` for resume PDF generation
- `printing` for preview/print/share PDF flows

### AI integration

- `google_generative_ai` for CV parsing via Gemini

### UI helpers

- `flutter_screenutil` for responsive sizing bootstrap
- `get` included in dependencies, but not currently used in the inspected code

## 3. Repository Structure

### Root-level folders

- `android/`, `ios/`, `linux/`, `macos/`, `web/`, `windows/`
  Standard Flutter platform targets.
- `lib/`
  Main application source code.
- `build/`
  Generated build artifacts.
- `.dart_tool/`
  Generated Flutter/Dart tooling data.
- `.idea/`
  IDE project files.

### Important root-level files

- `pubspec.yaml`
  Flutter package manifest and dependency definitions.
- `pubspec.lock`
  Resolved package versions.
- `firebase.json`
  Firebase platform mapping/config metadata.
- `analysis_options.yaml`
  Lint configuration using `flutter_lints`.
- `README.md`
  Still the default Flutter starter README.

## 4. Application Bootstrap

The app starts in `lib/main.dart`.

Main bootstrap flow:

1. Flutter bindings are initialized.
2. Firebase is initialized using generated options from `firebase_options.dart`.
3. The app is wrapped in `ProviderScope` for Riverpod.
4. `ScreenUtilInit` is applied for responsive UI.
5. `MaterialApp.router` starts the app using `appRouter`.

This makes the router the central entrypoint for all app navigation decisions.

## 5. Routing and Navigation

Routing is defined in `lib/app/router.dart`.

### Route list

- `/splash`
- `/login`
- `/signup`
- `/forgot`
- `/home`
- `/portfolio`
- `/jobs`
- `/saved`
- `/applied`
- `/profile`
- `/job/:id`

### Auth guarding behavior

The router uses Firebase Auth state changes through `GoRouterRefreshStream`.

Rules:

- `/splash` is always accessible.
- If the user is not logged in, non-auth routes redirect to `/login`.
- If the user is logged in, auth pages redirect to `/home`.

This is a standard authenticated-app routing design where route access is enforced on the client side.

## 6. Theme and UI Direction

Theme setup lives in `lib/app/theme.dart`.

### Visual direction

- Material 3 enabled
- Light theme only in the inspected code
- Deep blue primary palette
- Amber/gold secondary accent
- Soft rounded cards and inputs
- Modern mobile-dashboard style

### Theme responsibilities

- Global `ColorScheme`
- Input styling
- Button theming
- Card theming
- App bar styling

Although the global theme is defined centrally, many screens also apply their own custom gradients, shadows, and layout styling directly.

## 7. Feature Overview

### 7.1 Authentication

Files:

- `lib/features/auth/splash_screen.dart`
- `lib/features/auth/login_screen.dart`
- `lib/features/auth/signup_screen.dart`
- `lib/features/auth/forgot_password_screen.dart`
- `lib/services/auth_service.dart`

#### Splash screen

- Shows app identity and loading spinner
- Waits 5 seconds before navigation
- Sends logged-in users to `/home`
- Sends logged-out users to `/login`

Observation:

- The 5-second delay is fixed. It is visually simple but likely longer than necessary for production UX.

#### Login screen

- Form with email and password
- Email validation via regex
- Password required validation
- Calls `AuthService.loginWithEmail`
- Navigates to `/home` on success
- Links to forgot-password and signup flows

#### Signup screen

- Collects name, email, password
- Stronger password validation than login
- Calls `AuthService.signUpWithEmail`
- Navigates to `/home` on success

Signup password requirements in the UI:

- Minimum 8 characters
- At least one uppercase letter
- At least one lowercase letter
- At least one number
- At least one special character

Observation:

- `AuthService.signUpWithEmail` itself does not enforce these exact rules; the rules are enforced in the UI form layer.

#### Forgot password screen

- Takes email input
- Calls Firebase password reset email
- Pops back after success

#### Auth service responsibilities

`AuthService` wraps Firebase Auth and some Firestore user initialization.

It currently supports:

- `currentUser`
- `authStateChanges()`
- `signUpWithEmail(...)`
- `loginWithEmail(...)`
- `sendPasswordResetEmail(...)`
- `logout()`

When a new user signs up, a Firestore user document is created under:

- `users/{uid}`

Fields initialized:

- `name`
- `email`
- `phone`
- `createdAt`
- `updatedAt`
- `profilePicUrl`
- `portfolioComplete`

Observation:

- `portfolioComplete` is created, but in the inspected code it is not maintained or used elsewhere.

### 7.2 Home Dashboard

Files:

- `lib/features/home/home_screen.dart`
- `lib/features/home/widgets/instruction_dialog.dart`

#### Home screen role

This is the main dashboard after login.

It provides:

- Greeting with current user display name
- Drawer navigation
- Search box UI
- Horizontal category shortcuts
- Dashboard tiles for major app modules
- Summary stat cards

Primary navigation targets:

- Portfolio
- Jobs
- Saved
- Applied
- Profile

#### Instruction dialog

On first view during the app session, the home screen opens an instructional dialog that explains:

- Complete profile
- Upload CV
- Match job requirements
- Track status
- Security reminders

The dialog is tracked using a Riverpod `StateProvider<bool>` and only persists for the current app session, not permanently in storage.

Observation:

- Dashboard stat cards such as Applied, Saved, and Meetings are currently hardcoded and not connected to Firestore counts.
- The home search field appears to be UI-only in the inspected code.

### 7.3 Jobs Module

Files:

- `lib/features/jobs/jobs_screen.dart`
- `lib/features/jobs/job_detail_screen.dart`
- `lib/features/jobs/saved_jobs_screen.dart`
- `lib/features/jobs/applied_jobs_screen.dart`
- `lib/services/job_service.dart`

#### Jobs listing screen

Responsibilities:

- Streams active jobs from Firestore
- Provides text-based client-side filtering
- Displays stylized job cards
- Allows saving/unsaving jobs
- Opens details screen for a specific job

Filtering behavior:

- Data source only includes Firestore documents where `isActive == true`
- Client-side search checks `title`, `department`, and `province`

UI notes:

- Filter chips such as Remote, Engineering, Design, and Full-time are currently visual only in the inspected code

#### Job detail screen

Responsibilities:

- Streams a single job by ID
- Displays title, department, location, degree requirements, description, responsibilities
- Allows toggling save state
- Allows job application submission

Application dialog captures:

- Current salary
- Expected salary

#### Saved jobs screen

Responsibilities:

- Streams saved-job references from the current user subcollection
- Resolves each saved job against the main `jobs` collection
- Handles the case where a saved job no longer exists

#### Applied jobs screen

Responsibilities:

- Streams user applications
- Resolves each application to a job document
- Shows status badge
- Displays applied date and salary expectation values

Supported status styles in UI:

- `submitted`
- `reviewing`
- `shortlisted`
- `rejected`
- `hired`

#### Job service responsibilities

`JobService` is the Firestore access layer for job-related data.

Main functions:

- `watchJobs()`
- `watchSavedDoc(jobId)`
- `watchAppliedDoc(jobId)`
- `toggleSaveJob(jobId, currentlySaved)`
- `applyJob(...)`
- `watchSavedJobs()`
- `watchJobById(jobId)`
- `watchAppliedJobs()`

Rules implemented:

- Save is toggled by creating or deleting a saved job reference document
- Applying is blocked if the user already has an application doc for the same job

Observation:

- There is no resume upload step attached to the job application action in the current implementation.
- The UI shows some static display values such as "12 Applied" on cards.

### 7.4 Portfolio / Resume Builder

Files:

- `lib/features/portfolio/portfolio_flow_screen.dart`
- `lib/features/portfolio/portfolio_pdf.dart`
- `lib/features/portfolio/portfolio_screen.dart`
- `lib/services/portfolio_service.dart`
- `lib/services/portfolio_providers.dart`
- `lib/services/cv_parser_service.dart`

This is the largest and most complex feature area in the repo.

#### Portfolio flow screen

`portfolio_flow_screen.dart` is a large, stateful, multi-step portfolio builder.

Primary sections:

1. Personal
2. Education
3. Experience
4. Projects
5. Skills
6. Languages
7. Preview

Capabilities included:

- Guided step progression
- Partial step locking/unlocking
- Firestore persistence across sections
- Add, edit, delete flows for multiple collection-backed sections
- CV auto-fill via AI parsing
- Preview and PDF generation workflow

Personal section captures:

- Name
- Email
- Phone
- WhatsApp
- LinkedIn
- Date of birth
- Gender
- Address
- About Me

#### CV auto-fill

The Personal step contains an "Auto-Fill" flow using `CvParserService`.

Supported CV input types:

- PDF
- DOCX
- TXT
- RTF
- JPG
- JPEG
- PNG

Process:

1. User picks a file.
2. File is parsed locally.
3. PDF text is extracted with Syncfusion PDF.
4. DOCX text is extracted by unzipping and reading `word/document.xml`.
5. Images are sent directly to Gemini.
6. Gemini is prompted to return normalized JSON.
7. Personal controllers are filled.
8. Education, experience, projects, skills, and languages are written to Firestore.

Important implementation detail:

- `CvParserService` contains a placeholder API key string: `YOUR_GEMINI_API_KEY`

This means CV parsing will not work until a real key management approach is implemented.

#### AI parsing output format

The parser expects structured JSON with:

- `personal`
- `education`
- `experience`
- `projects`
- `skills`
- `languages`

Observation:

- There is no strong schema validation after AI response parsing.
- Invalid JSON or inconsistent field naming from the model can fail parsing.

#### Portfolio Firestore persistence

`PortfolioService` manages all portfolio-related reads and writes.

Supported groups:

- Main profile document
- Education collection
- Experience collection
- Projects collection
- Skills collection
- Languages document plus subcollection

Supported operations:

- Get/set portfolio step
- Watch/save main info
- Watch/add/update/delete education
- Watch/add/update/delete experience
- Watch/add/update/delete projects
- Watch/add/update/delete skills
- Save/watch mother tongue
- Watch/add/update/delete other languages

#### Resume PDF generation

`portfolio_pdf.dart` builds a PDF from portfolio data.

Layout:

- Header with name and contact
- Left column for contact, skills, languages
- Right column for profile, experience, projects, education

Behavior:

- Empty fields are omitted where possible
- Responsibilities and descriptions are converted into bullets if they look list-like

#### Legacy portfolio screen

`lib/features/portfolio/portfolio_screen.dart` appears to be an older/alternate implementation of the portfolio builder using Flutter `Stepper`.

Current status:

- Not referenced by the router
- Likely legacy or experimental
- Contains only partial workflow coverage compared to `portfolio_flow_screen.dart`

Recommendation:

- Remove it if no longer needed, or clearly mark it as deprecated to avoid confusion.

### 7.5 Profile Screen

Files:

- `lib/features/profile/profile_screen.dart`

Responsibilities:

- View and edit name, email, and phone
- Display account identity card
- Change password
- Logout

Data behavior:

- Profile updates are saved through `PortfolioService.saveMain(...)`
- Password updates use `FirebaseAuth.instance.currentUser?.updatePassword(...)`

Observation:

- Email field is read-only in the UI.
- Profile saving writes to portfolio main data, not to the original `users/{uid}` root user profile document.
- This creates a split-source-of-truth situation between `users/{uid}` and `users/{uid}/portfolio/main`.

## 8. Firestore Data Model

The following structure is inferred from the code.

### Root collections

- `users`
- `jobs`

### User document

Path:

- `users/{uid}`

Known fields written by auth flow:

- `name`
- `email`
- `phone`
- `createdAt`
- `updatedAt`
- `profilePicUrl`
- `portfolioComplete`
- `portfolioStep` may also be written later

### Portfolio documents and subcollections

Path:

- `users/{uid}/portfolio/main`

Likely fields:

- `name`
- `email`
- `phone`
- `whatsapp`
- `linkedin`
- `dob`
- `gender`
- `address`
- `aboutMe`
- `updatedAt`

Education:

- `users/{uid}/portfolio/education/items/{docId}`

Experience:

- `users/{uid}/portfolio/experience/items/{docId}`

Projects:

- `users/{uid}/portfolio/projects/items/{docId}`

Skills:

- `users/{uid}/portfolio/skills/items/{docId}`

Languages main document:

- `users/{uid}/portfolio/languages`

Other languages:

- `users/{uid}/portfolio/languages/items/{docId}`

### Job documents

Path:

- `jobs/{jobId}`

Known fields referenced by UI:

- `title`
- `department`
- `project`
- `province`
- `isActive`
- `lastApplyDate`
- `degreeLevel`
- `degreeArea`
- `description`
- `responsibilities`

### Saved jobs

Path:

- `users/{uid}/savedJobs/{jobId}`

Fields:

- `jobId`
- `savedAt`

### Applied jobs

Path:

- `users/{uid}/appliedJobs/{jobId}`

Fields:

- `jobId`
- `currentSalary`
- `expectedSalary`
- `status`
- `appliedAt`

## 9. Providers and Shared Services

### `lib/services/providers.dart`

Defines:

- `authServiceProvider`
- `jobServiceProvider`
- `homeDialogShownProvider`

### `lib/services/portfolio_providers.dart`

Defines:

- `portfolioServiceProvider`

### `lib/services/auth_listenable.dart`

Provides `GoRouterRefreshStream`, which listens to an auth stream and notifies the router to reevaluate redirects.

## 10. Source File Inventory

This section maps each inspected source file to its responsibility.

### App-level files

- `lib/main.dart`
  App entrypoint, Firebase init, ProviderScope, router startup.
- `lib/firebase_options.dart`
  Generated Firebase platform config.
- `lib/app/router.dart`
  Route definitions and auth redirects.
- `lib/app/theme.dart`
  Global light theme configuration.

### Auth files

- `lib/features/auth/splash_screen.dart`
  Splash and auth-based forward navigation.
- `lib/features/auth/login_screen.dart`
  Login form and navigation.
- `lib/features/auth/signup_screen.dart`
  Account creation form and validation.
- `lib/features/auth/forgot_password_screen.dart`
  Password reset email flow.
- `lib/features/auth/CMakeLists.txt`
  Empty file in an unusual location; appears accidental or leftover.

### Home files

- `lib/features/home/home_screen.dart`
  Main dashboard UI.
- `lib/features/home/widgets/instruction_dialog.dart`
  Modal onboarding/instructions dialog.

### Jobs files

- `lib/features/jobs/jobs_screen.dart`
  Browse/search/save jobs.
- `lib/features/jobs/job_detail_screen.dart`
  Single job detail and apply flow.
- `lib/features/jobs/saved_jobs_screen.dart`
  Saved jobs view.
- `lib/features/jobs/applied_jobs_screen.dart`
  Applied jobs tracking view.

### Portfolio files

- `lib/features/portfolio/portfolio_flow_screen.dart`
  Main production portfolio builder workflow.
- `lib/features/portfolio/portfolio_pdf.dart`
  PDF generation engine for resume export.
- `lib/features/portfolio/portfolio_screen.dart`
  Legacy stepper-based version, likely unused.

### Profile file

- `lib/features/profile/profile_screen.dart`
  Account/profile settings screen.

### Service files

- `lib/services/auth_service.dart`
  Firebase Auth wrapper and user initialization.
- `lib/services/job_service.dart`
  Firestore access for jobs, saved jobs, and applications.
- `lib/services/portfolio_service.dart`
  Firestore access for portfolio entities.
- `lib/services/cv_parser_service.dart`
  File parsing plus Gemini-based CV extraction.
- `lib/services/providers.dart`
  Riverpod provider registration.
- `lib/services/portfolio_providers.dart`
  Portfolio provider registration.
- `lib/services/auth_listenable.dart`
  Router refresh notifier for auth changes.

### Empty or suspicious structure

- `lib/features/controllers/`
  Present but empty in the inspected repo.

## 11. Dependency Review

Dependencies present in `pubspec.yaml`:

- `firebase_core`
- `firebase_auth`
- `cloud_firestore`
- `firebase_storage`
- `flutter_riverpod`
- `go_router`
- `flutter_screenutil`
- `get`
- `pdf`
- `printing`
- `cupertino_icons`
- `file_picker`
- `syncfusion_flutter_pdf`
- `google_generative_ai`

Observed usage notes:

- `firebase_storage` was not referenced in the inspected source.
- `get` was not referenced in the inspected source.
- `printing` and `pdf` are relevant to resume export.
- `google_generative_ai` is only useful once API key/config is properly implemented.

## 12. Firebase Configuration Status

`firebase.json` shows platform mappings for:

- Android
- iOS
- macOS
- Web
- Windows

This indicates the app has at least been configured for multiple platforms at the Firebase tooling level, though runtime readiness per platform still depends on platform-specific setup and secrets.

## 13. Quality and Maintainability Assessment

### Strengths

- Clear feature-oriented folder structure
- Good separation between UI screens and Firestore/Auth services
- Auth-aware routing is properly centralized
- Portfolio feature is feature-rich and not just a stub
- UI has a consistent visual direction
- Multi-platform Flutter setup already exists

### Weaknesses

- No automated tests
- README is not project-specific
- One large file (`portfolio_flow_screen.dart`) is carrying too much logic and UI
- Some values and chips are visual placeholders only
- Duplicate or split profile data sources exist
- Unused or legacy files remain in the repo
- AI parser key is hardcoded as a placeholder and not production-ready

### High-risk maintainability areas

- `portfolio_flow_screen.dart`
  Very large file, hard to reason about, likely high regression risk.
- Mixed data ownership between `users/{uid}` and `users/{uid}/portfolio/main`
  Can lead to inconsistent profile state.
- AI parsing without strict post-validation
  Can break on malformed model output.

## 14. Current Functional Gaps and Incomplete Areas

Based on the inspected code, the following areas appear incomplete or partially implemented:

- README/documentation is not aligned with the actual app
- Dashboard counts are not live
- Home search is not wired to a real search result flow
- Jobs filter chips are decorative only
- No test suite exists
- Gemini API key management is not implemented
- There is no visible admin flow for creating or managing jobs in this repo
- `firebase_storage` is included but no upload/download workflow was found
- Legacy `portfolio_screen.dart` remains beside the newer portfolio flow

## 15. Suggested Cleanup and Improvement Priorities

### Immediate priorities

1. Replace the boilerplate README with real setup and architecture documentation.
2. Move Gemini API usage to secure configuration.
3. Add tests for auth service, job service, and router redirect rules.
4. Split `portfolio_flow_screen.dart` into smaller widgets/files.

### Medium-term priorities

1. Unify profile data source design.
2. Remove or archive legacy/unused files.
3. Turn dashboard stats into live Firestore-driven metrics.
4. Make jobs filter chips functional.

### Longer-term priorities

1. Add admin/job-management workflow if this app is meant to be full-stack from a product perspective.
2. Introduce stronger schema validation for AI CV parsing.
3. Add analytics, error logging, and environment-based configuration management.

## 16. Run and Development Notes

To work on the app locally, a typical Flutter workflow would be:

1. Install Flutter and the required platform SDKs
2. Ensure Firebase platform configs are present
3. Run `flutter pub get`
4. Run `flutter run`

Expected prerequisites:

- Firebase project access
- Correct platform config files
- A valid Gemini API integration strategy if CV parsing is required

## 17. Final Assessment

This project is a real Flutter job portal application with meaningful product scope, not just a starter template. The strongest part of the codebase is the end-user workflow coverage: auth, dashboard, job exploration, saved/applied tracking, and a substantial resume builder. The weakest part is engineering maturity around maintainability, documentation, testing, and secure AI/config handling.

In short:

- Product scope: strong
- UI effort: strong
- Firebase integration: real and functional
- Documentation: weak
- Testing: absent
- Architecture cleanliness: acceptable but uneven
- Production readiness: partial, not complete

