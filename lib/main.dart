import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AudioManager.init();
  runApp(const PingMeApp());
}

// Settings Manager
class AppSettings {
  static double bgmVolume = 0.5;
  static double sfxVolume = 0.7;
  static bool soundEnabled = true;
  static bool musicEnabled = true;
  static bool showFPS = false;
  static bool darkMode = false;
}

// Audio Manager
class AudioManager {
  static AudioPlayer? _bgmPlayer;
  static final List<AudioPlayer> _sfxPlayers = [];
  static int _currentSfxIndex = 0;
  static bool _initialized = false;
  
  // Initialize audio players
  static Future<void> init() async {
    if (_initialized) return;
    
    _bgmPlayer = AudioPlayer();
    await _bgmPlayer!.setPlayerMode(PlayerMode.mediaPlayer);
    
    // Create 5 SFX players untuk avoid delay
    for (int i = 0; i < 5; i++) {
      final player = AudioPlayer();
      await player.setPlayerMode(PlayerMode.lowLatency);
      _sfxPlayers.add(player);
    }
    
    _initialized = true;
    print('✅ AudioManager initialized with ${_sfxPlayers.length} SFX players');
  }
  
  // Play Background Music (loop)
  static Future<void> playBGM(String fileName) async {
    if (!_initialized) await init();
    
    print('🎵 ========== BGM DEBUG START ==========');
    print('🎵 File: $fileName');
    print('🎵 Music enabled: ${AppSettings.musicEnabled}');
    print('🎵 BGM Volume: ${AppSettings.bgmVolume}');
    print('🎵 Player null?: ${_bgmPlayer == null}');
    
    if (!AppSettings.musicEnabled) {
      print('⚠️ Music is disabled in settings');
      print('🎵 ========== BGM DEBUG END ==========');
      return;
    }
    
    if (_bgmPlayer == null) {
      print('❌ BGM Player is null!');
      print('🎵 ========== BGM DEBUG END ==========');
      return;
    }
    
    try {
      // Stop previous
      await _bgmPlayer!.stop();
      print('✅ Previous BGM stopped');
      
      // Set volume
      await _bgmPlayer!.setVolume(AppSettings.bgmVolume);
      print('✅ Volume set to: ${AppSettings.bgmVolume}');
      
      // Set loop mode
      await _bgmPlayer!.setReleaseMode(ReleaseMode.loop);
      print('✅ Release mode set to: loop');
      
      // Play
      await _bgmPlayer!.play(AssetSource('sounds/$fileName'));
      print('✅ Play command executed');
      
      // Wait a bit then check state
      await Future.delayed(Duration(milliseconds: 500));
      final state = _bgmPlayer!.state;
      print('🎵 Player state after 500ms: $state');
      
      // Get duration
      _bgmPlayer!.onDurationChanged.listen((duration) {
        print('🎵 BGM Duration: ${duration.inSeconds}s');
      });
      
      // Listen to position
      _bgmPlayer!.onPositionChanged.listen((position) {
        print('🎵 BGM Position: ${position.inSeconds}s');
      });
      
      // Listen to player state
      _bgmPlayer!.onPlayerStateChanged.listen((state) {
        print('🎵 BGM State changed to: $state');
      });
      
      print('✅ BGM setup complete!');
      print('🎵 ========== BGM DEBUG END ==========');
    } catch (e, stackTrace) {
      print('❌ Error playing BGM: $e');
      print('❌ StackTrace: $stackTrace');
      print('🎵 ========== BGM DEBUG END ==========');
    }
  }
  
  // Play Sound Effect (one shot) - OPTIMIZED
  static Future<void> playSFX(String fileName) async {
    if (!_initialized) await init();
    
    if (!AppSettings.soundEnabled) return;
    
    try {
      // Get next available player
      final player = _sfxPlayers[_currentSfxIndex];
      _currentSfxIndex = (_currentSfxIndex + 1) % _sfxPlayers.length;
      
      // Stop previous sound on this player
      await player.stop();
      
      // Play new sound
      await player.setVolume(AppSettings.sfxVolume);
      await player.play(AssetSource('sounds/$fileName'));
    } catch (e) {
      print('Error playing SFX: $e');
    }
  }
  
  // Stop Background Music
  static Future<void> stopBGM() async {
    if (_bgmPlayer != null) {
      await _bgmPlayer!.stop();
      print('🛑 BGM stopped');
    }
  }
  
  // Update BGM volume
  static void updateBGMVolume(double volume) {
    _bgmPlayer?.setVolume(volume);
  }
  
  // Update SFX volume  
  static void updateSFXVolume(double volume) {
    AppSettings.sfxVolume = volume;
    for (var player in _sfxPlayers) {
      player.setVolume(volume);
    }
  }
  
  // Dispose all players
  static Future<void> dispose() async {
    await _bgmPlayer?.dispose();
    for (var player in _sfxPlayers) {
      await player.dispose();
    }
    _initialized = false;
  }
}

// Model User
class User {
  String username;
  String avatar;
  int totalScore;
  int streak;
  List<String> badges;
  int gamesPlayed;
  int xp;
  int level;

  User({
    required this.username,
    required this.avatar,
    this.totalScore = 0,
    this.streak = 0,
    this.badges = const [],
    this.gamesPlayed = 0,
    this.xp = 0,
    this.level = 1,
  });
  
  int getLevel() => (xp ~/ 100) + 1;
  int getXpForNextLevel() => (level * 100) - xp;
  double getXpProgress() {
    int currentLevelXp = (level - 1) * 100;
    int nextLevelXp = level * 100;
    return (xp - currentLevelXp) / (nextLevelXp - currentLevelXp);
  }
}

class GameRoom {
  final String code;
  final String host;
  List<String> players;
  String level;

  GameRoom({
    required this.code,
    required this.host,
    this.level = 'MEDIUM',
  }) : players = [host];
}

User? currentUser;
List<Map<String, dynamic>> leaderboard = [];
Map<String, GameRoom> activeRooms = {};
String? currentRoomCode;

class QuizPage extends StatefulWidget {
  final String level;
  final int time;
  final bool isSolo;
  final String? roomCode;
  final bool isDaily;
  
  const QuizPage({
    super.key,
    required this.level,
    required this.time,
    required this.isSolo,
    this.roomCode,
    this.isDaily = false,
  });

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  int current = 0;
  int score = 0;
  int timeLeft = 0;
  bool answered = false;
  int? selected;
  Timer? timer;
  late List<Map<String, dynamic>> questions;
  int fiftyFifty = 0;
  int skip = 0;
  int freeze = 0;
  bool isFrozen = false;
  bool isPaused = false;
  List<int> hiddenAnswers = [];
  List<int> skillDropQuestions = [];
  List<Map<String, dynamic>> wrongAnswers = []; // Track jawaban salah

  @override
  void initState() {
    super.initState();
    questions = _getQuestions();
    questions.shuffle(Random());
    timeLeft = widget.time;
    _setupSkillDrops();
    _startTimer();
    // AudioManager.playBGM('bgm_quiz.mp3'); // UNCOMMENT setelah AudioManager aktif
  }

  void _setupSkillDrops() {
    Random rnd = Random();
    // PASTI dapat TEPAT 3 skill drops
    Set<int> drops = {};
    int maxDrops = 3;
    
    // Pastikan ga lebih dari jumlah soal - 1 (soal pertama ga ada drop)
    if (questions.length <= 4) {
      maxDrops = questions.length - 1;
    }
    
    while (drops.length < maxDrops) {
      int dropIndex = 1 + rnd.nextInt(questions.length - 1);
      drops.add(dropIndex);
    }
    
    skillDropQuestions = drops.toList()..sort();
    print('🎁 Skill drops akan muncul di soal: ${skillDropQuestions.map((e) => e + 1).join(", ")}');
  }

  void _checkSkillDrop() {
    if (skillDropQuestions.contains(current) && 
        answered && 
        selected == questions[current]['correct']) {
      Random rnd = Random();
      int skillType = rnd.nextInt(3);
      setState(() {
        if (skillType == 0) {
          fiftyFifty++;
          _showGachaAnimation('50:50', '✨ Hilangkan 2 jawaban salah!', Color(0xFF6C63FF));
        } else if (skillType == 1) {
          skip++;
          _showGachaAnimation('Skip', '⏭️ Lewati 1 soal!', Color(0xFFF5576C));
        } else {
          freeze++;
          _showGachaAnimation('Freeze', '❄️ Bekukan waktu 10 detik!', Color(0xFF4FACFE));
        }
      });
    }
  }

