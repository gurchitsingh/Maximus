// Lesson reader (DESIGN_SPEC 9.3.1, 9.3.2, 7.22, 7.21; FLOW 5). The topic
// bar comes from TopicShell. Previous/next swap the page in place so Back
// returns to where the topic was opened from (usually the journey map).
// A lesson counts as read only once its end is reached: a v2 lesson is 2 pages
// side by side (swipe or the round buttons), read when page 2 is reached; a v1
// lesson is one page from its body, read when scrolled to the bottom.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/util/haptics.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../../domain/markdown_lite.dart';
import '../ideas/ideas.dart';
import '../ideas/lesson_end.dart';
import '../quiz/title_quizzes.dart';
import '../shared/title_visuals.dart';
import 'finish_overlay.dart';
import 'lesson_body.dart';
import 'lesson_page.dart';
import 'read_aloud.dart';

/// Max's line before a lesson starts. Off in tests that count screens.
final lessonIntroProvider = Provider<bool>((_) => true);

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({
    super.key,
    required this.titleId,
    required this.lessonId,
    this.page,
  });

  final String titleId;
  final String lessonId;

  /// Page of a paged lesson to open on, from 1. Null opens page 1.
  final int? page;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  // Read in initState, not lazily: dispose must never touch ref.
  late final ReadAloudController _tts;
  String? _opened;

  @override
  void initState() {
    super.initState();
    _tts = ref.read(readAloudProvider.notifier);
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  void _markOpened(Lesson lesson) {
    if (_opened == lesson.id) return;
    _opened = lesson.id;
    // After the frame: never write to the database during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(userStateRepositoryProvider).openLesson(lesson);
    });
  }

  void _goTo(Lesson l) {
    _tts.stop();
    context.pushReplacement(
      AppRoute.reader.location({'titleId': l.titleId, 'lessonId': l.id}),
    );
  }

  Future<void> _next(TitleDetail d, Lesson lesson) async {
    await _tts.stop();
    if (!mounted) return;
    // Paged lessons buzz on reaching page 2; unpaged ones on leaving.
    if (!lesson.paged) MxHaptics.lessonDone();
    final i = d.lessons.indexWhere((l) => l.id == lesson.id);
    if (ideaOf(d, lesson) case final idea?) {
      final pair = d.lessonPairs[lesson.id] ?? 0;
      final endOfPair =
          i + 1 == d.lessons.length ||
          d.lessonPairs[d.lessons[i + 1].id] != pair;
      final end = await showLessonEnd(
        context,
        idea: idea,
        practice: endOfPair && d.miniBank(pair).isNotEmpty,
        last: i == d.lessons.length - 1,
      );
      if (!mounted || end == null) return;
      switch (end) {
        case LessonEnd.practise:
          context.pushReplacement(
            AppRoute.journeyQuiz.location({
              'titleId': d.id,
              'quiz': miniQuizKey(pair),
            }),
          );
          return;
        case LessonEnd.journey:
          context.pushReplacement(
            AppRoute.journey.location({'titleId': d.id}),
          );
          return;
        case LessonEnd.next:
          break;
      }
    }
    if (i >= 0 && i < d.lessons.length - 1) {
      _goTo(d.lessons[i + 1]);
      return;
    }
    // Last lesson: celebrate when every lesson is done (FLOW 6). Read drift
    // directly: Riverpod pauses providers whose listeners are off screen.
    final done = await ref
        .read(databaseProvider)
        .userStateDao
        .completedLessonIds(d.id);
    if (!mounted) return;
    final left = d.lessons.where((l) => !done.contains(l.id)).toList();
    if (left.isNotEmpty) {
      final read = done.contains(lesson.id) ? 'Lesson done. ' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            left.length == 1
                ? '${read}One lesson is still unread.'
                : '$read${left.length} lessons are still unread.',
          ),
          action: SnackBarAction(
            label: 'Open it',
            onPressed: () => _goTo(left.first),
          ),
        ),
      );
      return;
    }
    final n = d.lessons.length;
    final choice = await showFinish(
      context: context,
      title: 'Topic finished',
      body:
          'You read all $n ${n == 1 ? 'lesson' : 'lessons'} of ${d.summary.name}.',
      cover: ref.read(catalogueProvider).value == null
          ? null
          : posterData(d.summary, ref.read(catalogueProvider).value!),
    );
    if (!mounted) return;
    switch (choice) {
      case FinishChoice.finalTest:
        context.pushReplacement(
          AppRoute.journeyQuiz.location({
            'titleId': d.id,
            'quiz': finalQuizKey,
          }),
        );
      case FinishChoice.readAgain:
        _goTo(d.lessons.first);
      case FinishChoice.journey:
        context.pushReplacement(AppRoute.journey.location({'titleId': d.id}));
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(titleDetailProvider(widget.titleId));
    return detail.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(20),
        child: TextSkeleton(lines: 8),
      ),
      error: (_, _) => Column(
        children: [
          const MxPushedTopBar(title: 'Lesson'),
          Expanded(
            child: ErrorState(
              title: 'Not available offline',
              body: 'This title needs a connection the first time.',
              offline: true,
              onRetry: () =>
                  ref.invalidate(titleDetailProvider(widget.titleId)),
            ),
          ),
        ],
      ),
      data: (d) {
        if (d.lessons.isEmpty) {
          return const EmptyState(
            title: 'No lessons yet',
            body: 'This title has no lessons yet.',
          );
        }
        final lesson = d.lesson(widget.lessonId) ?? d.lessons.first;
        _markOpened(lesson);
        return _ReaderBody(
          key: ValueKey(lesson.id),
          detail: d,
          lesson: lesson,
          openPage: widget.page,
          onPrevious: lesson.index > 1
              ? () => _goTo(d.lessons[d.lessons.indexOf(lesson) - 1])
              : null,
          onNext: () => _next(d, lesson),
        );
      },
    );
  }
}

