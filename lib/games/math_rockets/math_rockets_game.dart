import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import '../../core/game_models.dart';
import '../../core/sound_engine.dart';
import '../../core/storage.dart';
import '../../core/widgets/confetti_overlay.dart';
import '../../core/widgets/difficulty_bar.dart';
import '../../core/widgets/game_scaffold.dart';

class MathRocketsGame extends StatefulWidget {
  const MathRocketsGame({super.key});

  @override
  State<MathRocketsGame> createState() => _MathRocketsGameState();
}

class _MathQuestion {
  const _MathQuestion({
    required this.prompt,
    required this.answer,
    required this.choices,
    this.dotA,
    this.dotB,
    this.isAdd = true,
  });

  final String prompt;
  final int answer;
  final List<int> choices;
  final int? dotA;
  final int? dotB;
  final bool isAdd;
}

class _MathRocketsGameState extends State<MathRocketsGame> {
  static const _gameId = 'math_rockets';
  static const _missionGoal = 10;

  final FocusNode _focusNode = FocusNode();
  final math.Random _rng = math.Random();

  Difficulty _difficulty = Difficulty.easy;
  late _MathQuestion _question;
  int _score = 0;
  int _bestScore = 0;
  int _streak = 0;
  int _fuel = 0;
  int _missions = 0;
  int _confettiKey = 0;

  int? _pickedChoice;
  bool? _pickedCorrect;
  bool _missionLaunched = false;
  Timer? _nextTimer;

  @override
  void initState() {
    super.initState();
    _bestScore = PlayBoxStorage.instance.getBestScore(_gameId);
    _nextQuestion();
  }

