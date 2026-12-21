// Welcome (All Pages 1.1, prototype `splash`): the disc on the splash
// colour, the same in both themes. It is also the loading screen while
// secure storage is read. Signed out, it offers "Get started" (onboarding)
// and "I already have an account" (Sign in); signed in, the router has
// already sent the user on.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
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
        body: Stack(
          children: [
            const Center(child: MxLogo(size: 118, color: MxFixed.ring)),
            if (signedOut)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PrimaryButton(
                          label: 'Get started',
                          onPressed: () async {
                            final path = await ref
                                .read(onboardingProvider.notifier)
                                .resumePath();
                            if (context.mounted) context.go(path);
                          },
                        ),
                        const SizedBox(height: 10),
                        SecondaryButton(
                          label: 'I already have an account',
                          onPressed: () => context.go(AuthPaths.signIn),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