class _ReaderBody extends ConsumerStatefulWidget {
  const _ReaderBody({
    super.key,
    required this.detail,
    required this.lesson,
    required this.onPrevious,
    required this.onNext,
    this.openPage,
  });

  final int? openPage;
  final TitleDetail detail;
  final Lesson lesson;
  final VoidCallback? onPrevious;
  final Future<void> Function() onNext;

  @override
  ConsumerState<_ReaderBody> createState() => _ReaderBodyState();
}

class _ReaderBodyState extends ConsumerState<_ReaderBody> {
  late final PageController _pages;
  int _page = 0;
  Future<void>? _marked;

  /// Max says which lesson this is, then the text comes in.
  bool _intro = false;
  Timer? _introTimer;

  @override
  void initState() {
    super.initState();
    final asked = (widget.openPage ?? 1) - 1;
    if (lesson.paged) _page = asked.clamp(0, lesson.pages.length - 1);
    final readBefore = ref
        .read(titleProgressProvider(lesson.titleId))
        .rows
        .any((r) => r.lessonId == lesson.id && r.completedAt != null);
    _intro =
        lesson.paged &&
        widget.openPage == null &&
        !readBefore &&
        ref.read(lessonIntroProvider);
    if (_intro) {
      _introTimer = Timer(const Duration(milliseconds: 2200), _endIntro);
    }
    // Not kept: a stored scroll position must not override the asked page.
    _pages = PageController(initialPage: _page, keepPage: false);
    // onPageChanged does not fire for the initial page. After the frame:
    // never write to the database during build.
    if (_page > 0 || lesson.pages.length == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onPage(_page, opened: true);
      });
    }
  }

  void _endIntro() {
    _introTimer?.cancel();
    if (mounted && _intro) setState(() => _intro = false);
  }

  TitleDetail get detail => widget.detail;
  Lesson get lesson => widget.lesson;

  @override
  void dispose() {
    _introTimer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  /// [opened]: the screen started on this page, so nothing was finished.
  void _onPage(int i, {bool opened = false}) {
    setState(() => _page = i);
    // Reaching the last page marks the lesson read (LESSON_FORMAT 5.3).
    if (i == lesson.pages.length - 1) _markRead(opened: opened);
  }

  void _markRead({bool opened = false}) {
    if (_marked == null && !opened && lesson.paged) MxHaptics.lessonDone();
    _marked ??= ref.read(userStateRepositoryProvider).completeLesson(lesson);
  }

  /// A single-page lesson is read once its bottom is on screen, whether the
  /// reader scrolled there or it fits without scrolling.
  bool _checkEnd(ScrollMetrics m) {
    if (m.axis == Axis.vertical && m.extentAfter <= 24) _markRead();
    return false;
  }

  Future<void> _showPage(int i) async {
    if (MxMotion.reduced(context)) {
      _pages.jumpToPage(i);
    } else {
      await _pages.animateToPage(
        i,
        duration: const Duration(milliseconds: 250),
        curve: MxMotion.standard,
      );
    }
    // jumpToPage and a cut-short animation may skip onPageChanged.
    if (mounted && _page != i) _onPage(i);
  }

  Future<void> _next() async {
    // The arrow turns the page first, so a lesson is never left half read.
    if (lesson.paged && _page < lesson.pages.length - 1) {
      await _showPage(_page + 1);
      return;
    }
    await _marked;
    await widget.onNext();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final t = detail.summary;
    final n = detail.lessons.length;
    final isLast = lesson.index >= detail.lessons.last.index;

    final settings = ref.watch(settingsMapProvider).value ?? const {};
    final speed = double.tryParse(settings['voice_speed'] ?? '') ?? 1.0;
    final playing = ref.watch(readAloudProvider) == lesson.id;
    final spoken = lesson.paged
        ? pagedSpeech(lesson)
        : '${lesson.heading}.\n'
              '${lesson.readAloudText ?? plainText(parseMarkdownLite(lesson.body))}';

    final hero = detail.image(
      lesson.imageIds.isEmpty ? null : lesson.imageIds.first,
    );

    final onLastPage = !lesson.paged || _page >= lesson.pages.length - 1;
    final top = MxFocusBar(
      title: lesson.heading,
      subtitle: 'Lesson ${lesson.index} of $n',
      onClose: () => context.pop(),
      actions: [
        RoundButton(
          icon: MxIcons.chat,
          label: 'Ask about this lesson',
          onPressed: () {
            _endIntro();
            context.push(AppRoute.chat.location({'titleId': t.id}));
          },
        ),
      ],
    );
    if (_intro) {
      return Column(
        children: [
          top,
          Expanded(
            child: _Intro(lesson: lesson, onStart: _endIntro),
          ),
        ],
      );
    }
    return Column(
      children: [
        top,
        if (lesson.paged)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: PagesBar(page: _page, count: lesson.pages.length),
          ),
        if (lesson.paged) ...[
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: _onPage,
              children: [
                for (var i = 0; i < lesson.pages.length; i++)
                  SingleChildScrollView(
                    key: PageStorageKey('${lesson.id}.p$i'),
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    child: LessonPageContent(
                      detail: detail,
                      lesson: lesson,
                      page: lesson.pages[i],
                      leadIn: i == 0,
                      showSources: i == lesson.pages.length - 1,
                    ),
                  ),
              ],
            ),
          ),
        ] else
          Expanded(
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) => _checkEnd(n.metrics),
              child: NotificationListener<ScrollUpdateNotification>(
                onNotification: (n) => _checkEnd(n.metrics),
                child: SingleChildScrollView(
                  key: PageStorageKey(lesson.id),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (hero != null)
                        LessonImage(detail: detail, image: hero, height: 210)
                      else
                        ClipRRect(
                          borderRadius: BorderRadius.circular(MxRadius.card),
                          child: SizedBox(
                            height: 210,
                            child: TitleArt(data: titleArt(t, detail.image)),
                          ),
                        ),
                      const SizedBox(height: 18),
                      LessonBody(detail: detail, lesson: lesson),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        _Controls(
          playing: playing,
          previousLabel: _page > 0 ? 'Previous page' : 'Previous lesson',
          onPrevious: _page > 0 ? () => _showPage(_page - 1) : widget.onPrevious,
          nextLabel: !onLastPage
              ? 'Next page'
              : (isLast ? 'Finish lesson' : 'Next lesson'),
          onNext: _next,
          onPlay: () => ref
              .read(readAloudProvider.notifier)
              .toggle(
                lessonId: lesson.id,
                text: spoken,
                speed: speed,
                voiceName: settings['voice_name'],
              ),
        ),
      ],
    );
  }
}

