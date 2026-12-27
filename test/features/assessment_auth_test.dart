import 'dart:convert';

import 'package:dysgraphia_app/app.dart';
import 'package:dysgraphia_app/core/models/profile.dart';
import 'package:dysgraphia_app/core/state/app_data.dart';
import 'package:dysgraphia_app/features/assessment/assessment_models.dart';
import 'package:dysgraphia_app/features/assessment/assessment_writing_page.dart';
import 'package:dysgraphia_app/features/assessment/initial_assessment_page.dart';
import 'package:dysgraphia_app/features/assessment/questionnaire_page.dart';
import 'package:dysgraphia_app/features/auth/auth_api.dart';
import 'package:dysgraphia_app/features/auth/auth_page.dart';
import 'package:dysgraphia_app/features/auth/auth_session.dart';
import 'package:dysgraphia_app/features/auth/forgot_password_page.dart';
import 'package:dysgraphia_app/features/auth/reset_password_page.dart';
import 'package:dysgraphia_app/features/auth/verify_email_page.dart';
import 'package:dysgraphia_app/features/onboarding/hand_over_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dysgraphia_app/core/models/assessment_state.dart';
import 'package:dysgraphia_app/features/assessment/assessment_report_page.dart';
import 'package:dysgraphia_app/features/settings/settings_page.dart';

import '../app_flow_test.dart' show MemoryStore;

Widget _pumpWithApp(
  MemoryStore store,
  Widget home, {
  AuthApiClient? authClient,
}) {
  return ProviderScope(
    overrides: [
      progressStoreProvider.overrideWithValue(store),
      if (authClient != null) authApiProvider.overrideWithValue(authClient),
    ],
    child: MaterialApp(
      theme: DysgraphiaApp.theme(Brightness.light),
      home: home,
    ),
  );
}

