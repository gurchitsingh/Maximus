// The router's session rules (CONTRACTS 19): Welcome, onboarding with no
// account, Sign up or Sign in, Home.
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/features/auth/auth_models.dart';
import 'package:maximus/features/auth/auth_redirect.dart';
import 'package:maximus/features/onboarding/onboarding_data.dart';

void main() {
  const user = AuthUser(id: 'u1', email: 'ada@example.com');
  const signedIn = SignedIn(user);
  const ob = '/onboarding/theme';

  test('loading holds everything on Welcome', () {
    expect(authRedirect('/', const AuthLoading()), isNull);
    for (final p in ['/library', '/sign-in', '/onboarding/leaders']) {
      expect(authRedirect(p, const AuthLoading()), '/', reason: p);
    }
  });

  test(
    'signed out: Welcome, the sign-in screens and every onboarding step',
    () {
      for (final done in [false, true]) {
        for (final p in [
          '/',
          '/sign-in',
          '/sign-up',
          '/forgot-password',
          for (final s in OnboardingStep.values) s.path,
        ]) {
          expect(
            authRedirect(
              p,
              const SignedOut(),
              onboardingPath: ob,
              onboardingDone: done,
            ),
            isNull,
            reason: '$p done=$done',
          );
        }
      }
    },
  );

  test('signed out: no guest mode, even with onboarding finished', () {
    for (final p in [
      '/home',
      '/library',
      '/feed',
      '/settings',
      '/settings/credits',
      '/sheet/roman-history',
      '/title/roman-history/lesson/l1',
      '/title/roman-history/chat',
      '/onboardingx',
    ]) {
      expect(
        authRedirect(
          p,
          const SignedOut(),
          onboardingPath: ob,
          onboardingDone: true,
        ),
        '/',
        reason: p,
      );
    }
  });

  test('signed in: auth screens go to Home, the app stays put', () {
    for (final p in ['/', '/sign-in', '/sign-up']) {
      expect(authRedirect(p, signedIn), '/home', reason: p);
    }
    for (final p in ['/home', '/library', '/settings', '/sheet/x']) {
      expect(authRedirect(p, signedIn), isNull, reason: p);
    }
  });

  test('signed in and not finished: onboarding before Home', () {
    for (final p in ['/', '/sign-in', '/sign-up', '/home']) {
      expect(authRedirect(p, signedIn, onboardingPath: ob), ob, reason: p);
    }
    expect(
      authRedirect('/onboarding/source', signedIn, onboardingPath: ob),
      isNull,
    );
  });

  test('signed in and finished: onboarding is never shown again', () {
    for (final p in [
      '/',
      '/sign-in',
      '/sign-up',
      for (final s in OnboardingStep.values) s.path,
    ]) {
      expect(
        authRedirect(p, signedIn, onboardingPath: ob, onboardingDone: true),
        '/home',
        reason: p,
      );
    }
    expect(
      authRedirect('/home', signedIn, onboardingPath: ob, onboardingDone: true),
      isNull,
    );
  });
}
