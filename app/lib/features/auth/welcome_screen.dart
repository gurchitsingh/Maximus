// Welcome: a painting, the name and two ways in, the same in every theme.
// While secure storage is read it is only the disc on the splash colour.
// Signed out, it offers "Get started" (onboarding)
// and "I already have an account" (Sign in); signed in, the router has
// already sent the user on.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../onboarding/onboarding_controller.dart';
import 'auth_controller.dart';
import 'auth_models.dart';
import 'auth_redirect.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedOut = ref.watch(authControllerProvider) is SignedOut;
    // The background is dark in both themes, so the buttons are too.
    return Theme(
      data: MxTheme.build(MxThemeVariant.dark),
      child: Scaffold(
        backgroundColor: MxFixed.splashBg,
        body: signedOut
            ? const _Welcome()
            : const _Opening(),
      ),
    );
  }
}

/// While the session loads: the mark and one line.
class _Opening extends StatelessWidget {
  const _Opening();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MxLogo(size: 118, color: MxFixed.ring),
          const SizedBox(height: 34),
          Text(
            'History is made by people who did not know how it would end.',
            textAlign: TextAlign.center,
            style: MxText.bodyL.copyWith(color: context.mx.textMuted),
          ),
        ],
      ),
    ),
  );
}

/// A painting that fades into the page, the name, and the two ways in.
class _Welcome extends ConsumerWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final h = MediaQuery.sizeOf(context).height;
    return ColoredBox(
      color: c.bg,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: h * 0.66,
            child: const PosterImage(
              titleId: 'ancient-greece',
              fallback: SizedBox.shrink(),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            // One past the painting, so its edge never shows.
            height: h * 0.66 + 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [c.bg.withValues(alpha: 0), c.bg],
                  stops: const [0.45, 0.97],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MxLogo(size: 60, color: MxFixed.ring),
                    const SizedBox(height: 18),
                    Text(
                      'Welcome to',
                      style: MxText.body.copyWith(color: c.textMuted),
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      header: true,
                      child: Text(
                        kAppName,
                        style: MxText.display.copyWith(color: c.text),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'History in three-minute lessons.',
                      textAlign: TextAlign.center,
                      style: MxText.bodyL.copyWith(color: c.text),
                    ),
                    const SizedBox(height: 32),
                    PrimaryButton(
                      label: 'Get started',
                      onPressed: () async {
                        final path = await ref
                            .read(onboardingProvider.notifier)
                            .resumePath();
                        if (context.mounted) context.go(path);
                      },
                    ),
                    const SizedBox(height: 6),
                    MxTextButton(
                      label: 'I already have an account',
                      style: MxTextButtonStyle.plain,
                      onPressed: () => context.go(AuthPaths.signIn),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