void main() {
  test('AuthApiClient hits exact backend endpoints and payloads', () async {
    final seen = <String>[];
    final client = AuthApiClient(
      baseUrl: 'http://localhost:3036',
      client: MockClient((req) async {
        seen.add('${req.method} ${req.url.path}');
        final body = req.body.isEmpty
            ? <String, dynamic>{}
            : Map<String, dynamic>.from(jsonDecode(req.body) as Map);

        switch (req.url.path) {
          case '/api/health':
            return http.Response(jsonEncode({'status': 'OK'}), 200);
          case '/api/auth/register':
            expect(body['username'], 'sara');
            expect(body['email'], 'sara@example.com');
            expect(body['password'], 'Secret123');
            return http.Response(jsonEncode({'message': 'Registered'}), 201);
          case '/api/auth/verify-email':
            expect(body['email'], 'sara@example.com');
            expect(body['token'], 'v-tok');
            return http.Response(jsonEncode({'message': 'Verified'}), 200);
          case '/api/auth/resend-verification':
            expect(body['email'], 'sara@example.com');
            return http.Response(jsonEncode({'message': 'Resent'}), 200);
          case '/api/auth/login':
            return http.Response(
              jsonEncode({
                'accessToken': 'jwt-1',
                'user': {
                  'id': 'u1',
                  'username': 'sara',
                  'email': 'sara@example.com',
                  'role': 'user',
                },
              }),
              200,
            );
          case '/api/auth/me':
            expect(req.headers['Authorization'], 'Bearer jwt-1');
            return http.Response(
              jsonEncode({
                'user': {
                  'id': 'u1',
                  'username': 'sara',
                  'email': 'sara@example.com',
                  'role': 'user',
                },
              }),
              200,
            );
          case '/api/auth/forgot-password':
            expect(body['email'], 'sara@example.com');
            return http.Response(jsonEncode({'message': 'Sent'}), 200);
          case '/api/auth/reset-password':
            expect(body['token'], 'r-tok');
            expect(body['newPassword'], 'NewPass123');
            return http.Response(jsonEncode({'message': 'Reset'}), 200);
          case '/api/auth/refresh-token':
            return http.Response(
              jsonEncode({
                'accessToken': 'jwt-2',
                'user': {
                  'id': 'u1',
                  'username': 'sara',
                  'email': 'sara@example.com',
                  'role': 'user',
                },
              }),
              200,
            );
          case '/api/auth/logout':
            return http.Response(jsonEncode({'message': 'Logged out'}), 200);
          default:
            return http.Response('Not found', 404);
        }
      }),
    );

    expect(await client.checkHealth(), isTrue);
    expect(
      await client.register(
        username: 'sara',
        email: 'sara@example.com',
        password: 'Secret123',
      ),
      'Registered',
    );
    expect(
      await client.verifyEmail(email: 'sara@example.com', token: 'v-tok'),
      'Verified',
    );
    expect(
      await client.verifyEmail(
        email: 'sara@example.com',
        token: 'http://localhost:3036/verify?token=v-tok',
      ),
      'Verified',
    );
    expect(
      await client.resendVerification(email: 'sara@example.com'),
      'Resent',
    );
    final session = await client.login(
      email: 'sara@example.com',
      password: 'Secret123',
    );
    expect(session.accessToken, 'jwt-1');
    expect(
      (await client.getMe(accessToken: session.accessToken)).username,
      'sara',
    );
    expect(await client.forgotPassword(email: 'sara@example.com'), 'Sent');
    expect(
      await client.resetPassword(token: 'r-tok', newPassword: 'NewPass123'),
      'Reset',
    );
    expect((await client.refreshToken()).accessToken, 'jwt-2');
    await client.logout();

    expect(seen, [
      'GET /api/health',
      'POST /api/auth/register',
      'POST /api/auth/verify-email',
      'POST /api/auth/verify-email',
      'POST /api/auth/resend-verification',
      'POST /api/auth/login',
      'GET /api/auth/me',
      'POST /api/auth/forgot-password',
      'POST /api/auth/reset-password',
      'POST /api/auth/refresh-token',
      'POST /api/auth/logout',
    ]);
  });

  testWidgets('AuthPage switches roles, tabs, and opens ForgotPassword', (
    tester,
  ) async {
    final store = MemoryStore();
    await tester.pumpWidget(_pumpWithApp(store, const AuthPage()));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.dns_outlined), findsNothing);
    expect(find.byKey(const Key('auth-offline-continue')), findsNothing);
    expect(find.text("I'm a parent"), findsOneWidget);
    expect(find.text("I'm a specialist"), findsOneWidget);

    await tester.tap(find.byKey(const Key('role-specialist')));
    await tester.pumpAndSettle();
    expect(find.text('Specialist dashboard is on the web'), findsOneWidget);
    expect(find.text('dysgraphia.app/pro'), findsOneWidget);

    await tester.tap(find.byKey(const Key('role-parent')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('auth-forgot-password')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forgot-email')), findsOneWidget);
    expect(find.byKey(const Key('forgot-submit')), findsOneWidget);
  });

  testWidgets('AuthPage handles 403 unverified error and verifies email', (
    tester,
  ) async {
    final store = MemoryStore();
    final mockApi = AuthApiClient(
      baseUrl: 'http://localhost:3036',
      client: MockClient((req) async {
        if (req.url.path == '/api/auth/login') {
          return http.Response(
            jsonEncode({
              'message': 'Please verify your email before logging in.',
            }),
            403,
          );
        }
        if (req.url.path == '/api/auth/verify-email') {
          return http.Response(
            jsonEncode({'message': 'Email verified successfully.'}),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );

    await tester.pumpWidget(
      _pumpWithApp(store, const AuthPage(), authClient: mockApi),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('auth-email')),
      'parent@example.com',
    );
    await tester.enterText(find.byKey(const Key('auth-password')), 'Pass1234');
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auth-verify-shortcut')), findsOneWidget);
    await tester.tap(find.byKey(const Key('auth-verify-shortcut')));
    await tester.pumpAndSettle();

    expect(find.byType(VerifyEmailPage), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('verify-token-input')),
      'verify-123',
    );
    await tester.tap(find.byKey(const Key('verify-submit')));
    await tester.pumpAndSettle();

    expect(find.byType(AuthPage), findsOneWidget);
  });

  testWidgets('ForgotPasswordPage and ResetPasswordPage submit cleanly', (
    tester,
  ) async {
    final store = MemoryStore();
    final mockApi = AuthApiClient(
      baseUrl: 'http://localhost:3036',
      client: MockClient((req) async {
        return http.Response(jsonEncode({'message': 'OK'}), 200);
      }),
    );

    await tester.pumpWidget(
      _pumpWithApp(store, const ForgotPasswordPage(), authClient: mockApi),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('forgot-email')),
      'parent@example.com',
    );
    await tester.tap(find.byKey(const Key('forgot-submit')));
    await tester.pumpAndSettle();
    expect(find.byType(ResetPasswordPage), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('reset-token-input')),
      'reset-123',
    );
    await tester.enterText(
      find.byKey(const Key('reset-password-input')),
      'NewPass123',
    );
    await tester.enterText(
      find.byKey(const Key('reset-confirm-input')),
      'NewPass123',
    );
    await tester.tap(find.byKey(const Key('reset-submit')));
    await tester.pumpAndSettle();
  });

  testWidgets('QuestionnairePage auto-advances on option selection', (
    tester,
  ) async {
    expect(AssessmentQuestionBank.medicalQuestions.length, 7);
    expect(AssessmentQuestionBank.generalQuestions.length, 14);

    final store = MemoryStore();
    await tester.pumpWidget(
      _pumpWithApp(
        store,
        const QuestionnairePage(
          title: 'Medical information',
          questions: AssessmentQuestionBank.medicalQuestions,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Question 1 of 7'), findsOneWidget);
    await tester.tap(find.text('No'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pumpAndSettle();

    expect(find.text('Question 2 of 7'), findsOneWidget);
  });

  testWidgets('AssessmentWritingPage captures strokes and advances 3 prompts', (
    tester,
  ) async {
    final store = MemoryStore();
    await tester.pumpWidget(
      _pumpWithApp(store, const AssessmentWritingPage(enableTimer: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trace the word'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);

    final surface = find.byKey(const Key('assessment-writing-surface'));
    final center = tester.getCenter(surface);
    final gesture = await tester.startGesture(center - const Offset(30, 0));
    await gesture.moveTo(center + const Offset(30, 15));
    await gesture.up();
    await tester.pump();

    await tester.tap(find.byKey(const Key('assessment-writing-clear')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('assessment-writing-next')));
    await tester.pumpAndSettle();

    expect(find.text('Trace the letter'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('assessment-writing-next')));
    await tester.pumpAndSettle();

    expect(find.text('Trace the shape'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('Finish'), findsOneWidget);
  });

  testWidgets('InitialAssessmentPage unlocks Step 2 after BasicInfo', (
    tester,
  ) async {
    final sami = Profile.create(name: 'Sami');
    final store = MemoryStore()..profiles = [sami];
    await tester.pumpWidget(
      _pumpWithApp(store, InitialAssessmentPage(profile: sami)),
    );
    await tester.pumpAndSettle();

    expect(find.text('0 of 4'), findsOneWidget);
    await tester.tap(find.byKey(const Key('assessment-step-0')));
    await tester.pumpAndSettle();

    expect(find.text('Academic performance'), findsOneWidget);
    final save = find.byKey(const Key('basic-submit'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('1 of 4'), findsOneWidget);
  });

  testWidgets('HandOverPage displays View report when callback is set', (
    tester,
  ) async {
    final sami = Profile.create(name: 'Sami');
    final store = MemoryStore()..profiles = [sami];
    var reportTapped = false;

    await tester.pumpWidget(
      _pumpWithApp(
        store,
        HandOverPage(
          profile: sami,
          onStart: () {},
          onViewReport: () => reportTapped = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('handover-start')), findsOneWidget);
    expect(find.byKey(const Key('handover-view-report')), findsOneWidget);
    await tester.tap(find.byKey(const Key('handover-view-report')));
    expect(reportTapped, isTrue);
  });

  testWidgets('SettingsPage locks submitted assessment to View report only', (
    tester,
  ) async {
    final sami = Profile.create(
      name: 'Sami',
      assessment: ChildAssessmentState(
        completedSteps: 4,
        onboardingCompleted: true,
        submittedAt: DateTime(2026, 1, 1),
        report: const ChildAssessmentReport(
          medicalFlagsCount: 1,
          flaggedMedicalIndices: [0],
          generalScore: 14,
          generalMaxScore: 56,
          generalDifficultyPct: 25,
          writingTasksCompleted: 3,
          writingTotalStrokes: 5,
          writingTotalSeconds: 20,
          screeningLevel: 'moderate',
        ),
      ),
    );
    final store = MemoryStore()..profiles = [sami];

    await tester.pumpWidget(_pumpWithApp(store, const SettingsPage()));
    await tester.pumpAndSettle();

    final reportBtn = find.byKey(const Key('settings-view-assessment-report'));
    await tester.scrollUntilVisible(reportBtn, 120);
    expect(reportBtn, findsOneWidget);
    await tester.tap(reportBtn);
    await tester.pumpAndSettle();
    expect(find.byType(AssessmentReportPage), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tapping the row itself also opens AssessmentReportPage instead of
    // re-opening InitialAssessmentPage.
    await tester.tap(find.byKey(const Key('settings-initial-assessment')));
    await tester.pumpAndSettle();
    expect(find.byType(AssessmentReportPage), findsOneWidget);
    expect(find.byType(InitialAssessmentPage), findsNothing);
  });
}
