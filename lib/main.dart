// lib/main.dart
import 'dart:async';
import 'dart:math';
import 'dart:ui';
import 'dart:typed_data';


import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:just_audio/just_audio.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:vibration/vibration.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize timezone system (required for zonedSchedule)
  tz.initializeTimeZones();

  // Initialize flutter_local_notifications
  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const iosInit = DarwinInitializationSettings();
  const initSettings =
  InitializationSettings(android: androidInit, iOS: iosInit);

  await flutterLocalNotificationsPlugin.initialize(initSettings,
      onDidReceiveNotificationResponse: (response) async {
        // When notification tapped — open alarm screen
        final payload = response.payload;
        if (payload == 'ALARM_RING') {
          // push Alarm screen
          navigatorKey.currentState?.push(MaterialPageRoute(
              builder: (_) => const AlarmWakeScreen(fromNotification: true)));
        }
      });

  runApp(const WakeUpApp());
}

/* ----------------- App ----------------- */

class WakeUpApp extends StatelessWidget {
  const WakeUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WakeUpWithoutSnooz',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.deepPurple),
      home: const HomePage(),
    );
  }
}

/* ----------------- Home Page (Gradient + Glass UI) ----------------- */

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  TimeOfDay? selected;
  final TextEditingController labelCtrl = TextEditingController();
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTimeAndSchedule() async {
    final now = TimeOfDay.now();
    final t = await showTimePicker(context: context, initialTime: now);
    if (t == null) return;
    setState(() => selected = t);

    final nowDt = DateTime.now();
    var dt = DateTime(nowDt.year, nowDt.month, nowDt.day, t.hour, t.minute);
    if (dt.isBefore(nowDt)) dt = dt.add(const Duration(days: 1));

    await AlarmService.scheduleDailyAlarm(
      id: 1,
      title: labelCtrl.text.isEmpty ? 'Wake Up!' : labelCtrl.text,
      scheduledDate: dt,
    );

    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Alarm scheduled (daily)'),
    ));
  }

  Future<void> _cancelAlarm() async {
    await AlarmService.cancelAlarm(1);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Alarm canceled'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final timeText = selected == null ? 'No time selected' : selected!.format(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF6A11CB), Color(0xFF2575FC)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  const Text(
                    'WakeUpWithoutSnooz',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 18),

                  // glass card
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white.withOpacity(0.08)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Alarm label (optional)', style: TextStyle(color: Colors.white70)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: labelCtrl,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: 'e.g. Morning Run',
                                hintStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
                                filled: true,
                                fillColor: Colors.white.withOpacity(0.05),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text('Selected time: $timeText', style: const TextStyle(color: Colors.white)),
                            const SizedBox(height: 14),

                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: _pickTimeAndSchedule,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white.withOpacity(0.12),
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    child: AnimatedBuilder(
                                      animation: _pulseController,
                                      builder: (context, child) {
                                        final scale = 1.0 + (_pulseController.value * 0.03);
                                        return Transform.scale(
                                          scale: scale,
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: const [
                                              Icon(Icons.alarm, color: Colors.white),
                                              SizedBox(width: 8),
                                              Text('Set Alarm', style: TextStyle(color: Colors.white)),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton(
                                  onPressed: _cancelAlarm,
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                                  child: const Icon(Icons.close),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'When alarm rings the notification opens a full-screen dismiss challenge. There is no snooze — solve the math to stop it.',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Test notification button
                  ElevatedButton.icon(
                    onPressed: () async {
                      // quick test: show alarm notification in 2 seconds
                      final dt = DateTime.now().add(const Duration(seconds: 2));
                      await AlarmService.showImmediateTestAlarm(
                        id: 999,
                        title: labelCtrl.text.isEmpty ? 'Test Alarm' : labelCtrl.text,
                        scheduledDate: dt,
                      );
                    },
                    icon: const Icon(Icons.notifications_active),
                    label: const Text('Test Alarm (in 2s)'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/* ----------------- AlarmService: scheduling and cancel ----------------- */

class AlarmService {
  static const String payload = 'ALARM_RING';

  static Future<void> scheduleDailyAlarm({
    required int id,
    required String title,
    required DateTime scheduledDate,
  }) async {
    final tz.TZDateTime tzScheduled = tz.TZDateTime.from(scheduledDate, tz.local);

    final androidDetails = AndroidNotificationDetails(
      'alarm_channel',
      'Alarm Channel',
      channelDescription: 'WakeUpWithoutSnooz alarm channel',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true, // allow opening full-screen activity
      playSound: true,
      sound: RawResourceAndroidNotificationSound('alarm'), // android res/raw/alarm.mp3 (no extension)
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 1000, 500, 1000]),
      visibility: NotificationVisibility.public,
    );

    final iosDetails = DarwinNotificationDetails(
      presentSound: true,
      sound: 'alarm.mp3', // iOS bundle sound name
      presentAlert: true,
      presentBadge: true,
    );

    final details = NotificationDetails(android: androidDetails, iOS: iosDetails);

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id,
      title,
      'Tap to open and dismiss (no snooze)',
      tzScheduled,
      details,
      payload: payload,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // daily at same clock time
    );
  }

  // quick immediate test alarm (for Test button)
  static Future<void> showImmediateTestAlarm({
    required int id,
    required String title,
    required DateTime scheduledDate,
  }) async {
    final tz.TZDateTime tzScheduled = tz.TZDateTime.from(scheduledDate, tz.local);

    final androidDetails = AndroidNotificationDetails(
      'alarm_channel',
      'Alarm Channel',
      channelDescription: 'WakeUpWithoutSnooz alarm channel',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('alarm'),
      enableVibration: true,
    );

    final details = NotificationDetails(android: androidDetails, iOS: null);

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id,
      title,
      'Tap to open and dismiss (no snooze)',
      tzScheduled,
      details,
      payload: payload,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> cancelAlarm(int id) async {
    await flutterLocalNotificationsPlugin.cancel(id);
  }
}

/* ----------------- AlarmWakeScreen — full screen dismiss challenge ----------------- */

class AlarmWakeScreen extends StatefulWidget {
  final bool fromNotification;
  const AlarmWakeScreen({super.key, this.fromNotification = false});

  @override
  State<AlarmWakeScreen> createState() => _AlarmWakeScreenState();
}

class _AlarmWakeScreenState extends State<AlarmWakeScreen> {
  final AudioPlayer _player = AudioPlayer();
  final TextEditingController answerCtrl = TextEditingController();
  late int a;
  late int b;
  String message = 'Solve to dismiss';
  bool dismissed = false;
  Timer? _vibTimer;

  @override
  void initState() {
    super.initState();
    _generateProblem();
    _startAlarmBehavior();
  }

  Future<void> _startAlarmBehavior() async {
    // Keep screen ON
    await WakelockPlus.enable();

    // Start playing looped sound from asset
    try {
      await _player.setAsset('assets/sounds/alarm.mp3');
      _player.setLoopMode(LoopMode.one);
      await _player.play();
    } catch (e) {
      // ignore if asset missing
    }

    // Start periodic vibration on devices that support it
    if (await Vibration.hasVibrator() ?? false) {
      _vibTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        Vibration.vibrate(duration: 800);
      });
    }
  }

  void _generateProblem() {
    final rnd = Random();
    a = rnd.nextInt(9) + 2; // 2..10
    b = rnd.nextInt(9) + 2;
  }

  void _checkAnswer() {
    final user = int.tryParse(answerCtrl.text.trim());
    if (user == null) {
      setState(() => message = 'Enter a number');
      return;
    }
    if (user == (a + b)) {
      _dismissAlarm();
    } else {
      setState(() => message = 'Wrong — try again or press NEW');
      // regenerate to avoid brute force
      Future.delayed(const Duration(milliseconds: 250), () {
        _generateProblem();
        answerCtrl.clear();
      });
    }
  }

  Future<void> _dismissAlarm() async {
    setState(() {
      dismissed = true;
      message = 'Good morning! Alarm dismissed.';
    });

    // stop audio + vibration + wakelock
    _vibTimer?.cancel();
    await _player.stop();
    await _player.dispose();
    Vibration.cancel();
    await WakelockPlus.disable();

    // cancel same-day scheduled notification id (if exists)
    await flutterLocalNotificationsPlugin.cancelAll();

    // close screen after a short delay
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _vibTimer?.cancel();
    _player.dispose();
    answerCtrl.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF180A3A),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Card(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('WAKE UP!', style: Theme.of(context).textTheme.headlineLarge?.copyWith(color: Colors.deepPurple)),
                    const SizedBox(height: 8),
                    const Text('Solve the math to stop alarm', style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 14),
                    Text('$a + $b = ?', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: answerCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Your answer'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: ElevatedButton(onPressed: _checkAnswer, child: const Text('Submit'))),
                        const SizedBox(width: 8),
                        ElevatedButton(onPressed: () {
                          setState(() {
                            _generateProblem();
                            answerCtrl.clear();
                            message = 'New problem';
                          });
                        }, child: const Text('New'))
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(message),
                    if (dismissed) const Icon(Icons.check_circle, color: Colors.green, size: 48),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
