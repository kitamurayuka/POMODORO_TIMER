class StatsService {
  int _completedSessions = 0;
  int _totalWorkTime = 0;

  Future<void> addCompletedSession(int workMinutes) async {
    _completedSessions++;
    _totalWorkTime += workMinutes;
  }

  Future<Map<String, int>> getStats() async {
    return {
      'sessions': _completedSessions,
      'totalMinutes': _totalWorkTime,
    };
  }
}