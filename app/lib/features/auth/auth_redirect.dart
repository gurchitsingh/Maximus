// Where the router sends a location for a given session (CONTRACTS 19,
// All Pages order: Welcome, Sign in or Create account, onboarding, Home).
// Pure, so every rule is unit tested.
import 'auth_models.dart';

abstract final class AuthPaths {
  static const welcome = '/';
  static const signIn = '/sign-in';
  static const signUp = '/sign-up';
  static const forgotPassword = '/forgot-password';
  static const home = '/home';
  static const onboardingPrefix = '/onboarding';

  /// Screens a signed-out user may see.
  static const signedOut = {welcome, signIn, signUp, forgotPassword};
}

/// Returns the path to go to instead of [path], or null to stay.
///
/// [onboardingPath] is the first onboarding step; null means no onboarding
/// (signed-in users go straight to Home).
String? authRedirect(
  String path,
  AuthState auth, {
  String? onboardingPath,
  bool onboardingDone = false,
}) {
  switch (auth) {
    case AuthLoading():
      // Welcome doubles as the loading screen while secure storage is read.
      return path == AuthPaths.welcome ? null : AuthPaths.welcome;
    case SignedOut():
      return AuthPaths.signedOut.contains(path) ? null : AuthPaths.welcome;
    case SignedIn():
      final onAuthScreen = AuthPaths.signedOut.contains(path);
      final needsOnboarding = onboardingPath != null && !onboardingDone;
      if (onAuthScreen) {
        return needsOnboarding ? onboardingPath : AuthPaths.home;
      }
      final inOnboarding = path.startsWith(AuthPaths.onboardingPrefix);
      if (needsOnboarding && !inOnboarding) return onboardingPath;
      // Finished (or skipped, or synced from another phone): leave the
      // onboarding screens, so onboarding is shown once.
      if (onboardingDone && inOnboarding) return AuthPaths.home;
      return null;
  }
}