  void _showGachaAnimation(String skillName, String desc, Color color) {
    if (AppSettings.soundEnabled) {
      // Play gacha sound effect
      HapticFeedback.heavyImpact();
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => GachaAnimationDialog(
        skillName: skillName,
        description: desc,
        color: color,
      ),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    timer?.cancel();
    timer = Timer.periodic(Duration(seconds: 1), (t) {
      if (mounted && !isFrozen && !isPaused) {
        setState(() {
          if (timeLeft > 0) {
            timeLeft--;
          } else {
            t.cancel();
            _timeUp();
          }
        });
      }
    });
  }

  void _timeUp() {
    if (!answered) {
      setState(() => answered = true);
      Future.delayed(Duration(seconds: 2), () {
        if (mounted) _next();
      });
    }
  }

  void _check(int sel) {
    if (answered) return;
    timer?.cancel();
    if (AppSettings.soundEnabled) {
      HapticFeedback.mediumImpact();
    }
    setState(() {
      answered = true;
      selected = sel;
      if (sel == questions[current]['correct']) {
        score++;
        AudioManager.playSFX('sfx_correct.mp3');
        if (AppSettings.soundEnabled) {
          HapticFeedback.heavyImpact();
        }
      } else {
        AudioManager.playSFX('sfx_wrong.mp3');
        // Simpan jawaban salah untuk review
        wrongAnswers.add({
          'question': questions[current]['question'],
          'yourAnswer': questions[current]['answers'][sel],
          'correctAnswer': questions[current]['answers'][questions[current]['correct']],
          'questionNumber': current + 1,
        });
      }
    });
    Future.delayed(Duration(milliseconds: 500), () {
      if (mounted) _checkSkillDrop();
    });
    Future.delayed(Duration(seconds: 2), () {
      if (mounted) _next();
    });
  }

  void _next() {
    if (current < questions.length - 1) {
      setState(() {
        current++;
        answered = false;
        selected = null;
        timeLeft = widget.time;
        hiddenAnswers.clear();
      });
      _startTimer();
    } else {
      _finish();
    }
  }

  void _finish() {
    timer?.cancel();
    int earnedXp = 0;
    
    if (currentUser != null) {
      earnedXp = score * 10;
      if (widget.level == 'MEDIUM') earnedXp = (earnedXp * 1.5).round();
      if (widget.level == 'HARD') earnedXp = (earnedXp * 2).round();
      if (widget.isDaily) earnedXp = (earnedXp * 1.5).round();
      if (score == questions.length) earnedXp += 50;

      currentUser!.totalScore += score;
      currentUser!.gamesPlayed++;
      currentUser!.xp += earnedXp;
      currentUser!.level = currentUser!.getLevel();
      if (widget.isDaily) currentUser!.streak++;

      if (score == questions.length && !currentUser!.badges.contains('Perfect')) {
        currentUser!.badges = [...currentUser!.badges, 'Perfect'];
      }
      if (currentUser!.gamesPlayed == 1 && !currentUser!.badges.contains('Pemula')) {
        currentUser!.badges = [...currentUser!.badges, 'Pemula'];
      }
      if (currentUser!.totalScore >= 100 && !currentUser!.badges.contains('Pro')) {
        currentUser!.badges = [...currentUser!.badges, 'Pro'];
      }
    }

    if (!widget.isSolo) {
      leaderboard.add({
        'username': currentUser?.username ?? 'Guest',
        'avatar': currentUser?.avatar ?? '👨‍💻',
        'level': widget.level,
        'score': score,
        'room': widget.roomCode ?? ''
      });
    }

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (c) => ResultPage(
            score: score,
            total: questions.length,
            level: widget.level,
            isSolo: widget.isSolo,
            earnedXp: earnedXp,
            isDaily: widget.isDaily,
            wrongAnswers: wrongAnswers, // Pass jawaban salah
          ),
        ),
      );
    }
  }

  Color _getColor() {
    return widget.level == 'EASY'
        ? Color(0xFF48BB78)
        : widget.level == 'MEDIUM'
            ? Color(0xFFED8936)
            : Color(0xFFF56565);
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        return await _showQuitDialog();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('${widget.level} Quiz'),
          backgroundColor: _getColor(),
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded),
            onPressed: () async {
              if (await _showQuitDialog()) {
                Navigator.pop(context);
              }
            },
          ),
          actions: [
            IconButton(
              icon: Icon(isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded),
              onPressed: () {
                setState(() {
                  isPaused = !isPaused;
                });
                if (isPaused) {
                  _showPauseDialog();
                }
              },
            ),
          ],
        ),
        body: isPaused ? _buildPausedScreen() : _buildQuizContent(),
      ),
    );
  }

  Future<bool> _showQuitDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.warning_rounded, color: Colors.orange, size: 28),
            SizedBox(width: 10),
            Text('Keluar Quiz?'),
          ],
        ),
        content: Text('Progress kamu akan hilang. Yakin mau keluar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('Lanjut Main', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            onPressed: () {
              // Jangan stop BGM, biar tetep jalan di HomePage
              Navigator.pop(c, true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text('Keluar', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showPauseDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        title: Text('⏸️ Pause', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Quiz dijeda!', style: TextStyle(fontSize: 16)),
            SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                setState(() => isPaused = false);
                Navigator.pop(c);
              },
              icon: Icon(Icons.play_arrow_rounded),
              label: Text('Lanjutkan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF6C63FF),
                padding: EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPausedScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.pause_circle_rounded, size: 100, color: _getColor()),
          SizedBox(height: 20),
          Text('Quiz Dijeda', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          SizedBox(height: 10),
          Text('Tekan ▶️ untuk melanjutkan', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildQuizContent() {
    return Padding(
      padding: EdgeInsets.all(20),
      child: Column(
        children: [
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: timeLeft <= 5 ? Colors.red : _getColor(),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.timer_rounded, color: Colors.white, size: 28),
                  SizedBox(width: 10),
                  Text(
                    '$timeLeft',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 15),
            LinearProgressIndicator(
              value: (current + 1) / questions.length,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation(_getColor()),
              minHeight: 8,
            ),
            SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
              ),
              child: Text(
                questions[current]['question'],
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
            ),
            SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildPowerUp('50:50', fiftyFifty, () {
                  if (fiftyFifty > 0 && !answered && hiddenAnswers.isEmpty) {
                    setState(() {
                      fiftyFifty--;
                      int correctAnswer = questions[current]['correct'];
                      List<int> wrongAnswers = [];
                      for (int i = 0; i < questions[current]['answers'].length; i++) {
                        if (i != correctAnswer) wrongAnswers.add(i);
                      }
                      wrongAnswers.shuffle();
                      hiddenAnswers = wrongAnswers.take(2).toList();
                    });
                  }
                }),
                _buildPowerUp('Skip', skip, () {
                  if (skip > 0 && !answered) {
                    setState(() => skip--);
                    timer?.cancel();
                    _next();
                  }
                }),
                _buildPowerUp('Freeze', freeze, () {
                  if (freeze > 0 && !answered) {
                    setState(() {
                      freeze--;
                      isFrozen = true;
                    });
                    Future.delayed(Duration(seconds: 10), () {
                      if (mounted) setState(() => isFrozen = false);
                    });
                  }
                }),
              ],
            ),
            SizedBox(height: 15),
            Expanded(
              child: ListView.builder(
                itemCount: questions[current]['answers'].length,
                itemBuilder: (c, i) {
                  if (hiddenAnswers.contains(i)) return SizedBox.shrink();
                  
                  bool correct = i == questions[current]['correct'];
                  bool isSelected = i == selected;
                  Color? btnColor;
                  
                  if (answered) {
                    if (isSelected) {
                      btnColor = correct ? Color(0xFF48BB78) : Color(0xFFF56565);
                    } else if (correct) {
                      btnColor = Color(0xFF48BB78);
                    }
                  }
                  
                  return Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: btnColor != null
                            ? LinearGradient(colors: [btnColor, btnColor.withValues(alpha: 0.8)])
                            : null,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: ElevatedButton(
                        onPressed: () => _check(i),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: btnColor ?? Colors.white,
                          foregroundColor: btnColor != null ? Colors.white : Colors.black87,
                          shadowColor: Colors.transparent,
                          padding: EdgeInsets.all(20),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: btnColor ?? Colors.grey[300]!,
                              width: 2,
                            ),
                          ),
                        ),
                        child: Text(
                          questions[current]['answers'][i],
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
  }

  Widget _buildPowerUp(String name, int count, VoidCallback onTap) {
    bool active = count > 0;
    return GestureDetector(
      onTap: active ? onTap : null,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: active
              ? LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)])
              : null,
          color: active ? null : Colors.grey[300],
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            Text(
              name,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : Colors.grey[600],
              ),
            ),
            Text(
              'x$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white.withValues(alpha: 0.8) : Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getQuestions() {
    final allQ = {
      'EASY': [
        {'question': 'Apa kepanjangan LAN?', 'answers': ['Large Area', 'Local Area Network', 'Long Access', 'Linear Area'], 'correct': 1},
        {'question': 'Perangkat untuk internet?', 'answers': ['Printer', 'Scanner', 'Router', 'Speaker'], 'correct': 2},
        {'question': 'Protokol web browsing?', 'answers': ['FTP', 'SMTP', 'HTTP', 'SSH'], 'correct': 2},
        {'question': 'Bit dalam 1 byte?', 'answers': ['4', '8', '16', '32'], 'correct': 1},
        {'question': 'Fungsi firewall?', 'answers': ['Cepat internet', 'Keamanan jaringan', 'Simpan data', 'Buat website'], 'correct': 1},
        {'question': 'Kepanjangan IP?', 'answers': ['Internet Protocol', 'Internal Process', 'Integrated Program', 'Internet Program'], 'correct': 0},
        {'question': 'Port HTTP?', 'answers': ['21', '22', '80', '443'], 'correct': 2},
        {'question': 'Kepanjangan DNS?', 'answers': ['Data Network', 'Domain Name System', 'Digital Network', 'Direct Name'], 'correct': 1},
        {'question': 'Topologi lingkaran?', 'answers': ['Star', 'Bus', 'Ring', 'Mesh'], 'correct': 2},
        {'question': 'Kabel LAN umum?', 'answers': ['Listrik', 'UTP Cable', 'HDMI', 'USB'], 'correct': 1},
        {'question': 'Kepanjangan WWW?', 'answers': ['World Wide Web', 'Wide World Web', 'Web World Wide', 'World Web Wide'], 'correct': 0},
        {'question': 'Device wireless?', 'answers': ['Hub', 'Switch', 'Access Point', 'Repeater'], 'correct': 2},
        {'question': 'Port FTP?', 'answers': ['20', '21', '22', '23'], 'correct': 1},
        {'question': 'Kepanjangan WAN?', 'answers': ['Wide Area Network', 'World Area Network', 'Wireless Area Network', 'Web Area Network'], 'correct': 0},
        {'question': 'Fungsi switch?', 'answers': ['Broadcast data', 'Forward data by MAC', 'Routing', 'Encrypt data'], 'correct': 1},
        {'question': 'Topologi terpusat?', 'answers': ['Star', 'Ring', 'Mesh', 'Bus'], 'correct': 0},
        {'question': 'Protokol email?', 'answers': ['HTTP', 'FTP', 'SMTP', 'DNS'], 'correct': 2},
        {'question': 'Kepanjangan URL?', 'answers': ['Uniform Resource Locator', 'Universal Resource Link', 'Unique Resource Locator', 'United Resource Link'], 'correct': 0},
        {'question': 'Port SSH?', 'answers': ['20', '21', '22', '23'], 'correct': 2},
        {'question': 'Device layer 1?', 'answers': ['Router', 'Switch', 'Hub', 'Bridge'], 'correct': 2},
      ],
      'MEDIUM': [
        {'question': 'Range IP kelas C?', 'answers': ['1.0.0.0-126', '128.0-191.255', '192.0-223.255', '224.0-239'], 'correct': 2},
        {'question': 'Subnet mask kelas B?', 'answers': ['255.0.0.0', '255.255.0.0', '255.255.255.0', '255.255.255.255'], 'correct': 1},
        {'question': 'Protokol transfer file?', 'answers': ['HTTP', 'FTP', 'SNMP', 'ICMP'], 'correct': 1},
        {'question': 'Fungsi DHCP?', 'answers': ['Amankan jaringan', 'Beri IP otomatis', 'Routing', 'Enkripsi'], 'correct': 1},
        {'question': 'Transport Layer OSI?', 'answers': ['Layer 2', 'Layer 3', 'Layer 4', 'Layer 5'], 'correct': 2},
        {'question': 'Perbedaan TCP UDP?', 'answers': ['TCP cepat', 'TCP connection-oriented', 'UDP aman', 'Sama'], 'correct': 1},
        {'question': 'Max host /24?', 'answers': ['128', '254', '256', '512'], 'correct': 1},
        {'question': 'Protokol email receive?', 'answers': ['HTTP', 'SMTP', 'POP3', 'SNMP'], 'correct': 2},
        {'question': 'Kepanjangan MAC?', 'answers': ['Machine Access', 'Media Access Control', 'Multiple Access', 'Manual Access'], 'correct': 1},
        {'question': 'Port HTTPS?', 'answers': ['80', '443', '8080', '3389'], 'correct': 1},
        {'question': 'Private IP kelas A?', 'answers': ['10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16', '127.0.0.0/8'], 'correct': 0},
        {'question': 'Network Layer protocol?', 'answers': ['TCP', 'UDP', 'IP', 'ARP'], 'correct': 2},
        {'question': 'Fungsi NAT?', 'answers': ['Routing', 'Translate IP', 'Firewall', 'DNS'], 'correct': 1},
        {'question': 'Wireless standard terbaru?', 'answers': ['802.11b', '802.11g', '802.11n', '802.11ax'], 'correct': 3},
        {'question': 'Default gateway adalah?', 'answers': ['DNS Server', 'DHCP Server', 'Router IP', 'Switch IP'], 'correct': 2},
        {'question': 'Loopback address?', 'answers': ['0.0.0.0', '127.0.0.1', '255.255.255.255', '192.168.1.1'], 'correct': 1},
        {'question': 'Subnet mask /28?', 'answers': ['255.255.255.0', '255.255.255.128', '255.255.255.240', '255.255.255.252'], 'correct': 2},
        {'question': 'VLAN manfaat?', 'answers': ['Speed up', 'Segment network', 'Encrypt', 'Backup'], 'correct': 1},
        {'question': 'Port DNS?', 'answers': ['25', '53', '80', '443'], 'correct': 1},
        {'question': 'Broadcast address /24?', 'answers': ['.0', '.1', '.254', '.255'], 'correct': 3},
      ],
      'HARD': [
        {'question': 'Distance vector routing?', 'answers': ['OSPF', 'RIP', 'IS-IS', 'BGP'], 'correct': 1},
        {'question': 'Jumlah layer OSI?', 'answers': ['5', '6', '7', '8'], 'correct': 2},
        {'question': 'Fungsi 3-way handshake?', 'answers': ['Enkripsi', 'Establish koneksi', 'Routing', 'Error check'], 'correct': 1},
        {'question': 'VLAN di layer?', 'answers': ['Layer 1', 'Layer 2', 'Layer 3', 'Layer 4'], 'correct': 1},
        {'question': 'Kepanjangan CIDR?', 'answers': ['Class Internet', 'Classless Inter-Domain Routing', 'Central Internet', 'Common IP'], 'correct': 1},
        {'question': 'Algoritma Dijkstra?', 'answers': ['RIP', 'EIGRP', 'OSPF', 'IGRP'], 'correct': 2},
        {'question': 'MTU default Ethernet?', 'answers': ['1024 bytes', '1280 bytes', '1500 bytes', '2048 bytes'], 'correct': 2},
        {'question': 'Fungsi STP?', 'answers': ['Routing', 'Cegah loop switch', 'Load balance', 'Bandwidth'], 'correct': 1},
        {'question': 'Protokol Application Layer?', 'answers': ['ICMP', 'ARP', 'IP', 'DNS'], 'correct': 3},
        {'question': 'Perbedaan unicast multicast?', 'answers': ['Jumlah port', 'Tujuan pengiriman', 'Kecepatan', 'Protokol'], 'correct': 1},
        {'question': 'BGP port number?', 'answers': ['179', '180', '520', '89'], 'correct': 0},
        {'question': 'OSPF area backbone?', 'answers': ['Area 0', 'Area 1', 'Area 51', 'Area 100'], 'correct': 0},
        {'question': 'IPv6 address length?', 'answers': ['32 bit', '64 bit', '128 bit', '256 bit'], 'correct': 2},
        {'question': 'QoS prioritas traffic?', 'answers': ['Best effort', 'Class of Service', 'First come', 'Random'], 'correct': 1},
        {'question': 'Trunking protocol?', 'answers': ['VTP', '802.1Q', 'STP', 'HSRP'], 'correct': 1},
        {'question': 'HSRP virtual MAC?', 'answers': ['0000.0c07.acXX', '0000.5e00.01XX', '0100.5e00.00XX', '0000.0c9f.fXXX'], 'correct': 0},
        {'question': 'Metric EIGRP default?', 'answers': ['Hop count', 'Bandwidth & Delay', 'Cost', 'Administrative distance'], 'correct': 1},
        {'question': 'Frame relay encapsulation?', 'answers': ['HDLC', 'PPP', 'DLCI', 'ATM'], 'correct': 2},
        {'question': 'GRE tunnel protocol?', 'answers': ['47', '50', '51', '89'], 'correct': 0},
        {'question': 'MPLS label size?', 'answers': ['16 bit', '20 bit', '32 bit', '64 bit'], 'correct': 2},
      ],
    };
    return allQ[widget.level]!;
  }
}

class GachaAnimationDialog extends StatefulWidget {
  final String skillName;
  final String description;
  final Color color;

  const GachaAnimationDialog({super.key, required this.skillName, required this.description, required this.color});

  @override
  State<GachaAnimationDialog> createState() => _GachaAnimationDialogState();
}

class _GachaAnimationDialogState extends State<GachaAnimationDialog> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _rotationAnimation;
  bool showResult = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: Duration(milliseconds: 2000), vsync: this);
    _rotationAnimation = Tween<double>(begin: 0, end: 4 * 3.14159).animate(_controller);
    _controller.forward().then((_) {
      Future.delayed(Duration(milliseconds: 500), () {
        if (mounted) setState(() => showResult = true);
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (showResult) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        child: Container(
          padding: EdgeInsets.all(30),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [widget.color, widget.color.withValues(alpha: 0.8)]), borderRadius: BorderRadius.circular(25)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('🎁', style: TextStyle(fontSize: 60)),
              SizedBox(height: 15),
              Text('Skill Didapat!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
              SizedBox(height: 10),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(15)),
                child: Text(widget.skillName, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
              SizedBox(height: 10),
              Text(widget.description, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w600)),
              SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: widget.color,
                  padding: EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                child: Text('Lanjut! 🚀', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: EdgeInsets.all(40),
        decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)]), borderRadius: BorderRadius.circular(30)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('✨ GACHA TIME! ✨', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
            SizedBox(height: 30),
            AnimatedBuilder(
              animation: _rotationAnimation,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _rotationAnimation.value,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.3), shape: BoxShape.circle),
                    child: Center(child: Text('🎁', style: TextStyle(fontSize: 70))),
                  ),
                );
              },
            ),
            SizedBox(height: 30),
            Text('✨ Memilih skill spesial untukmu... ✨', style: TextStyle(fontSize: 18, color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    // Play BGM saat masuk homepage
    Future.delayed(Duration(milliseconds: 800), () {
      if (mounted) {
        print('🏠 HomePage: Playing BGM...');
        AudioManager.playBGM('bgm_quiz.mp3'); // Pakai 1 BGM untuk semua
      }
    });
  }

  @override
  void dispose() {
    // Jangan stop BGM karena akan lanjut ke quiz
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF6C63FF), Color(0xFFF5F7FA)],
            stops: [0.0, 0.3],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                            shape: BoxShape.circle,
                          ),
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            child: Center(child: Text(currentUser?.avatar ?? '👨‍💻', style: TextStyle(fontSize: 32))),
                          ),
                        ),
                        SizedBox(width: 15),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Halo! 👋', style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.9))),
                            Text(currentUser?.username ?? 'Guest', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: Container(
                            padding: EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.settings_rounded, color: Colors.white, size: 22),
                          ),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => SettingsPage())),
                        ),
                        SizedBox(width: 5),
                        IconButton(
                          icon: Container(
                            padding: EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.person_rounded, color: Colors.white, size: 22),
                          ),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => ProfilePage())),
                        ),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: 25),
                Container(
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 20, offset: Offset(0, 10))],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem('⚡', 'Lv.${currentUser?.level ?? 1}', 'Level'),
                      Container(width: 1, height: 40, color: Colors.grey[300]),
                      _buildStatItem('🏆', '${currentUser?.totalScore ?? 0}', 'Skor'),
                      Container(width: 1, height: 40, color: Colors.grey[300]),
                      _buildStatItem('🔥', '${currentUser?.streak ?? 0}', 'Streak'),
                    ],
                  ),
                ),
                SizedBox(height: 30),
                Text('🎯 Pilih Mode', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF2D3748))),
                SizedBox(height: 20),
                _buildModeCard('🎓 Solo Mode', 'Latih kemampuanmu sendiri!', [Color(0xFF667EEA), Color(0xFF764BA2)], () {
                  Navigator.push(context, MaterialPageRoute(builder: (c) => LevelSelectionPage(isSolo: true)));
                }),
                SizedBox(height: 15),
                _buildModeCard('👥 Multiplayer', 'Tantang teman-temanmu!', [Color(0xFFF093FB), Color(0xFFF5576C)], () {
                  _showMultiplayerDialog(context);
                }),
                SizedBox(height: 15),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFF4FACFE).withValues(alpha: 0.5),
                        blurRadius: 25,
                        offset: Offset(0, 10),
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: _buildModeCard(
                    '⭐ Daily Challenge',
                    '${_getDailyStatus()} • Bonus XP 1.5x • Streak +1',
                    [Color(0xFF4FACFE), Color(0xFF00F2FE)],
                    () {
                      Navigator.push(context, MaterialPageRoute(builder: (c) => QuizPage(level: 'MEDIUM', time: 30, isSolo: true, isDaily: true)));
                    },
                  ),
                ),
                SizedBox(height: 15),
                _buildModeCard('🏅 Leaderboard', 'Lihat peringkat pemain!', [Color(0xFFFA709A), Color(0xFFFEE140)], () {
                  Navigator.push(context, MaterialPageRoute(builder: (c) => LeaderboardPage()));
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String emoji, String value, String label) {
    return Column(
      children: [
        Text(emoji, style: TextStyle(fontSize: 28)),
        SizedBox(height: 5),
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF6C63FF))),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildModeCard(String title, String subtitle, List<Color> colors, VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        AudioManager.playSFX('sfx_click.mp3');
        onTap();
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: 200),
        padding: EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: colors[0].withValues(alpha: 0.4),
              blurRadius: 20,
              offset: Offset(0, 10),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.5)),
                  SizedBox(height: 6),
                  Text(subtitle, style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.95), fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 24),
            ),
          ],
        ),
      ),
    );
  }

  void _showMultiplayerDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Container(
        padding: EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            SizedBox(height: 20),
            Text('👥 Multiplayer Mode', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF6C63FF))),
            SizedBox(height: 20),
            _buildBottomButton('Buat Room Baru', Icons.add_circle_rounded, Color(0xFF6C63FF), () {
              Navigator.pop(c);
              _createRoom(context);
            }),
            SizedBox(height: 15),
            _buildBottomButton('Join Room', Icons.login_rounded, Color(0xFFF5576C), () {
              Navigator.pop(c);
              _joinRoom(context);
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomButton(String text, IconData icon, Color color, VoidCallback onTap) {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.8)]),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 10, offset: Offset(0, 5))],
      ),
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 24),
        label: Text(text, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
    );
  }

  void _createRoom(BuildContext context) {
    String code = _generateRoomCode();
    GameRoom room = GameRoom(code: code, host: currentUser?.username ?? 'Guest');
    activeRooms[code] = room;
    
    // Langsung ke room waiting page tanpa dialog
    Navigator.push(context, MaterialPageRoute(builder: (c) => RoomWaitingPage(room: room)));
  }

  void _joinRoom(BuildContext context) {
    TextEditingController codeController = TextEditingController();
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('🔑 Masukkan Kode Room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeController,
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: 'ABC123',
                suffixIcon: IconButton(
                  icon: Icon(Icons.paste_rounded),
                  onPressed: () async {
                    ClipboardData? data = await Clipboard.getData('text/plain');
                    if (data != null && data.text != null) {
                      codeController.text = data.text!.toUpperCase();
                    }
                  },
                ),
              ),
              textCapitalization: TextCapitalization.characters,
              maxLength: 6,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text('Batal')),
          ElevatedButton(
            onPressed: () {
              String code = codeController.text.toUpperCase();
              if (activeRooms.containsKey(code)) {
                activeRooms[code]!.players.add(currentUser?.username ?? 'Guest');
                Navigator.pop(c);
                Navigator.push(context, MaterialPageRoute(builder: (_) => RoomWaitingPage(room: activeRooms[code]!)));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('❌ Kode room tidak valid!'), backgroundColor: Colors.red),
                );
              }
            },
            child: Text('Join'),
          ),
        ],
      ),
    );
  }

  String _generateRoomCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return String.fromCharCodes(Iterable.generate(6, (_) => chars.codeUnitAt(Random().nextInt(chars.length))));
  }

  String _getDailyStatus() {
    final now = DateTime.now();
    final lastPlayed = DateTime(2025, 1, 27); // Dummy - nanti bisa pakai SharedPreferences
    final diff = now.difference(lastPlayed).inDays;
    
    if (diff == 0) return 'Sudah selesai hari ini';
    return 'Belum main hari ini';
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5), Color(0xFFF5F7FA)],
            stops: [0.0, 0.4, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF4FACFE), Color(0xFF00F2FE)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0xFF4FACFE).withValues(alpha: 0.4),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: IconButton(
                        icon: Icon(Icons.arrow_back_ios_rounded, color: Color(0xFF2D3748), size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    SizedBox(width: 10),
                    Text('👤 Profil Saya', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
                  ],
                ),
              ),
              SizedBox(height: 10),
              Container(
                padding: EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                  shape: BoxShape.circle,
                ),
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Center(child: Text(currentUser?.avatar ?? '👨‍💻', style: TextStyle(fontSize: 70))),
                ),
              ),
              SizedBox(height: 20),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(currentUser?.username ?? 'Guest', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
              SizedBox(height: 15),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('Level ${currentUser?.level ?? 1}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
              SizedBox(height: 20),
              Expanded(
                child: Container(
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Color(0xFFF5F7FA),
                    borderRadius: BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(30)),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('📊 Statistik', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        SizedBox(height: 15),
                        Container(
                          padding: EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)]),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Level ${currentUser?.level ?? 1}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                                  Text('${currentUser?.getXpForNextLevel() ?? 0} XP lagi', style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.9))),
                                ],
                              ),
                              SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: currentUser?.getXpProgress() ?? 0,
                                  backgroundColor: Colors.white.withValues(alpha: 0.3),
                                  valueColor: AlwaysStoppedAnimation(Colors.amber),
                                  minHeight: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 15),
                        _buildStatCard('🏆', 'Total Skor', '${currentUser?.totalScore ?? 0}'),
                        SizedBox(height: 10),
                        _buildStatCard('🎮', 'Games Dimainkan', '${currentUser?.gamesPlayed ?? 0}'),
                        SizedBox(height: 10),
                        _buildStatCard('🔥', 'Streak', '${currentUser?.streak ?? 0} hari'),
                        SizedBox(height: 25),
                        Text('🏅 Achievements', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        SizedBox(height: 15),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _buildBadge('🏆', 'Pemula', currentUser?.badges.contains('Pemula') ?? false),
                            _buildBadge('⭐', 'Pro', currentUser?.badges.contains('Pro') ?? false),
                            _buildBadge('🔥', 'Streak 7', (currentUser?.streak ?? 0) >= 7),
                            _buildBadge('💯', 'Perfect', currentUser?.badges.contains('Perfect') ?? false),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String emoji, String title, String value) {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: Offset(0, 5))],
      ),
      child: Row(
        children: [
          Text(emoji, style: TextStyle(fontSize: 28)),
          SizedBox(width: 15),
          Expanded(child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF6C63FF))),
        ],
      ),
    );
  }

  Widget _buildBadge(String emoji, String name, bool unlocked) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: unlocked ? LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA500)]) : null,
        color: unlocked ? null : Colors.grey[300],
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: TextStyle(fontSize: 22)),
          SizedBox(width: 8),
          Text(name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: unlocked ? Colors.white : Colors.grey[600])),
        ],
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5), Color(0xFFF5F7FA)],
            stops: [0.0, 0.3, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)],
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0xFFFFD700).withValues(alpha: 0.4),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: IconButton(
                        icon: Icon(Icons.arrow_back_ios_rounded, color: Color(0xFF2D3748), size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    SizedBox(width: 10),
                    Icon(Icons.settings_rounded, color: Colors.white, size: 28),
                    SizedBox(width: 10),
                    Text('Pengaturan', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle('🔊 Audio & Suara'),
                      SizedBox(height: 12),
                      _buildSettingCard(
                        icon: Icons.music_note_rounded,
                        title: 'Musik Latar',
                        subtitle: 'Background music saat bermain',
                        trailing: Switch(
                          value: AppSettings.musicEnabled,
                          onChanged: (val) {
                            setState(() => AppSettings.musicEnabled = val);
                            if (val) {
                              HapticFeedback.lightImpact();
                              // Nyalain musik lagi
                              AudioManager.playBGM('bgm_quiz.mp3');
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('🎵 Musik diaktifkan'), duration: Duration(seconds: 1)),
                              );
                            } else {
                              // Matiin musik
                              AudioManager.stopBGM();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('🔇 Musik dinonaktifkan'), duration: Duration(seconds: 1)),
                              );
                            }
                          },
                          activeColor: Color(0xFF6C63FF),
                        ),
                      ),
                      if (AppSettings.musicEnabled) ...[
                        SizedBox(height: 12),
                        _buildSliderCard(
                          icon: Icons.volume_up_rounded,
                          title: 'Volume Musik',
                          value: AppSettings.bgmVolume,
                          onChanged: (val) {
                            setState(() => AppSettings.bgmVolume = val);
                            AudioManager.updateBGMVolume(val);
                          },
                        ),
                      ],
                      SizedBox(height: 12),
                      _buildSettingCard(
                        icon: Icons.notifications_active_rounded,
                        title: 'Sound Effect',
                        subtitle: 'Efek suara dan getaran haptic',
                        trailing: Switch(
                          value: AppSettings.soundEnabled,
                          onChanged: (val) {
                            setState(() => AppSettings.soundEnabled = val);
                            if (val) {
                              HapticFeedback.mediumImpact();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('🔔 Sound effect diaktifkan'), duration: Duration(seconds: 1)),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('🔇 Sound effect dinonaktifkan'), duration: Duration(seconds: 1)),
                              );
                            }
                          },
                          activeColor: Color(0xFF6C63FF),
                        ),
                      ),
                      if (AppSettings.soundEnabled) ...[
                        SizedBox(height: 12),
                        _buildSliderCard(
                          icon: Icons.graphic_eq_rounded,
                          title: 'Volume SFX',
                          value: AppSettings.sfxVolume,
                          onChanged: (val) {
                            setState(() => AppSettings.sfxVolume = val);
                            AudioManager.updateSFXVolume(val);
                            AudioManager.playSFX('sfx_click.mp3');
                          },
                        ),
                      ],
                      SizedBox(height: 30),
                      _buildSectionTitle('🎨 Tampilan'),
                      SizedBox(height: 12),
                      _buildSettingCard(
                        icon: Icons.dark_mode_rounded,
                        title: 'Mode Gelap',
                        subtitle: 'Tema gelap untuk kenyamanan mata',
                        trailing: Switch(
                          value: AppSettings.darkMode,
                          onChanged: (val) {
                            setState(() => AppSettings.darkMode = val);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('🌙 Mode gelap akan aktif di versi berikutnya'), duration: Duration(seconds: 2)),
                            );
                          },
                          activeColor: Color(0xFF6C63FF),
                        ),
                      ),
                      SizedBox(height: 12),
                      _buildSettingCard(
                        icon: Icons.speed_rounded,
                        title: 'Tampilkan FPS',
                        subtitle: 'Monitor performa aplikasi',
                        trailing: Switch(
                          value: AppSettings.showFPS,
                          onChanged: (val) {
                            setState(() => AppSettings.showFPS = val);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('📊 FPS Monitor ${val ? "aktif" : "nonaktif"}'), duration: Duration(seconds: 2)),
                            );
                          },
                          activeColor: Color(0xFF6C63FF),
                        ),
                      ),
                      SizedBox(height: 30),
                      _buildSectionTitle('ℹ️ Informasi'),
                      SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.white, Colors.grey[50]!],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 20,
                              offset: Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)],
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.lan_rounded, size: 40, color: Colors.white),
                            ),
                            SizedBox(height: 20),
                            Text(
                              'PingMe Quiz',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF6C63FF),
                              ),
                            ),
                            SizedBox(height: 8),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                              decoration: BoxDecoration(
                                color: Color(0xFF6C63FF).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Versi 1.0.0',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF6C63FF),
                                ),
                              ),
                            ),
                            SizedBox(height: 20),
                            Divider(),
                            SizedBox(height: 15),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.code_rounded, size: 20, color: Colors.grey[600]),
                                SizedBox(width: 8),
                                Text(
                                  'Dibuat oleh:',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Bagus Tegar & Mega',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF2D3748),
                              ),
                            ),
                            SizedBox(height: 20),
                            Container(
                              padding: EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.school_rounded, size: 18, color: Colors.blue),
                                  SizedBox(width: 8),
                                  Text(
                                    'Network Quiz Challenge',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.blue[700],
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w900,
          color: Color(0xFF2D3748),
        ),
      ),
    );
  }

  Widget _buildSettingCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
  }) {
    return Container(
      padding: EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF6C63FF).withValues(alpha: 0.15), Color(0xFF5A4FE5).withValues(alpha: 0.15)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Color(0xFF6C63FF), size: 24),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D3748),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }

  Widget _buildSliderCard({
    required IconData icon,
    required String title,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      padding: EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF6C63FF).withValues(alpha: 0.15), Color(0xFF5A4FE5).withValues(alpha: 0.15)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Color(0xFF6C63FF), size: 22),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Color(0xFF6C63FF).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${(value * 100).round()}%',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6C63FF),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: Color(0xFF6C63FF),
              inactiveTrackColor: Color(0xFF6C63FF).withValues(alpha: 0.2),
              thumbColor: Color(0xFF6C63FF),
              overlayColor: Color(0xFF6C63FF).withValues(alpha: 0.2),
              trackHeight: 6,
            ),
            child: Slider(
              value: value,
              onChanged: onChanged,
              min: 0,
              max: 1,
              divisions: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class RoomWaitingPage extends StatefulWidget {
  final GameRoom room;
  const RoomWaitingPage({super.key, required this.room});
  @override
  State<RoomWaitingPage> createState() => _RoomWaitingPageState();
}

class _RoomWaitingPageState extends State<RoomWaitingPage> {
  @override
  void initState() {
    super.initState();
    // Show room code notification when entering
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.info_outline_rounded, color: Colors.white),
              SizedBox(width: 10),
              Expanded(child: Text('🔑 Kode Room: ${widget.room.code}', style: TextStyle(fontWeight: FontWeight.w700))),
              IconButton(
                icon: Icon(Icons.copy_rounded, color: Colors.white, size: 20),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: widget.room.code));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('✓ Kode disalin!'), duration: Duration(seconds: 1)),
                  );
                },
              ),
            ],
          ),
          backgroundColor: Color(0xFF6C63FF),
          duration: Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    bool isHost = widget.room.host == currentUser?.username;
    return Scaffold(
      appBar: AppBar(title: Text('Room: ${widget.room.code}'), backgroundColor: Color(0xFFF093FB)),
      body: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)]),
                borderRadius: BorderRadius.circular(25),
              ),
              child: Column(
                children: [
                  Text('🔑 Kode Room', style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 0.9))),
                  SizedBox(height: 10),
                  Text(widget.room.code, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 8)),
                ],
              ),
            ),
            SizedBox(height: 25),
            Text('👥 Players (${widget.room.players.length})', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: widget.room.code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('✓ Kode disalin: ${widget.room.code}'), duration: Duration(seconds: 2)),
                    );
                  },
                  icon: Icon(Icons.copy_rounded, size: 16),
                  label: Text('Salin Kode', style: TextStyle(fontSize: 13)),
                ),
              ],
            ),
            SizedBox(height: 5),
            Expanded(
              child: ListView.builder(
                itemCount: widget.room.players.length,
                itemBuilder: (c, i) {
                  final playerName = widget.room.players[i];
                  final isCurrentUser = playerName == currentUser?.username;
                  final avatar = isCurrentUser ? (currentUser?.avatar ?? '👨‍💻') : '👨‍💻';
                  
                  return Container(
                    margin: EdgeInsets.only(bottom: 12),
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: isCurrentUser ? Border.all(color: Color(0xFF6C63FF), width: 2) : null,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)]),
                            shape: BoxShape.circle,
                          ),
                          child: Center(child: Text(avatar, style: TextStyle(fontSize: 28))),
                        ),
                        SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                playerName,
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                              ),
                              if (isCurrentUser)
                                Text(
                                  'Kamu',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF6C63FF), fontWeight: FontWeight.w600),
                                ),
                            ],
                          ),
                        ),
                        if (playerName == widget.room.host) Text('👑', style: TextStyle(fontSize: 24)),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (isHost) ...[
              DropdownButton<String>(
                value: widget.room.level,
                items: ['EASY', 'MEDIUM', 'HARD'].map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
                onChanged: (val) => setState(() => widget.room.level = val!),
              ),
              SizedBox(height: 20),
              Container(
                width: double.infinity,
                height: 60,
                decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)]), borderRadius: BorderRadius.circular(20)),
                child: ElevatedButton(
                  onPressed: widget.room.players.length >= 2
                      ? () {
                          int time = widget.room.level == 'EASY' ? 20 : widget.room.level == 'MEDIUM' ? 30 : 45;
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (c) => QuizPage(
                                level: widget.room.level,
                                time: time,
                                isSolo: false,
                                roomCode: widget.room.code,
                              ),
                            ),
                          );
                        }
                      : null,
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                  child: Text('🚀 Mulai Game', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class LevelSelectionPage extends StatelessWidget {
  final bool isSolo;
  const LevelSelectionPage({super.key, required this.isSolo});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isSolo ? '🎓 Solo Mode' : '👥 Multiplayer'), backgroundColor: Color(0xFF667EEA)),
      body: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          children: [
            _buildLevelCard(context, 'EASY', 'Pemula', '20 Soal • 20s', Color(0xFF48BB78), 20),
            SizedBox(height: 20),
            _buildLevelCard(context, 'MEDIUM', 'Menengah', '20 Soal • 30s', Color(0xFFED8936), 30),
            SizedBox(height: 20),
            _buildLevelCard(context, 'HARD', 'Expert', '20 Soal • 45s', Color(0xFFF56565), 45),
          ],
        ),
      ),
    );
  }

  Widget _buildLevelCard(BuildContext ctx, String level, String title, String info, Color color, int time) {
    return GestureDetector(
      onTap: () => showDialog(
        context: ctx,
        builder: (c) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          child: Padding(
            padding: EdgeInsets.all(30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('🎯', style: TextStyle(fontSize: 50)),
                SizedBox(height: 20),
                Text('$title Level', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: color)),
                SizedBox(height: 30),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(c);
                          Navigator.push(ctx, MaterialPageRoute(builder: (_) => MaterialPage(level: level)));
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.all(20),
                          side: BorderSide(color: Color(0xFF6C63FF), width: 2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.menu_book_rounded, size: 40, color: Color(0xFF6C63FF)),
                            SizedBox(height: 10),
                            Text('Belajar\nMateri', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF6C63FF))),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: 15),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.8)]), borderRadius: BorderRadius.circular(20)),
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(c);
                            Navigator.push(ctx, MaterialPageRoute(builder: (_) => QuizPage(level: level, time: time, isSolo: isSolo)));
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: EdgeInsets.all(20),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.quiz_rounded, size: 40),
                              SizedBox(height: 10),
                              Text('Mulai\nQuiz', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      child: Container(
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(25), boxShadow: [BoxShadow(color: color.withValues(alpha: 0.2), blurRadius: 15, offset: Offset(0, 8))]),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(15),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
              child: Icon(Icons.gamepad, size: 40, color: color),
            ),
            SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text(info, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: color),
          ],
        ),
      ),
    );
  }
}

