enum TimerMode { work, shortBreak, longBreak }

class TimerState {
  final TimerMode mode;
  final int remainingSeconds;
  final int totalSeconds;
  final bool isRunning;
  final int completedSessions;

  TimerState({
    required this.mode,
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.isRunning,
    required this.completedSessions,
  });

  double get progress => remainingSeconds / totalSeconds;
}