// Where the router sends a location for a given session (CONTRACTS 19):
// Welcome, onboarding with no account, Sign up or Sign in, Home.
// Pure, so every rule is unit tested.
import 'auth_models.dart';

abstract final class AuthPaths {
  static const welcome = '/';
  static const signIn = '/sign-in';
  static const signUp = '/sign-up';
  static const forgotPassword = '/forgot-password';
  static const home = '/home';
  static const onboardingPrefix = '/onboarding/';

  /// Welcome and the sign-in screens. Signed out, these and onboarding are
  /// all there is; signed in, they lead on to Home.
  static const signedOut = {welcome, signIn, signUp, forgotPassword};
}

/// Returns the path to go to instead of [path], or null to stay.
///
/// [onboardingPath] is the step a signed-in user who has not finished
/// onboarding goes to; null means no onboarding (straight to Home).
String? authRedirect(
  String path,
  AuthState auth, {
  String? onboardingPath,
  bool onboardingDone = false,
}) {
  final inOnboarding = path.startsWith(AuthPaths.onboardingPrefix);
  switch (auth) {
    case AuthLoading():
      // Welcome doubles as the loading screen while secure storage is read.
      return path == AuthPaths.welcome ? null : AuthPaths.welcome;
    case SignedOut():
      // Onboarding needs no account; everything from Home on does.
      return inOnboarding || AuthPaths.signedOut.contains(path)
          ? null
          : AuthPaths.welcome;
    case SignedIn():
      final onAuthScreen = AuthPaths.signedOut.contains(path);
      final needsOnboarding = onboardingPath != null && !onboardingDone;
      if (onAuthScreen) {
        return needsOnboarding ? onboardingPath : AuthPaths.home;
      }
      if (needsOnboarding && !inOnboarding) return onboardingPath;
      // Finished (or skipped, or synced from another phone): leave the
      // onboarding screens, so onboarding is shown once.
      if (onboardingDone && inOnboarding) return AuthPaths.home;
      return null;
  }
}