/// Back, on and Listen, three round buttons at the foot of a lesson.
class _Controls extends StatelessWidget {
  const _Controls({
    required this.playing,
    required this.previousLabel,
    required this.onPrevious,
    required this.nextLabel,
    required this.onNext,
    required this.onPlay,
  });

  final bool playing;
  final String previousLabel;
  final VoidCallback? onPrevious;
  final String nextLabel;
  final VoidCallback onNext;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
        children: [
          RoundButton(
            icon: MxIcons.chevronLeft,
            label: previousLabel,
            diameter: 54,
            fill: c.surfaceRaised,
            onPressed: onPrevious,
          ),
          const SizedBox(width: 10),
          RoundButton(
            icon: MxIcons.chevronRight,
            label: nextLabel,
            diameter: 54,
            fill: c.accent,
            color: c.onAccent,
            onPressed: onNext,
          ),
          const Spacer(),
          RoundButton(
            icon: playing ? MxIcons.pause : MxIcons.play,
            label: playing ? 'Pause reading' : 'Listen to this lesson',
            diameter: 54,
            fill: playing ? c.accentContainer : c.surfaceRaised,
            color: playing ? c.accentText : c.text,
            onPressed: onPlay,
          ),
        ],
      ),
    );
  }
}

/// "Lesson 4: Cleisthenes reforms Athens. Let's go." Tap, or wait.
class _Intro extends StatelessWidget {
  const _Intro({required this.lesson, required this.onStart});

