import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../models/timer_state.dart';
import '../services/stats_service.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  static const int workTime = 25 * 60;
  static const int shortBreakTime = 5 * 60;
  static const int longBreakTime = 15 * 60;

  TimerMode _mode = TimerMode.work;
  int _remainingSeconds = workTime;
  bool _isRunning = false;
  int _completedSessions = 0;
  Timer? _timer;
  bool _isSoundEnabled = true;

  final StatsService _statsService = StatsService();
  final AudioPlayer _musicPlayer = AudioPlayer();
  final AudioPlayer _soundPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _loadStats();
    _setupMusicLoop();
  }

 void _setupMusicLoop() {
    _musicPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _musicPlayer.seek(Duration.zero);
        _musicPlayer.play();
      }
    });
  }

  Future<void> _loadStats() async {
    final stats = await _statsService.getStats();
    setState(() {
      _completedSessions = stats['sessions'] ?? 0;
    });
  }

  String _getMusicFile() {
    switch (_mode) {
      case TimerMode.work:
        return 'assets/music/work.mp3';
      case TimerMode.shortBreak:
        return 'assets/music/break.mp3';
      case TimerMode.longBreak:
        return 'assets/music/relax.mp3';
    }
  }

  Future<void> _startMusic() async {
    try {
      await _musicPlayer.stop();
      await _musicPlayer.setAsset(_getMusicFile());
      await _musicPlayer.setLoopMode(LoopMode.one); // Зацикливание одного трека
      await _musicPlayer.play();
      _updateVolume();
    } catch (e) {
      print('Ошибка музыки: $e');
    }
  }

  Future<void> _stopMusic() async {
    try {
      await _musicPlayer.stop();
    } catch (e) {
      print('Ошибка остановки: $e');
    }
  }

  void _updateVolume() {
    _musicPlayer.setVolume(_isSoundEnabled ? 1.0 : 0.0);
  }

  void _toggleSound() {
    setState(() {
      _isSoundEnabled = !_isSoundEnabled;
      _updateVolume();
    });
  }

  Future<void> _playFinishSound() async {
    try {
      await _soundPlayer.stop();
      await _soundPlayer.setAsset('assets/music/finish.mp3');
      _soundPlayer.setVolume(_isSoundEnabled ? 1.0 : 0.0);
      await _soundPlayer.play();
    } catch (e) {
      // Игнорируем
    }
  }

  void _startTimer() {
    if (_isRunning) return; // Защита от двойного запуска
    
    _startMusic();
    
    setState(() {
      _isRunning = true;
    });
    
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_remainingSeconds > 1) {
          _remainingSeconds--;
        } else {
          timer.cancel();
          _onTimerFinished();
        }
      });
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    _stopMusic();
    setState(() {
      _isRunning = false;
    });
  }

  void _resetTimer() {
    _timer?.cancel();
    _stopMusic();
    setState(() {
      _isRunning = false;
      _remainingSeconds = _getTimeForMode(_mode);
    });
  }

  void _switchMode(TimerMode mode) {
    if (_mode == mode && !_isRunning) return; // Не перезапускать тот же режим
    
    _timer?.cancel();
    _stopMusic();
    
    setState(() {
      _mode = mode;
      _isRunning = false;
      _remainingSeconds = _getTimeForMode(mode);
    });
  }

  int _getTimeForMode(TimerMode mode) {
    switch (mode) {
      case TimerMode.work:
        return workTime;
      case TimerMode.shortBreak:
        return shortBreakTime;
      case TimerMode.longBreak:
        return longBreakTime;
    }
  }

  String _getModeName(TimerMode mode) {
    switch (mode) {
      case TimerMode.work:
        return 'Работа';
      case TimerMode.shortBreak:
        return 'Короткий перерыв';
      case TimerMode.longBreak:
        return 'Длинный перерыв';
    }
  }

  Color _getModeColor(TimerMode mode) {
    switch (mode) {
      case TimerMode.work:
        return Colors.red;
      case TimerMode.shortBreak:
        return Colors.orange;
      case TimerMode.longBreak:
        return Colors.green;
    }
  }

  IconData _getModeIcon(TimerMode mode) {
    switch (mode) {
      case TimerMode.work:
        return Icons.work;
      case TimerMode.shortBreak:
        return Icons.coffee;
      case TimerMode.longBreak:
        return Icons.beach_access;
    }
  }

  void _onTimerFinished() async {
    await _stopMusic();
    _playFinishSound();
    
    if (_mode == TimerMode.work) {
      await _statsService.addCompletedSession(25);
      await _loadStats();
    }

    setState(() {
      _isRunning = false;
      _remainingSeconds = _getTimeForMode(_mode);
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(_getModeIcon(_mode), color: Colors.white),
              const SizedBox(width: 10),
              Text('${_getModeName(_mode)} завершен!'),
            ],
          ),
          backgroundColor: _getModeColor(_mode),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final modeColor = _getModeColor(_mode);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pomodoro Timer'),
        centerTitle: true,
        backgroundColor: modeColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [modeColor.withOpacity(0.1), Colors.white],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Статистика
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(color: Colors.grey.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 3)),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem(Icons.check_circle, '$_completedSessions', 'помидоров', Colors.red),
                      Container(width: 1, height: 40, color: Colors.grey[300]),
                      _buildStatItem(Icons.timer, '${_completedSessions * 25}', 'минут', Colors.blue),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                
                // Режимы
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildModeButton(TimerMode.work, 'Работа', Icons.work),
                    const SizedBox(width: 8),
                    _buildModeButton(TimerMode.shortBreak, 'Перерыв', Icons.coffee),
                    const SizedBox(width: 8),
                    _buildModeButton(TimerMode.longBreak, 'Отдых', Icons.beach_access),
                  ],
                ),
                const SizedBox(height: 50),
                
                // Круговой таймер
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 280,
                      height: 280,
                      child: CircularProgressIndicator(
                        value: _isRunning 
                            ? (_remainingSeconds / _getTimeForMode(_mode))
                            : 1.0,
                        strokeWidth: 15,
                        backgroundColor: Colors.grey[200],
                        valueColor: AlwaysStoppedAnimation<Color>(modeColor),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatTime(_remainingSeconds),
                          style: TextStyle(
                            fontSize: 64,
                            fontWeight: FontWeight.bold,
                            color: _isRunning ? modeColor : Colors.grey[700],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            color: modeColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _getModeName(_mode),
                            style: TextStyle(fontSize: 16, color: modeColor, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 50),
                
                // Кнопки
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton(
                      onPressed: _isRunning ? _pauseTimer : _startTimer,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: modeColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_isRunning ? Icons.pause : Icons.play_arrow, size: 28),
                          const SizedBox(width: 8),
                          Text(_isRunning ? 'Пауза' : 'Старт', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    if (_isRunning) ...[
                      const SizedBox(width: 20),
                      OutlinedButton(
                        onPressed: _resetTimer,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.grey[700],
                          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.refresh),
                            SizedBox(width: 8),
                            Text('Сброс', style: TextStyle(fontSize: 18)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                
                // Звук
                IconButton(
                  onPressed: _toggleSound,
                  icon: Icon(
                    _isSoundEnabled ? Icons.volume_up : Icons.volume_off,
                    size: 36,
                    color: modeColor,
                  ),
                ),
                if (_isRunning)
                  Text(
                    _isSoundEnabled ? '🔊 Звук включен' : '🔇 Звук выключен',
                    style: TextStyle(color: modeColor, fontSize: 13),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeButton(TimerMode mode, String label, IconData icon) {
    final isActive = _mode == mode;
    final color = _getModeColor(mode);

    return GestureDetector(
      onTap: () => _switchMode(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? color : Colors.white,
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: isActive ? color : Colors.grey[300]!, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: isActive ? Colors.white : Colors.grey[600]),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.grey[600],
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(IconData icon, String value, String label, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _musicPlayer.dispose();
    _soundPlayer.dispose();
    super.dispose();
  }
}