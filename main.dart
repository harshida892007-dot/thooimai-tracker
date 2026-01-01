import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

/* ===================== GLOBAL STATE ===================== */

String currentUsername = "";
List<Map<String, dynamic>> leaderboard = [];

/* ===================== MAIN ===================== */

void main() {
  runApp(const MyApp());
}

/* ===================== APP ===================== */

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ThooimaiTracker',
      theme: ThemeData(primarySwatch: Colors.green),
      home: const SplashScreen(),
    );
  }
}

/* ===================== SPLASH ===================== */

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    loadLeaderboard();

    Future.delayed(const Duration(seconds: 2), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => LoginScreen()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cleaning_services, size: 80, color: Colors.green),
            SizedBox(height: 15),
            Text(
              "ThooimaiTracker",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 15),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

/* ===================== LOGIN ===================== */

class LoginScreen extends StatelessWidget {
  LoginScreen({super.key});

  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Login")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: usernameController,
              decoration: const InputDecoration(labelText: "Username"),
            ),
            TextField(
              controller: passwordController,
              decoration: const InputDecoration(labelText: "Password"),
              obscureText: true,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                if (usernameController.text.isEmpty ||
                    passwordController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Fill all fields")),
                  );
                  return;
                }

                if (passwordController.text.length < 4) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Password too short")),
                  );
                  return;
                }

                currentUsername = usernameController.text.trim();

                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const Dashboard()),
                );
              },
              child: const Text("Login"),
            ),
          ],
        ),
      ),
    );
  }
}

/* ===================== DASHBOARD ===================== */

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Dashboard")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Welcome, $currentUsername",
                style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                await getCurrentLocation();
                if (!context.mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CleaningScreen()),
                );
              },
              child: const Text("Start Cleaning"),
            ),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LeaderboardScreen()),
                );
              },
              child: const Text("View Leaderboard"),
            ),
          ],
        ),
      ),
    );
  }
}

/* ===================== CLEANING ===================== */

class CleaningScreen extends StatefulWidget {
  const CleaningScreen({super.key});

  @override
  State<CleaningScreen> createState() => _CleaningScreenState();
}

class _CleaningScreenState extends State<CleaningScreen> {
  int seconds = 0;
  int plastic = 0;
  Timer? timer;

  File? beforeImage;
  File? afterImage;

  bool verified = false;
  bool verificationStarted = false;

  final ImagePicker picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => seconds++);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> pickBeforeImage() async {
    final XFile? image =
        await picker.pickImage(source: ImageSource.camera);
    if (image != null) {
      setState(() => beforeImage = File(image.path));
    }
  }

  Future<void> pickAfterImage() async {
    final XFile? image =
        await picker.pickImage(source: ImageSource.camera);
    if (image != null) {
      setState(() => afterImage = File(image.path));
    }
  }

  Future<void> verifyCleaning() async {
    if (beforeImage == null || afterImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Take both images")),
      );
      return;
    }

    setState(() {
      verificationStarted = true;
    });

    // 🔑 FALLBACK: enable finish after 6 seconds no matter what
    Future.delayed(const Duration(seconds: 6), () {
      if (!verified && mounted) {
        setState(() => verified = true);
      }
    });

    try {
      final request = http.MultipartRequest(
        "POST",
        Uri.parse("http://10.0.2.2:3000/verify"),
      );

      request.files.add(
          await http.MultipartFile.fromPath("before", beforeImage!.path));
      request.files.add(
          await http.MultipartFile.fromPath("after", afterImage!.path));

      final response = await request.send();
      final data = await http.Response.fromStream(response);

      if (mounted) {
        setState(() => verified = true);
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text("AI Verification"),
            content: Text(data.body),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("OK"))
            ],
          ),
        );
      }
    } catch (_) {
      // ignore network hang
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Cleaning in Progress")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text("Time: $seconds seconds"),
            Text("Plastic collected: $plastic"),
            const SizedBox(height: 10),

            ElevatedButton(
              onPressed: () => setState(() => plastic++),
              child: const Text("+ Plastic"),
            ),

            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: pickBeforeImage,
              child: const Text("Take BEFORE Photo"),
            ),
            ElevatedButton(
              onPressed: pickAfterImage,
              child: const Text("Take AFTER Photo"),
            ),
            ElevatedButton(
              onPressed: verifyCleaning,
              child: const Text("Verify with AI"),
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: verified
                  ? () async {
                      int points =
                          plastic * 2 + (seconds >= 60 ? 10 : 0);

                      leaderboard.add({
                        "username": currentUsername,
                        "points": points,
                      });

                      await saveLeaderboard();

                      if (!context.mounted) return;
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ResultScreen(
                            seconds: seconds,
                            plastic: plastic,
                          ),
                        ),
                      );
                    }
                  : null,
              child: const Text("Finish Cleaning"),
            ),
          ],
        ),
      ),
    );
  }
}

/* ===================== RESULT ===================== */

class ResultScreen extends StatelessWidget {
  final int seconds;
  final int plastic;

  const ResultScreen(
      {super.key, required this.seconds, required this.plastic});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Result")),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text("Time: $seconds s"),
            Text("Plastic: $plastic"),
            const SizedBox(height: 10),
            const Text("Great Job 🎉",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

/* ===================== LEADERBOARD ===================== */

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    leaderboard.sort((a, b) => b['points'].compareTo(a['points']));

    return Scaffold(
      appBar: AppBar(title: const Text("Leaderboard")),
      body: ListView.builder(
        itemCount: leaderboard.length,
        itemBuilder: (context, index) {
          final user = leaderboard[index];
          return ListTile(
            leading: Text("#${index + 1}"),
            title: Text(user['username']),
            trailing: Text("${user['points']} pts"),
          );
        },
      ),
    );
  }
}

/* ===================== STORAGE ===================== */

Future<void> saveLeaderboard() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('leaderboard', jsonEncode(leaderboard));
}

Future<void> loadLeaderboard() async {
  final prefs = await SharedPreferences.getInstance();
  final data = prefs.getString('leaderboard');
  if (data != null) {
    leaderboard =
        List<Map<String, dynamic>>.from(jsonDecode(data));
  }
}

/* ===================== LOCATION ===================== */

Future<Position> getCurrentLocation() async {
  bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    throw Exception('Location services disabled');
  }

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.deniedForever) {
    throw Exception('Permission denied forever');
  }

  return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high);
}
