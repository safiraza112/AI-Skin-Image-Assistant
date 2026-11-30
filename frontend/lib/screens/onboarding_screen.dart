import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

class _Slide {
  final IconData icon;
  final String badge;
  final String title;
  final String desc;
  const _Slide(this.icon, this.badge, this.title, this.desc);
}

const List<_Slide> _slides = [
  _Slide(
    Icons.auto_awesome_rounded,
    'Step 1 of 3 • Computer Vision AI',
    'Preliminary Skin Screening in Seconds',
    'Powered by Deep Learning CNNs trained on dermatological datasets (HAM10000 & ISIC) to identify common skin patterns early.',
  ),
  _Slide(
    Icons.camera_alt_rounded,
    'Step 2 of 3 • Macro Capture Guide',
    'Clear Lighting, Better AI Accuracy',
    'Use bright natural light, keep your camera 10–15 cm away, and center the skin lesion inside the viewfinder frame.',
  ),
  _Slide(
    Icons.shield_outlined,
    'Step 3 of 3 • Clinical Privacy',
    'Private & Dermatologist-Aligned',
    'Your scan history stays on this device. Receive confidence scores, self-care steps, and clear guidance on when to visit a doctor.',
  ),
];

/// Screen 1: 3-slide onboarding carousel + mandatory medical disclaimer gate.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _index = 0;
  bool _accepted = false;
  bool _launching = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(index, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  void _next() {
    if (_index < _slides.length - 1) {
      _goTo(_index + 1);
    } else {
      showAppSnack(context, 'Please review & accept the disclaimer below', warning: true);
    }
  }

  Future<void> _launch() async {
    if (!_accepted) {
      showAppSnack(context, 'Please tick the medical disclaimer checkbox first.', warning: true);
      return;
    }
    if (_launching) return;
    setState(() => _launching = true);
    await SettingsService.setDisclaimerAccepted(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => const LoginScreen(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.teal700, AppColors.teal800, AppColors.slate950],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 40),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      children: [
                        _topBar(),
                        const SizedBox(height: 16),
                        _carousel(),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _disclaimerCard(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.op(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.op(0.2)),
          ),
          child: Text('SMI UNIVERSITY AI HEALTH', style: AppText.caps(size: 10, color: AppColors.teal100)),
        ),
        const Spacer(),
        TextButton(
          onPressed: () => _goTo(_slides.length - 1),
          child: Text('Skip Intro', style: AppText.body(size: 11, weight: FontWeight.w600, color: AppColors.teal200)),
        ),
      ],
    );
  }

  Widget _carousel() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.op(0.10),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.op(0.15)),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 250,
            child: PageView.builder(
              controller: _pageController,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final s = _slides[i];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.teal400.op(0.2),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.teal300.op(0.3)),
                      ),
                      child: Icon(s.icon, color: AppColors.teal200, size: 24),
                    ),
                    const SizedBox(height: 14),
                    Text(s.badge.toUpperCase(), style: AppText.caps(size: 10, color: AppColors.teal300)),
                    const SizedBox(height: 4),
                    Text(s.title, style: AppText.display(size: 20, color: Colors.white, height: 1.25)),
                    const SizedBox(height: 8),
                    Text(s.desc, style: AppText.body(size: 12, color: AppColors.teal100.op(0.85), height: 1.55)),
                  ],
                );
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.op(0.1)))),
            child: Row(
              children: [
                ...List.generate(
                  _slides.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.only(right: 6),
                    width: i == _index ? 24 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _index ? AppColors.teal300 : Colors.white.op(0.3),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                const Spacer(),
                Opacity(
                  opacity: _index == 0 ? 0.3 : 1,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _index == 0 ? null : () => _goTo(_index - 1),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(color: Colors.white.op(0.1), shape: BoxShape.circle),
                      child: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 18),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: AppColors.teal500,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _next,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_index == _slides.length - 1 ? 'Ready' : 'Next',
                              style: AppText.body(size: 11, weight: FontWeight.w700, color: AppColors.slate950)),
                          const SizedBox(width: 4),
                          Icon(
                            _index == _slides.length - 1 ? Icons.check_rounded : Icons.arrow_forward_rounded,
                            size: 14,
                            color: AppColors.slate950,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _disclaimerCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: Colors.black.op(0.3), blurRadius: 30, offset: const Offset(0, 12))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: AppColors.amber100, borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.amber600),
              ),
              const SizedBox(width: 8),
              Text('CLINICAL & MEDICAL DISCLAIMER',
                  style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.amber600)),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: AppText.body(size: 11, height: 1.55),
              children: [
                const TextSpan(text: 'This AI Skin Image Assistant provides '),
                TextSpan(
                  text: 'preliminary educational screening only',
                  style: AppText.body(size: 11, weight: FontWeight.w700, color: AppColors.slate800),
                ),
                const TextSpan(
                  text: '. It does not diagnose skin diseases or prescribe medication. Always consult a qualified dermatologist.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: AppColors.slate50,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _accepted = !_accepted),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _accepted ? AppColors.teal400 : AppColors.slate200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: _accepted,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) => setState(() => _accepted = v ?? false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'I acknowledge that AI insights are preliminary guidance and not a substitute for professional medical care.',
                        style: AppText.body(size: 11, weight: FontWeight.w500, color: AppColors.slate700, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal600,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: _launch,
              child: _launching
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Launch Skin Assistant',
                            style: AppText.body(size: 12, weight: FontWeight.w700, color: Colors.white)),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