class MaterialPage extends StatelessWidget {
  final String level;
  const MaterialPage({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('📚 Materi $level'), backgroundColor: _getColor()),
      body: ListView.builder(
        padding: EdgeInsets.all(20),
        itemCount: _getMaterials().length,
        itemBuilder: (c, i) => Container(
          margin: EdgeInsets.only(bottom: 15),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: ExpansionTile(
            leading: Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(gradient: LinearGradient(colors: [_getColor(), _getColor().withValues(alpha: 0.8)]), shape: BoxShape.circle),
              child: Center(child: Text('${i + 1}', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
            ),
            title: Text(_getMaterials()[i]['title']!.split('. ')[1], style: TextStyle(fontWeight: FontWeight.w700)),
            children: [Padding(padding: EdgeInsets.all(20), child: Text(_getMaterials()[i]['content']!, style: TextStyle(height: 1.6)))],
          ),
        ),
      ),
    );
  }

  Color _getColor() => level == 'EASY' ? Color(0xFF48BB78) : level == 'MEDIUM' ? Color(0xFFED8936) : Color(0xFFF56565);

  List<Map<String, String>> _getMaterials() {
    if (level == 'EASY') {
      return [
        {'title': '1. Pengenalan Jaringan', 'content': 'Jaringan komputer adalah kumpulan perangkat yang terhubung untuk berbagi data. LAN untuk area kecil, WAN untuk area luas.'},
        {'title': '2. Perangkat Jaringan', 'content': 'Router: penghubung antar jaringan. Switch: pembagi koneksi. Modem: untuk internet. Kabel UTP: penghubung perangkat.'},
        {'title': '3. Topologi Jaringan', 'content': 'Star: semua ke pusat. Bus: satu kabel utama. Ring: bentuk lingkaran. Mesh: semua terhubung semua.'},
        {'title': '4. IP Address Dasar', 'content': 'IP Address adalah alamat unik perangkat. Format: 192.168.1.1. Ada IPv4 dan IPv6. Private untuk lokal, Public untuk internet.'},
        {'title': '5. Protokol Dasar', 'content': 'HTTP untuk web. FTP untuk file. SMTP untuk email. DNS untuk domain. Protokol adalah aturan komunikasi.'},
      ];
    } else if (level == 'MEDIUM') {
      return [
        {'title': '1. Model OSI Layer', 'content': 'OSI punya 7 layer: Physical, Data Link, Network, Transport, Session, Presentation, Application. Setiap layer punya fungsi spesifik.'},
        {'title': '2. TCP vs UDP', 'content': 'TCP: reliable, connection-oriented. UDP: cepat, connectionless. TCP untuk email/web, UDP untuk streaming/gaming.'},
        {'title': '3. Subnetting', 'content': 'Membagi jaringan besar jadi kecil. Subnet mask: 255.255.255.0. CIDR: /24. Manfaat: efisiensi dan keamanan.'},
        {'title': '4. DNS dan DHCP', 'content': 'DNS: ubah domain jadi IP. DHCP: beri IP otomatis. DNS seperti buku telepon internet.'},
        {'title': '5. Routing Dasar', 'content': 'Menentukan jalur data. Static routing: manual. Dynamic routing: otomatis pakai RIP/OSPF.'},
      ];
    } else {
      return [
        {'title': '1. Advanced Routing', 'content': 'RIP: max 15 hop. OSPF: pakai Dijkstra. EIGRP: Cisco hybrid. BGP: untuk internet backbone.'},
        {'title': '2. VLAN dan Trunking', 'content': 'VLAN: pisah jaringan logical. Trunking: kirim banyak VLAN. 802.1Q: protocol trunking.'},
        {'title': '3. Network Security', 'content': 'Firewall: filter traffic. IDS: deteksi serangan. IPS: cegah serangan. VPN: enkripsi koneksi.'},
        {'title': '4. QoS', 'content': 'Prioritas traffic penting. Classification, Policing, Shaping, Queuing. DSCP untuk marking.'},
        {'title': '5. IPv6', 'content': 'IPv6: 128 bit. Format hexadecimal. Tidak pakai NAT. Tunneling untuk transisi IPv4 ke IPv6.'},
      ];
    }
  }
}

