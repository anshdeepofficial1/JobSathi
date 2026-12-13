import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../brand.dart';
import '../sathi.dart';
import '../setup.dart';
import './widgets/display_pictures.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.fetchOnStart = true});
  final bool fetchOnStart;
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController animation;
  late final Animation<double> fade;
  late final Animation<Offset> rise;

  @override
  void initState() {
    super.initState();
    animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();
    fade = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    rise = Tween(begin: const Offset(0, .045), end: Offset.zero).animate(
      CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
    );
    if (widget.fetchOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) store.refresh();
      });
    }
  }

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  void start() {
    HapticFeedback.selectionClick();
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, __, ___) => const CareerSetup(),
        transitionsBuilder: (_, value, __, child) => FadeTransition(
          opacity: CurvedAnimation(parent: value, curve: Curves.easeOutCubic),
          child: SlideTransition(
            position: Tween(begin: const Offset(.04, 0), end: Offset.zero)
                .animate(CurvedAnimation(parent: value, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final body = SafeArea(
      child: LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 520,
                minHeight: bounds.maxHeight > 38 ? bounds.maxHeight - 38 : 0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const OliveWordmark(width: 112),
                      const Spacer(),
                      Semantics(
                        label: 'Private by default',
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shield_outlined, size: 17, color: scheme.onSecondaryContainer),
                              const SizedBox(width: 7),
                              Text('Private', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.onSecondaryContainer)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(40),
                        topRight: Radius.circular(40),
                        bottomLeft: Radius.circular(40),
                        bottomRight: Radius.circular(12),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('YOUR CAREER, IN ONE PLACE', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onPrimaryContainer, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 14),
                        Text('Find the work\nthat fits you.', style: Theme.of(context).textTheme.displayMedium?.copyWith(color: scheme.onPrimaryContainer)),
                        const SizedBox(height: 16),
                        Text(
                          'Discover government and private opportunities, check requirements, prepare your resume and stay on top of every application.',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: scheme.onPrimaryContainer.withValues(alpha: .82)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedBuilder(
                    animation: store,
                    builder: (context, _) => DisplayPictures(
                      size: Size(bounds.maxWidth, 310),
                      dpAnimation: reduceMotion ? const AlwaysStoppedAnimation(1) : fade,
                      listings: store.jobs,
                      loading: store.loading,
                      onRefresh: store.refresh,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: const [
                      _TrustChip(Icons.link_outlined, 'Verified-link checks'),
                      _TrustChip(Icons.description_outlined, 'Local resume tools'),
                      _TrustChip(Icons.notifications_none, 'Useful alerts'),
                    ],
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: start,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Set up my career space'),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'No sign-in required. Browse first and complete your profile progressively.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (reduceMotion) return Scaffold(body: body);
    return Scaffold(body: FadeTransition(opacity: fade, child: SlideTransition(position: rise, child: body)));
  }
}

class _TrustChip extends StatelessWidget {
  const _TrustChip(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Chip(
        avatar: Icon(icon, size: 18),
        label: Text(label),
        visualDensity: VisualDensity.compact,
      );
}