  @override
  void dispose() {
    _nextTimer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  void _resetSession() {
    _nextTimer?.cancel();
    setState(() {
      _score = 0;
      _streak = 0;
      _fuel = 0;
      _missionLaunched = false;
      _pickedChoice = null;
      _pickedCorrect = null;
    });
    _nextQuestion();
  }

  void _nextQuestion() {
    _question = _generateQuestion(_difficulty);
    setState(() {
      _pickedChoice = null;
      _pickedCorrect = null;
    });
  }

  _MathQuestion _generateQuestion(Difficulty diff) {
    late String prompt;
    late int answer;
    int? dotA;
    int? dotB;
    bool isAdd = true;

    switch (diff) {
      case Difficulty.easy:
        if (_rng.nextBool()) {
          final a = 1 + _rng.nextInt(10);
          final b = 1 + _rng.nextInt(10);
          answer = a + b;
          prompt = '$a + $b = ?';
          if (a <= 9 && b <= 9) {
            dotA = a;
            dotB = b;
            isAdd = true;
          }
        } else {
          final a = 4 + _rng.nextInt(15);
          final b = 1 + _rng.nextInt(a);
          answer = a - b;
          prompt = '$a − $b = ?';
          if (a <= 12) {
            dotA = a;
            dotB = b;
            isAdd = false;
          }
        }
      case Difficulty.normal:
        final kind = _rng.nextInt(3);
        if (kind == 0) {
          final a = 12 + _rng.nextInt(45);
          final b = 5 + _rng.nextInt(38);
          answer = a + b;
          prompt = '$a + $b = ?';
        } else if (kind == 1) {
          final a = 25 + _rng.nextInt(65);
          final b = 5 + _rng.nextInt(a - 4);
          answer = a - b;
          prompt = '$a − $b = ?';
        } else {
          final a = 2 + _rng.nextInt(9);
          final b = 2 + _rng.nextInt(9);
          answer = a * b;
          prompt = '$a × $b = ?';
        }
      case Difficulty.hard:
        final kind = _rng.nextInt(4);
        if (kind == 0) {
          final a = 4 + _rng.nextInt(9);
          final b = 4 + _rng.nextInt(9);
          answer = a * b;
          prompt = '$a × $b = ?';
        } else if (kind == 1) {
          final b = 3 + _rng.nextInt(10);
          final q = 3 + _rng.nextInt(10);
          final dividend = b * q;
          answer = q;
          prompt = '$dividend ÷ $b = ?';
        } else if (kind == 2) {
          // Missing factor: ? × b = product
          final a = 3 + _rng.nextInt(10);
          final b = 3 + _rng.nextInt(10);
          answer = a;
          prompt = '? × $b = ${a * b}';
        } else {
          // Missing addend: a + ? = sum
          final a = 18 + _rng.nextInt(45);
          final b = 12 + _rng.nextInt(45);
          answer = b;
          prompt = '$a + ? = ${a + b}';
        }
    }

    final choices = <int>{answer};
    final offsets = [-10, -5, -3, -2, -1, 1, 2, 3, 5, 10, -4, 4, 6, -6];
    offsets.shuffle(_rng);
    for (final off in offsets) {
      if (choices.length >= 4) break;
      final candidate = answer + off;
      if (candidate >= 0) choices.add(candidate);
    }
    var extra = 1;
    while (choices.length < 4) {
      choices.add(answer + extra++);
    }
    final list = choices.toList()..shuffle(_rng);

    return _MathQuestion(
      prompt: prompt,
      answer: answer,
      choices: list,
      dotA: dotA,
      dotB: dotB,
      isAdd: isAdd,
    );
  }

  void _selectChoice(int value) {
    if (_pickedCorrect == true || _missionLaunched) return;

    if (value == _question.answer) {
      _streak += 1;
      _fuel += 1;
      _score += 10 + math.min(20, _streak * 2);
      if (_score > _bestScore) {
        _bestScore = _score;
        PlayBoxStorage.instance.recordHighScore(_gameId, _score);
      }

      setState(() {
        _pickedChoice = value;
        _pickedCorrect = true;
      });

      if (_fuel >= _missionGoal) {
        _missions += 1;
        _confettiKey += 1;
        _missionLaunched = true;
        PlayBoxStorage.instance.addStars(
          _gameId,
          _difficulty == Difficulty.hard ? 3 : 2,
        );
        SoundEngine.instance.playWin();
      } else {
        SoundEngine.instance.playMatch();
        _nextTimer?.cancel();
        _nextTimer = Timer(const Duration(milliseconds: 520), () {
          if (mounted) _nextQuestion();
        });
      }
    } else {
      _streak = 0;
      SoundEngine.instance.playWrong();
      setState(() {
        _pickedChoice = value;
        _pickedCorrect = false;
      });
    }
  }

  void _continueNextMission() {
    setState(() {
      _fuel = 0;
      _missionLaunched = false;
    });
    _nextQuestion();
  }

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    if (_missionLaunched &&
        (event.logicalKey == LogicalKeyboardKey.space ||
            event.logicalKey == LogicalKeyboardKey.enter)) {
      _continueNextMission();
      return;
    }
    final idx = switch (event.logicalKey) {
      LogicalKeyboardKey.digit1 => 0,
      LogicalKeyboardKey.digit2 => 1,
      LogicalKeyboardKey.digit3 => 2,
      LogicalKeyboardKey.digit4 => 3,
      _ => -1,
    };
    if (idx >= 0 && idx < _question.choices.length) {
      _selectChoice(_question.choices[idx]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: GameScaffold(
        title: 'Matematik-raket',
        accentColor: const Color(0xFF8338EC),
        darkBackground: true,
        onRestart: _resetSession,
        trailing: [
          StatPill(
            icon: Icons.local_fire_department_rounded,
            label: '$_streak',
            color: const Color(0xFFFF9F1C),
            dark: true,
          ),
          const SizedBox(width: 6),
          StatPill(
            icon: Icons.star_rounded,
            label: '$_score',
            color: AppTheme.sunny,
            dark: true,
          ),
        ],
        body: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Column(
                    children: [
                      DifficultyBar(
                        selected: _difficulty,
                        accentColor: const Color(0xFF8338EC),
                        dark: true,
                        labels: const {
                          Difficulty.easy: 'Begynder (6+)',
                          Difficulty.normal: 'Udforsker (8+)',
                          Difficulty.hard: 'Mester (10+)',
                        },
                        onChanged: (d) {
                          _difficulty = d;
                          _resetSession();
                        },
                      ),
                      const SizedBox(height: 14),
                      // Rocket fuel progress bar
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            const Text('🚀', style: TextStyle(fontSize: 24)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: double.infinity,
                                    child: Wrap(
                                      spacing: 10,
                                      runSpacing: 2,
                                      alignment: WrapAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Raketbrændstof: $_fuel / $_missionGoal',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          'Opsendelser: $_missions  •  Rekord: $_bestScore',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.72),
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: LinearProgressIndicator(
                                      value: _fuel / _missionGoal,
                                      minHeight: 11,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.14),
                                      valueColor: const AlwaysStoppedAnimation(
                                        Color(0xFF06D6A0),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      // Question card
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF232946), Color(0xFF1A1F38)],
                            ),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                              width: 2,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _question.prompt,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 46,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              if (_question.dotA != null &&
                                  _question.dotB != null) ...[
                                const SizedBox(height: 16),
                                _VisualDotHelper(
                                  a: _question.dotA!,
                                  b: _question.dotB!,
                                  isAdd: _question.isAdd,
                                ),
                              ],
                              const SizedBox(height: 24),
                              // 2x2 answer grid
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _question.choices.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 2.1,
                                ),
                                itemBuilder: (context, i) {
                                  final choice = _question.choices[i];
                                  final isPicked = _pickedChoice == choice;
                                  Color bg = const Color(0xFF31395E);
                                  if (isPicked && _pickedCorrect == true) {
                                    bg = const Color(0xFF06D6A0);
                                  } else if (isPicked &&
                                      _pickedCorrect == false) {
                                    bg = const Color(0xFFEF476F);
                                  }
                                  return Material(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(20),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(20),
                                      onTap: () => _selectChoice(choice),
                                      child: Center(
                                        child: Text(
                                          '$choice',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 30,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_missionLaunched)
              Container(
                color: Colors.black.withValues(alpha: 0.65),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.all(28),
                    constraints: const BoxConstraints(maxWidth: 360),
                    decoration: BoxDecoration(
                      color: const Color(0xFF232946),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: const Color(0xFF06D6A0),
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🚀✨', style: TextStyle(fontSize: 54)),
                        const SizedBox(height: 8),
                        const Text(
                          'Afsted mod rummet!',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Mission nr. $_missions fuldført! Point: $_score',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFFFD166),
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: _continueNextMission,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF06D6A0),
                            foregroundColor: const Color(0xFF13182B),
                          ),
                          icon: const Icon(Icons.rocket_launch_rounded),
                          label: const Text('Næste mission!'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ConfettiOverlay(burstKey: _confettiKey),
          ],
        ),
      ),
    );
  }
}

class _VisualDotHelper extends StatelessWidget {
  const _VisualDotHelper({
    required this.a,
    required this.b,
    required this.isAdd,
  });

  final int a;
  final int b;
  final bool isAdd;

  @override
  Widget build(BuildContext context) {
    Widget dot(Color c, {bool crossed = false}) {
      return Container(
        width: 14,
        height: 14,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: crossed ? c.withValues(alpha: 0.25) : c,
          shape: BoxShape.circle,
          border: crossed
              ? Border.all(color: const Color(0xFFEF476F), width: 1.5)
              : null,
        ),
      );
    }

    if (isAdd) {
      return Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          Wrap(
            children: List.generate(a, (_) => dot(const Color(0xFF38BDF8))),
          ),
          const Text(
            '+',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          Wrap(
            children: List.generate(b, (_) => dot(const Color(0xFFFFD166))),
          ),
        ],
      );
    }

    return Wrap(
      alignment: WrapAlignment.center,
      children: List.generate(a, (i) {
        final removed = i >= a - b;
        return dot(const Color(0xFF38BDF8), crossed: removed);
      }),
    );
  }
}