class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    leaderboard.sort((a, b) => b['score'].compareTo(a['score']));
    return Scaffold(
      appBar: AppBar(title: Text('🏅 Leaderboard'), backgroundColor: Color(0xFFFA709A)),
      body: leaderboard.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('🏆', style: TextStyle(fontSize: 80)),
                  SizedBox(height: 20),
                  Text('Belum ada peringkat', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                ],
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.all(16),
              itemCount: leaderboard.length,
              itemBuilder: (c, i) {
                final d = leaderboard[i];
                List<Color> colors = i == 0 ? [Color(0xFFFFD700), Color(0xFFFFA500)] : i == 1 ? [Color(0xFFC0C0C0), Color(0xFFA8A8A8)] : i == 2 ? [Color(0xFFCD7F32), Color(0xFFB8742A)] : [Color(0xFF6C63FF), Color(0xFF5A4FE5)];
                return Container(
                  margin: EdgeInsets.only(bottom: 15),
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(gradient: i < 3 ? LinearGradient(colors: colors) : null, color: i < 3 ? null : Colors.white, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    children: [
                      Text('${i + 1}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: i < 3 ? Colors.white : Color(0xFF6C63FF))),
                      SizedBox(width: 15),
                      Text(d['avatar'], style: TextStyle(fontSize: 28)),
                      SizedBox(width: 10),
                      Expanded(child: Text(d['username'], style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: i < 3 ? Colors.white : Colors.black))),
                      Text('${d['score']}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: i < 3 ? Colors.white : Color(0xFF6C63FF))),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class ResultPage extends StatefulWidget {
  final int score, total;
  final String level;
  final bool isSolo;
  final int earnedXp;
  final bool isDaily;
  final List<Map<String, dynamic>> wrongAnswers;

  const ResultPage({
    super.key,
    required this.score,
    required this.total,
    required this.level,
    required this.isSolo,
    this.earnedXp = 0,
    this.isDaily = false,
    this.wrongAnswers = const [],
  });

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: Duration(milliseconds: 1200), vsync: this);
    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _controller, curve: Curves.elasticOut));
    _controller.forward();
    
    // Jangan stop BGM, cuma play SFX result
    AudioManager.playSFX('sfx_result.mp3');

    if (widget.isDaily) {
      Future.delayed(Duration(milliseconds: 1500), () {
        if (mounted) _showDailyReward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    // Jangan stop BGM di sini, biar tetep jalan
    super.dispose();
  }

  void _showDailyReward() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        child: Container(
          padding: EdgeInsets.all(35),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF4FACFE), Color(0xFF00F2FE)]), borderRadius: BorderRadius.circular(30)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('⭐', style: TextStyle(fontSize: 70)),
              SizedBox(height: 20),
              Text('Daily Challenge\nBerhasil Diselesaikan!', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
              SizedBox(height: 25),
              Container(
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.bolt_rounded, color: Colors.amber, size: 32),
                        SizedBox(width: 10),
                        Text('+${(widget.earnedXp * 0.5).round()} Bonus XP', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
                      ],
                    ),
                    SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.local_fire_department_rounded, color: Colors.orange, size: 28),
                        SizedBox(width: 8),
                        Text('Streak Bertambah +1 Hari', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 25),
              ElevatedButton(
                onPressed: () => Navigator.pop(c),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Color(0xFF4FACFE),
                  padding: EdgeInsets.symmetric(horizontal: 40, vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: Text('Luar Biasa! 🎉', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    double pct = (widget.score / widget.total) * 100;
    String msg = pct >= 80 ? 'Luar Biasa Sekali!' : pct >= 60 ? 'Bagus Banget!' : 'Tetap Semangat!';
    String emoji = pct >= 80 ? '🎉' : pct >= 60 ? '👍' : '💪';
    String desc = pct >= 80 ? 'Kamu benar-benar jenius!' : pct >= 60 ? 'Terus tingkatkan kemampuanmu!' : 'Jangan menyerah, coba lagi!';
    List<Color> colors = pct >= 80 ? [Color(0xFFFFD700), Color(0xFFFFA500)] : pct >= 60 ? [Color(0xFF48BB78), Color(0xFF38A169)] : [Color(0xFFED8936), Color(0xFFDD6B20)];

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(colors: [colors[0], colors[1], Color(0xFFF5F7FA)], stops: [0.0, 0.5, 1.0])),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(height: 30),
                  ScaleTransition(
                    scale: _scaleAnimation,
                    child: Container(
                      padding: EdgeInsets.all(35),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.3), shape: BoxShape.circle),
                      child: Text(emoji, style: TextStyle(fontSize: 80)),
                    ),
                  ),
                  SizedBox(height: 35),
                  Text(msg, textAlign: TextAlign.center, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Colors.white, height: 1.2)),
                  SizedBox(height: 15),
                  Text(desc, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 0.95), fontWeight: FontWeight.w600)),
                  SizedBox(height: 25),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(25)),
                    child: Text('${widget.level} • ${widget.isSolo ? "Solo" : "Multi"}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                  SizedBox(height: 40),
                  ScaleTransition(
                    scale: _scaleAnimation,
                    child: Container(
                      padding: EdgeInsets.all(40),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(35)),
                      child: Column(
                        children: [
                          Text('Skor Kamu', style: TextStyle(fontSize: 20, color: Colors.grey[600], fontWeight: FontWeight.w700)),
                          SizedBox(height: 25),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('${widget.score}', style: TextStyle(fontSize: 80, fontWeight: FontWeight.w900, height: 1, color: colors[0])),
                              Text('/${widget.total}', style: TextStyle(fontSize: 36, color: Colors.grey[600], fontWeight: FontWeight.w800)),
                            ],
                          ),
                          SizedBox(height: 20),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                            decoration: BoxDecoration(gradient: LinearGradient(colors: colors), borderRadius: BorderRadius.circular(25)),
                            child: Text('${pct.toStringAsFixed(0)}% Benar ✓', style: TextStyle(fontSize: 22, color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.earnedXp > 0) ...[
                    SizedBox(height: 30),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                      decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)]), borderRadius: BorderRadius.circular(25)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.bolt_rounded, color: Colors.amber, size: 32),
                          SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('+${widget.earnedXp} XP', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
                              Text('Level ${currentUser?.level ?? 1}', style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.9))),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: 25),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: colors[0], padding: EdgeInsets.all(18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                          child: Text('Main Lagi', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      SizedBox(width: 15),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (c) => HomePage()), (r) => false),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: colors[0], padding: EdgeInsets.all(18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                          child: Text('Home', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                  if (widget.wrongAnswers.isNotEmpty) ...[
                    SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (c) => ReviewAnswersPage(
                                wrongAnswers: widget.wrongAnswers,
                                level: widget.level,
                              ),
                            ),
                          );
                        },
                        icon: Icon(Icons.quiz_rounded, size: 22),
                        label: Text('Review Jawaban Salah (${widget.wrongAnswers.length})', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.all(18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ReviewAnswersPage extends StatelessWidget {
  final List<Map<String, dynamic>> wrongAnswers;
  final String level;

  const ReviewAnswersPage({super.key, required this.wrongAnswers, required this.level});

  @override
  Widget build(BuildContext context) {
    Color levelColor = level == 'EASY' ? Color(0xFF48BB78) : level == 'MEDIUM' ? Color(0xFFED8936) : Color(0xFFF56565);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [levelColor, Colors.white],
            stops: [0.0, 0.3],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8, offset: Offset(0, 2))],
                      ),
                      child: IconButton(
                        icon: Icon(Icons.arrow_back_rounded, color: levelColor),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    SizedBox(width: 15),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('📝 Review Jawaban', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
                        Text('${wrongAnswers.length} Kesalahan', style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.9))),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.all(20),
                  itemCount: wrongAnswers.length,
                  itemBuilder: (c, i) {
                    final item = wrongAnswers[i];
                    return Container(
                      margin: EdgeInsets.only(bottom: 20),
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 15, offset: Offset(0, 5))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.red.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text('Soal #${item['questionNumber']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.red)),
                              ),
                            ],
                          ),
                          SizedBox(height: 15),
                          Text(item['question'], style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.4)),
                          SizedBox(height: 15),
                          Container(
                            padding: EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.red.withValues(alpha: 0.3), width: 2),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.close_rounded, color: Colors.red, size: 20),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Jawabanmu:', style: TextStyle(fontSize: 11, color: Colors.red.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
                                      Text(item['yourAnswer'], style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.red)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 10),
                          Container(
                            padding: EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.green.withValues(alpha: 0.3), width: 2),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.check_rounded, color: Colors.green, size: 20),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Jawaban Benar:', style: TextStyle(fontSize: 11, color: Colors.green.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
                                      Text(item['correctAnswer'], style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.green)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PingMeApp extends StatelessWidget {
  const PingMeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PingMe',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Poppins',
        primaryColor: Color(0xFF6C63FF),
        scaffoldBackgroundColor: Color(0xFFF5F7FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Color(0xFF6C63FF),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: Duration(milliseconds: 1500), vsync: this);
    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5), Color(0xFF4A3FD5)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ScaleTransition(
                  scale: _scaleAnimation,
                  child: Container(
                    padding: EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.lan, size: 120, color: Colors.white),
                  ),
                ),
                SizedBox(height: 40),
                Text('PingMe', style: TextStyle(fontSize: 64, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 2)),
                SizedBox(height: 10),
                Text('🌐 Network Quiz Challenge', style: TextStyle(fontSize: 20, color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w500)),
                SizedBox(height: 80),
                ElevatedButton(
                  onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => ProfileSetupPage())),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Color(0xFF6C63FF),
                    padding: EdgeInsets.symmetric(horizontal: 60, vertical: 22),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    elevation: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Mulai Petualangan', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      SizedBox(width: 10),
                      Icon(Icons.arrow_forward_rounded, size: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({super.key});

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final TextEditingController _usernameController = TextEditingController();
  String selectedAvatar = '👨‍💻';
  final List<String> avatars = ['👨‍💻', '👩‍💻', '🧑‍🎓', '👨‍🏫', '👩‍🏫', '🦸‍♂️', '🦸‍♀️', '🧙‍♂️'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF6C63FF), Color(0xFFF5F7FA)],
            stops: [0.0, 0.4],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(24),
            child: Column(
              children: [
                SizedBox(height: 20),
                Text('✨ Buat Profilmu', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white)),
                SizedBox(height: 40),
                Container(
                  padding: EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 30, offset: Offset(0, 10))],
                  ),
                  child: Column(
                    children: [
                      Text('🎭 Pilih Avatar', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF6C63FF))),
                      SizedBox(height: 20),
                      SizedBox(
                        height: 200,
                        child: GridView.builder(
                          physics: NeverScrollableScrollPhysics(),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 12, crossAxisSpacing: 12),
                          itemCount: avatars.length,
                          itemBuilder: (c, i) => GestureDetector(
                            onTap: () => setState(() => selectedAvatar = avatars[i]),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: selectedAvatar == avatars[i] ? LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)]) : null,
                                color: selectedAvatar == avatars[i] ? null : Colors.grey[100],
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: selectedAvatar == avatars[i] ? Color(0xFF6C63FF) : Colors.transparent, width: 3),
                              ),
                              child: Center(child: Text(avatars[i], style: TextStyle(fontSize: 36))),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 30),
                      Text('✏️ Username', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF6C63FF))),
                      SizedBox(height: 15),
                      TextField(
                        controller: _usernameController,
                        decoration: InputDecoration(
                          hintText: 'Masukkan username',
                          prefixIcon: Icon(Icons.person_rounded, color: Color(0xFF6C63FF)),
                          filled: true,
                          fillColor: Colors.grey[50],
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: Color(0xFF6C63FF), width: 3)),
                        ),
                        maxLength: 15,
                      ),
                      SizedBox(height: 20),
                      Container(
                        width: double.infinity,
                        height: 60,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF5A4FE5)]),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: Color(0xFF6C63FF).withValues(alpha: 0.4), blurRadius: 15, offset: Offset(0, 8))],
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            if (_usernameController.text.trim().isNotEmpty) {
                              currentUser = User(username: _usernameController.text.trim(), avatar: selectedAvatar);
                              Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => HomePage()));
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          child: Text('Lanjutkan 🚀', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}