  final Lesson lesson;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    hint: 'Starts the lesson',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onStart,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 90),
          child: MaxSays(
            MaxPose.read,
            height: 112,
            child: Text(
              "Lesson ${lesson.index}: ${lesson.heading}. Let's go.",
              style: MxText.rowTitleL.copyWith(
                fontSize: 18,
                height: 1.4,
                color: context.mx.text,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lessons list sheet (DESIGN_SPEC 11.7 default): every lesson with its
/// state; tap opens it.
Future<void> showLessonsList(
  BuildContext context,
  WidgetRef ref,
  TitleDetail detail,
  String currentId,
) {
  final router = GoRouter.of(context);
  return showMxBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    // The sheet watches progress itself: it is on screen, so never paused.
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final c = ctx.mx;
        final rows =
            ref.watch(progressProvider).value ?? const <LessonProgressRow>[];
        final done = {
          for (final r in rows)
            if (r.titleId == detail.id && r.completedAt != null) r.lessonId,
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              detail.summary.name,
              style: MxText.emptyTitle.copyWith(color: c.text),
            ),
            const SizedBox(height: 4),
            Text(
              '${done.length} of ${detail.lessons.length} read',
              style: MxText.sub.copyWith(color: c.textMuted),
            ),
            const SizedBox(height: 12),
            for (final l in detail.lessons)
              _LessonRow(
                lesson: l,
                done: done.contains(l.id),
                current: l.id == currentId,
                onTap: () {
                  Navigator.of(ctx).pop();
                  if (l.id != currentId) {
                    router.pushReplacement(
                      AppRoute.reader.location({
                        'titleId': l.titleId,
                        'lessonId': l.id,
                      }),
                    );
                  }
                },
              ),
          ],
        );
      },
    ),
  );
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.lesson,
    required this.done,
    required this.current,
    required this.onTap,
  });

  final Lesson lesson;
  final bool done;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final state = done ? 'read' : (current ? 'open now' : 'not read');
    return Semantics(
      button: true,
      selected: current,
      label: 'Lesson ${lesson.index}: ${lesson.heading}, $state',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MxRadius.thumb),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? c.accentOnLight : null,
                  border: Border.all(
                    color: current ? c.accentText : c.divider,
                    width: 2,
                  ),
                ),
                child: done
                    ? MxIcon(MxIcons.check, size: 16, color: c.onAccent)
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${lesson.index}',
                          style: MxText.meta.copyWith(color: c.text),
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  lesson.heading,
                  style: MxText.rowTitle.copyWith(
                    color: current ? c.accentText : c.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${lesson.readingMinutes} min',
                style: MxText.sub.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
