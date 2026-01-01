import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_background_messenger/flutter_background_messenger.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]).then((_) {
    runApp(const MyApp());
  });
}

final messenger = FlutterBackgroundMessenger();

enum SOSStatus { idle, loading, success, error }

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'sans-serif'),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _savedNumber = "";
  String _savedMessage = "";
  SOSStatus _buttonStatus = SOSStatus.idle;
  String _currentCoords = "Traženje lokacije...";
  Timer? _resetTimer;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _requestPermissions();
    _updateLocationDisplay();
  }

  Future<void> _requestPermissions() async {
    await [Permission.sms, Permission.location, Permission.locationWhenInUse].request();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _savedNumber = prefs.getString('sos_number') ?? "";
      _savedMessage = prefs.getString('sos_message') ?? "";
    });
  }

  Future<void> _updateLocationDisplay() async {
    try {
      Position pos = await _determinePosition();
      setState(() {
        _currentCoords = "${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}";
      });
    } catch (e) {
      setState(() {
        _currentCoords = "Lokacija nedostupna";
      });
    }
  }

  Future<void> _saveSettings(String number, String message) async {
    String newNumber = number.trim();
    String newMessage = message.trim();

    if (newNumber == _savedNumber && newMessage == _savedMessage) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sos_number', newNumber);
    await prefs.setString('sos_message', newMessage);

    setState(() {
      _savedNumber = newNumber;
      _savedMessage = newMessage;
    });

    _showModernAlert("Promjene su sačuvane!", isError: false);
  }

  void _showModernAlert(String message, {bool isError = false}) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFEBE3DE),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                color: isError ? Colors.red : Colors.green,
                size: 50,
              ),
              const SizedBox(height: 15),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Zatvori", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSOS() async {
    if (_buttonStatus != SOSStatus.idle) return;

    if (_savedNumber.isEmpty) {
      _showSettingsDialog();
      return;
    }

    setState(() => _buttonStatus = SOSStatus.loading);

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );

      String mapLink = "https://www.google.com/maps?q=${position.latitude},${position.longitude}";
      String finalMessage = "$_savedMessage\n\nMoja lokacija:\n$mapLink";

      if (Platform.isAndroid) {
        await messenger.sendSMS(phoneNumber: _savedNumber, message: finalMessage);
        _setButtonState(SOSStatus.success);
      } else if (Platform.isIOS) {
        final String encodedMessage = Uri.encodeComponent(finalMessage).replaceAll('+', '%20');
        final Uri smsUri = Uri.parse('sms:$_savedNumber&body=$encodedMessage');

        if (await launchUrl(smsUri)) {
          _setButtonState(SOSStatus.success);
        } else {
          throw 'Ne mogu otvoriti SMS aplikaciju';
        }
      }
    } catch (e) {
      _setButtonState(SOSStatus.error);
      _showModernAlert("Greška: $e", isError: true);
    }
  }

  void _setButtonState(SOSStatus status) {
    setState(() => _buttonStatus = status);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _buttonStatus = SOSStatus.idle);
    });
  }

  Future<Position> _determinePosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) throw 'Lokacija je isključena.';
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) throw 'Dozvola odbijena.';
    }
    return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);
  }

  void _showSettingsDialog() {
    TextEditingController numberController = TextEditingController(text: _savedNumber);
    TextEditingController messageController = TextEditingController(text: _savedMessage);

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFFEBE3DE),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Hitni kontakt", style: TextStyle(color: Colors.red, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              TextField(
                controller: numberController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.phone_outlined, color: Colors.red),
                  hintText: "Broj telefona",
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.red)),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: messageController,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.sms_outlined, color: Colors.red),
                  hintText: "Poruka",
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.red)),
                ),
              ),
              const SizedBox(height: 30),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)),
                    child: const Text("Otkaži", style: TextStyle(color: Colors.red)),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      _saveSettings(numberController.text, messageController.text);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    child: const Text("Sačuvaj", style: TextStyle(color: Colors.white)),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F1F1),
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            children: [
              // Gornji dio: Logotip i kontakt
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Image.asset(
                    'assets/LogoHelpLink.png',
                    height: 80,
                    errorBuilder: (c, e, s) => const Text("HelpLink",
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  ),
                  _buildProfileIconWithPopup(),
                ],
              ),
              const SizedBox(height: 30),
              const Text("Slanje sms poruke uz geo lokaciju",
                  style: TextStyle(color: Colors.grey, fontSize: 16)),
              const SizedBox(height: 5),
              Text("Geo lokacija: $_currentCoords",
                  style: const TextStyle(color: Colors.grey, fontSize: 14)),

              // Srednji dio: Button
              const Spacer(),
              GestureDetector(
                onTap: _buttonStatus == SOSStatus.loading ? null : _handleSOS,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _buttonStatus == SOSStatus.success ? Colors.green : Colors.red,
                    boxShadow: [
                      BoxShadow(
                        color: (_buttonStatus == SOSStatus.success ? Colors.green : Colors.red).withOpacity(0.4),
                        spreadRadius: 10,
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Center(child: _buildButtonContent()),
                ),
              ),
              const Spacer(),

              // Donji dio: Project by
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Project by  ", style: TextStyle(color: Colors.grey, fontSize: 16)),
                    Image.asset(
                      'assets/logoetsbi.png',
                      height: 35,
                      errorBuilder: (c, e, s) => const CircleAvatar(
                          backgroundColor: Colors.grey,
                          radius: 15,
                          child: Text("ET", style: TextStyle(fontSize: 10, color: Colors.white))
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileIconWithPopup() {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.person_outline, color: Colors.red, size: 35),
          onPressed: _showSettingsDialog,
        ),
        if (_savedNumber.isEmpty)
          Positioned(
            top: 45,
            right: 0,
            child: GestureDetector(
              onTap: _showSettingsDialog,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [const BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.warning_amber_rounded, color: Colors.white, size: 14),
                    SizedBox(width: 6),
                    Text("Unesite kontakt!", style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildButtonContent() {
    switch (_buttonStatus) {
      case SOSStatus.loading: return const CircularProgressIndicator(color: Colors.white);
      case SOSStatus.success: return const Icon(Icons.check, color: Colors.white, size: 100);
      case SOSStatus.error: return const Icon(Icons.close, color: Colors.white, size: 100);
      default: return const Text("POŠALJI\nSMS", textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold));
    }
  }
}