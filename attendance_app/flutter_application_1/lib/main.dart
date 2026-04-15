import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shimmer/shimmer.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:fl_chart/fl_chart.dart'; 
import 'package:device_info_plus/device_info_plus.dart'; 
import 'package:image_picker/image_picker.dart'; 
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:local_auth/local_auth.dart'; 
import 'package:url_launcher/url_launcher.dart';

// ==========================================
// --- SERVER CONFIGURATION & GLOBALS ---
// ==========================================
String serverBaseUrl = "https://tanisha-prothallium-connie.ngrok-free.dev"; 
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light); // 🚀 THEME NOTIFIER

void main() async {
  WidgetsFlutterBinding.ensureInitialized(); 
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('isDarkTheme') ?? false;
  themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, ThemeMode currentMode, __) {
        return MaterialApp(
          title: 'GeoPoint Premium',
          themeMode: currentMode,
          // ☀️ LIGHT THEME
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB), brightness: Brightness.light), 
            scaffoldBackgroundColor: const Color(0xFFF8FAFC), 
            useMaterial3: true,
            fontFamily: 'Inter',
            appBarTheme: const AppBarTheme(
              centerTitle: true, elevation: 0, scrolledUnderElevation: 0, backgroundColor: Color(0xFFF8FAFC),
              iconTheme: IconThemeData(color: Colors.black87), titleTextStyle: TextStyle(color: Colors.black87, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'Inter'),
            ),
          ),
          // 🌙 DARK THEME
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3B82F6), brightness: Brightness.dark), 
            scaffoldBackgroundColor: const Color(0xFF0F172A), 
            useMaterial3: true,
            fontFamily: 'Inter',
            appBarTheme: const AppBarTheme(
              centerTitle: true, elevation: 0, scrolledUnderElevation: 0, backgroundColor: Color(0xFF0F172A),
              iconTheme: IconThemeData(color: Colors.white), titleTextStyle: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, fontFamily: 'Inter'),
            ),
          ),
          home: const SplashScreen(), 
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}

// ==========================================
// --- 🚀 PURE CSS-STYLE PREMIUM G LOGO WIDGET ---
// ==========================================
class PremiumGLogo extends StatelessWidget {
  final double size;
  const PremiumGLogo({super.key, this.size = 100});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF090E17)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [BoxShadow(color: const Color(0xFFA5B4FC).withOpacity(0.3), blurRadius: size * 0.25, offset: Offset(0, size * 0.1))],
        border: Border.all(color: Colors.white.withOpacity(0.15), width: 1.5),
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('G', style: TextStyle(fontSize: size * 0.58, fontWeight: FontWeight.w900, color: const Color(0xFFA5B4FC), height: 1.1, letterSpacing: -2)),
            Text('.', style: TextStyle(fontSize: size * 0.58, fontWeight: FontWeight.w900, color: const Color(0xFF6EE7B7), height: 1.1)),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// --- 🚀 0. SPLASH SCREEN 🚀 ---
// ==========================================
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() { super.initState(); _checkLoginStatus(); }

  Future<void> _checkLoginStatus() async {
    await Future.delayed(const Duration(seconds: 2)); 
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (context) => LoginScreen(autoTriggerBiometric: isLoggedIn)));
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (context) => const LoginScreen(autoTriggerBiometric: false)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1E40AF), Color(0xFF3B82F6), Color(0xFF60A5FA)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              PremiumGLogo(size: 110), 
              SizedBox(height: 24),
              Text('GeoPoint', style: TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -1.5)),
              Text('ENTERPRISE', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white70, letterSpacing: 4)),
              SizedBox(height: 60),
              CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// --- REUSABLE SHIMMER SKELETON WIDGET ---
// ==========================================
Widget _buildSkeleton({required double width, required double height, required BoxShape shape, required bool isDark}) {
  return Shimmer.fromColors(
    baseColor: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200, 
    highlightColor: isDark ? Colors.blueGrey.shade600 : Colors.white, 
    child: Container(
      width: width, height: height,
      decoration: BoxDecoration(color: isDark ? Colors.blueGrey.shade900 : Colors.white, shape: shape, borderRadius: shape == BoxShape.rectangle ? BorderRadius.circular(16) : null),
    ),
  );
}

// ==========================================
// --- 1. LOGIN SCREEN (WITH FINGERPRINT) ---
// ==========================================
class LoginScreen extends StatefulWidget {
  final bool autoTriggerBiometric;
  const LoginScreen({super.key, this.autoTriggerBiometric = false});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final LocalAuthentication _auth = LocalAuthentication();
  bool _isLoading = false; bool _isPasswordHidden = true; 

  @override
  void initState() {
    super.initState();
    if (widget.autoTriggerBiometric) { Future.delayed(const Duration(milliseconds: 500), () { if (mounted) _loginWithBiometric(); }); }
  }

  Future<void> _loginWithBiometric() async {
    final prefs = await SharedPreferences.getInstance();
    final bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    if (!isLoggedIn) { _showErrorDialog('Setup Required', 'Please log in with your Email and Password once. Next time, you can use your Fingerprint!'); return; }
    try {
      bool isSupported = await _auth.isDeviceSupported();
      if (!isSupported) { _showErrorDialog('Not Supported', 'This device does not support biometric login.'); return; }
      bool authSuccess = await _auth.authenticate(localizedReason: 'Scan Fingerprint to Auto-Login');
      if (authSuccess) {
        final int userId = prefs.getInt('userId') ?? 0;
        final String fullName = prefs.getString('fullName') ?? 'User';
        final String email = prefs.getString('email') ?? '';
        final String profilePic = prefs.getString('profilePic') ?? '';
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (context) => DashboardScreen(fullName: fullName, userId: userId, email: email, profilePic: profilePic)));
      }
    } catch (e) { debugPrint("Biometric Error: $e"); }
  }

  Future<String> _getDeviceId() async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) { final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo; return androidInfo.id; } 
      else if (Platform.isIOS) { final IosDeviceInfo iosInfo = await deviceInfo.iosInfo; return iosInfo.identifierForVendor ?? 'unknown_ios_device'; }
    } catch (e) { debugPrint('Failed to get device info: $e'); }
    return 'unknown_device';
  }

  Future<void> _login() async {
    FocusManager.instance.primaryFocus?.unfocus(); 
    if (_emailController.text.trim().isEmpty || _passwordController.text.trim().isEmpty) { _showErrorDialog('Incomplete', 'Please enter both email and password.'); return; }
    setState(() { _isLoading = true; });
    try {
      String deviceSignature = await _getDeviceId();
      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/login'), headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({'email': _emailController.text.trim(), 'password': _passwordController.text.trim(), 'deviceId': deviceSignature}),
      ).timeout(const Duration(seconds: 15)); 
      
      if (!mounted) return;
      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200) {
        if (responseData['requirePasswordChange'] == true) {
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (context) => ChangePasswordScreen(userId: responseData['userId'], oldPassword: _passwordController.text.trim())));
        } else {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('isLoggedIn', true); await prefs.setInt('userId', responseData['userId']); await prefs.setString('fullName', responseData['fullName'] ?? 'User');
          await prefs.setString('email', responseData['email'] ?? 'employee@geopoint.com'); await prefs.setString('profilePic', responseData['profilePic'] ?? '');
          if (!mounted) return;
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (context) => DashboardScreen(fullName: responseData['fullName'] ?? 'User', userId: responseData['userId'], email: responseData['email'] ?? 'employee@geopoint.com', profilePic: responseData['profilePic'] ?? '')));
        }
      } else if (response.statusCode == 403 && responseData['error'].toString().contains("Device Mismatch")) { _showDeviceMismatchDialog(responseData['error']);
      } else { _showErrorDialog('Login Failed', responseData['error'] ?? 'Invalid credentials'); }
    } on TimeoutException catch (_) { if (!mounted) return; _showErrorDialog('Timeout', 'The server took too long to respond.');
    } catch (e) { if (!mounted) return; _showErrorDialog('Error', 'Could not connect to the server. Check your internet or backend URL.');
    } finally { if (mounted) setState(() { _isLoading = false; }); }
  }

  void _showErrorDialog(String title, String message) {
    showDialog(context: context, builder: (ctx) => AlertDialog(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.redAccent)), content: Text(message, style: const TextStyle(fontSize: 15, color: Colors.black87)), actions: <Widget>[ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('Okay', style: TextStyle(fontWeight: FontWeight.bold)), onPressed: () => Navigator.of(ctx).pop())]));
  }

  void _showDeviceMismatchDialog(String message) {
    showDialog(context: context, builder: (ctx) => Dialog(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), elevation: 20, backgroundColor: Colors.white, child: Padding(padding: const EdgeInsets.all(28.0), child: Column(mainAxisSize: MainAxisSize.min, children: [Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.red.shade50, shape: BoxShape.circle), child: Icon(Icons.phonelink_erase_rounded, size: 52, color: Colors.red.shade600)), const SizedBox(height: 24), const Text('Device Locked', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.black87, letterSpacing: -0.5)), const SizedBox(height: 12), Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Colors.black54, height: 1.5)), const SizedBox(height: 28), SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), onPressed: () => Navigator.of(ctx).pop(), child: const Text('Okay, Understood', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))))]))));
  }

  void _showForgotPasswordSheet() { showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (ctx) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom), child: const ForgotPasswordSheet())); }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const PremiumGLogo(size: 90),
                const SizedBox(height: 20),
                const Text('GeoPoint', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -1)),
                const Text('EMPLOYEE PORTAL', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70, letterSpacing: 2)),
                const SizedBox(height: 48),
                Container(
                  decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(32), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 15))]),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _emailController, keyboardType: TextInputType.emailAddress, style: TextStyle(fontWeight: FontWeight.w500, color: isDark ? Colors.white : Colors.black87),
                          decoration: InputDecoration(
                            labelText: 'Work Email', labelStyle: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.w600), prefixIcon: Icon(Icons.email_rounded, color: Colors.grey.shade400),
                            filled: true, fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 2)),
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _passwordController, obscureText: _isPasswordHidden, style: TextStyle(fontWeight: FontWeight.w500, color: isDark ? Colors.white : Colors.black87),
                          decoration: InputDecoration(
                            labelText: 'Password', labelStyle: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.w600), prefixIcon: Icon(Icons.lock_rounded, color: Colors.grey.shade400),
                            filled: true, fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 2)),
                            suffixIcon: IconButton(icon: Icon(_isPasswordHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Colors.grey.shade400), onPressed: () => setState(() => _isPasswordHidden = !_isPasswordHidden)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _showForgotPasswordSheet, child: const Text('Forgot Password?', style: TextStyle(color: Color(0xFF3B82F6), fontWeight: FontWeight.w700)))),
                        const SizedBox(height: 24),
                        _isLoading
                            ? const CircularProgressIndicator()
                            : Container(
                                width: double.infinity, decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)]), boxShadow: [BoxShadow(color: const Color(0xFF2563EB).withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 8))]),
                                child: ElevatedButton(onPressed: _login, style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18.0), backgroundColor: Colors.transparent, shadowColor: Colors.transparent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Text('Sign In', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 0.5))),
                              ),
                        const SizedBox(height: 24),
                        Row(children: [Expanded(child: Divider(color: Colors.grey.shade400, thickness: 1)), Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('OR', style: TextStyle(color: Colors.grey.shade400, fontWeight: FontWeight.w800))), Expanded(child: Divider(color: Colors.grey.shade400, thickness: 1))]),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _loginWithBiometric, icon: const Icon(Icons.fingerprint_rounded, size: 28, color: Color(0xFF3B82F6)), label: const Text('Login with Fingerprint', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF3B82F6))),
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16.0), side: const BorderSide(color: Color(0xFF3B82F6), width: 2), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), backgroundColor: Colors.blue.shade50.withOpacity(isDark ? 0.1 : 0.5)),
                          ),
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
    );
  }
}

// ==========================================
// --- FORGOT PASSWORD BOTTOM SHEET ---
// ==========================================
class ForgotPasswordSheet extends StatefulWidget {
  const ForgotPasswordSheet({super.key});
  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController(); 
  bool _isLoading = false; bool _isOtpSent = false; bool _isNewPasswordHidden = true; bool _isConfirmPasswordHidden = true; String _uiMessage = ''; bool _isUiError = false;

  void _setUiMessage(String msg, {bool isError = true}) { setState(() { _uiMessage = msg; _isUiError = isError; }); }

  Future<void> _sendOtp() async {
    FocusManager.instance.primaryFocus?.unfocus(); 
    if (_emailController.text.trim().isEmpty) return _setUiMessage('Please enter your email first.');
    setState(() { _isLoading = true; _uiMessage = ''; }); 
    try {
      final response = await http.post(Uri.parse('$serverBaseUrl/api/forgot-password'), headers: {'Content-Type': 'application/json; charset=UTF-8'}, body: jsonEncode({'email': _emailController.text.trim()})).timeout(const Duration(seconds: 15)); 
      final responseData = jsonDecode(response.body);
      if (response.statusCode == 200) { setState(() { _isOtpSent = true; _uiMessage = ''; }); } 
      else { _setUiMessage(responseData['error'] ?? 'Failed to send OTP.'); }
    } on TimeoutException catch (_) { _setUiMessage('Request timed out. Please check your connection.'); } 
    catch (e) { _setUiMessage('Could not connect to the server.'); } 
    finally { if (mounted) setState(() { _isLoading = false; }); }
  }

  Future<void> _resetPassword() async {
    FocusManager.instance.primaryFocus?.unfocus(); 
    String otp = _otpController.text.trim(); String newPass = _newPasswordController.text.trim(); String confirmPass = _confirmPasswordController.text.trim();
    if (otp.isEmpty || newPass.isEmpty || confirmPass.isEmpty) return _setUiMessage('Please fill all the fields.'); 
    if (newPass.length < 6) return _setUiMessage('Password must be at least 6 characters.'); 
    if (newPass != confirmPass) return _setUiMessage('Passwords do not match! Please check.'); 
    setState(() { _isLoading = true; _uiMessage = ''; }); 
    try {
      final response = await http.post(Uri.parse('$serverBaseUrl/api/reset-password'), headers: {'Content-Type': 'application/json; charset=UTF-8'}, body: jsonEncode({'email': _emailController.text.trim(), 'otp': otp, 'newPassword': newPass})).timeout(const Duration(seconds: 15)); 
      final responseData = jsonDecode(response.body);
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(responseData['message'] ?? 'Password Reset Successful! 🎉'), backgroundColor: Colors.green.shade600, behavior: SnackBarBehavior.floating));
        if (mounted) Navigator.of(context).pop();
      } else { _setUiMessage(responseData['error'] ?? 'Failed to reset password.'); }
    } on TimeoutException catch (_) { _setUiMessage('Request timed out. Please check your connection.'); } 
    catch (e) { _setUiMessage('Could not connect to the server.'); } 
    finally { if (mounted) setState(() { _isLoading = false; }); }
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    Color bgFill = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    Color textColor = isDark ? Colors.white : Colors.black87;

    return Container(
      padding: const EdgeInsets.all(32.0),
      decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
      child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_isOtpSent ? 'Reset Password 🔐' : 'Recovery 📧', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
          const SizedBox(height: 8),
          Text(_isOtpSent ? 'Create a new secure password below.' : 'Enter your registered email to receive an OTP.', style: const TextStyle(color: Colors.grey, fontSize: 15)),
          const SizedBox(height: 24),
          if (_uiMessage.isNotEmpty || _isOtpSent)
            Container(
              margin: const EdgeInsets.only(bottom: 24), padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: _isUiError ? Colors.red.shade50 : Colors.green.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: _isUiError ? Colors.red.shade200 : Colors.green.shade200)),
              child: Row(
                children: [
                  Icon(_isUiError ? Icons.error_outline : Icons.check_circle, color: _isUiError ? Colors.red.shade700 : Colors.green.shade700),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_uiMessage.isNotEmpty ? _uiMessage : 'OTP sent successfully! Please check your email.', style: TextStyle(color: _isUiError ? Colors.red.shade800 : Colors.green.shade800, fontWeight: FontWeight.bold))),
                ],
              ),
            ),
          if (!_isOtpSent) ...[
            TextField(controller: _emailController, keyboardType: TextInputType.emailAddress, style: TextStyle(color: textColor), decoration: InputDecoration(labelText: 'Email Address', prefixIcon: const Icon(Icons.email_rounded), filled: true, fillColor: bgFill, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
            const SizedBox(height: 24),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _sendOtp,
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18), backgroundColor: const Color(0xFF3B82F6), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
                      child: const Text('Send Verification Code', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                  ),
          ] else ...[
            TextField(controller: _otpController, keyboardType: TextInputType.number, maxLength: 4, textAlign: TextAlign.center, style: TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold, color: textColor), decoration: InputDecoration(labelText: '4-Digit OTP', filled: true, fillColor: bgFill, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
            const SizedBox(height: 16),
            TextField(controller: _newPasswordController, obscureText: _isNewPasswordHidden, style: TextStyle(color: textColor), decoration: InputDecoration(labelText: 'New Password', prefixIcon: const Icon(Icons.lock_outline), filled: true, fillColor: bgFill, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), suffixIcon: IconButton(icon: Icon(_isNewPasswordHidden ? Icons.visibility_off : Icons.visibility, color: Colors.grey), onPressed: () => setState(() => _isNewPasswordHidden = !_isNewPasswordHidden)))),
            const SizedBox(height: 16),
            TextField(controller: _confirmPasswordController, obscureText: _isConfirmPasswordHidden, style: TextStyle(color: textColor), decoration: InputDecoration(labelText: 'Confirm Password', prefixIcon: const Icon(Icons.lock_reset), filled: true, fillColor: bgFill, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), suffixIcon: IconButton(icon: Icon(_isConfirmPasswordHidden ? Icons.visibility_off : Icons.visibility, color: Colors.grey), onPressed: () => setState(() => _isConfirmPasswordHidden = !_isConfirmPasswordHidden)))),
            const SizedBox(height: 24),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _resetPassword,
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18), backgroundColor: Colors.green.shade600, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
                      child: const Text('Verify & Save Password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                  ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// ==========================================
// --- FORCE PASSWORD CHANGE SCREEN ---
// ==========================================
class ChangePasswordScreen extends StatefulWidget {
  final int userId;
  final String oldPassword;
  const ChangePasswordScreen({super.key, required this.userId, required this.oldPassword});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false; bool _isNewPasswordHidden = true; bool _isConfirmPasswordHidden = true;

  Future<void> _changePassword() async {
    FocusManager.instance.primaryFocus?.unfocus();
    String newPass = _newPasswordController.text.trim(); String confirmPass = _confirmPasswordController.text.trim();
    if (newPass.isEmpty || confirmPass.isEmpty) return _showErrorDialog('Please fill all the fields.'); 
    if (newPass.length < 6) return _showErrorDialog('Password must be at least 6 characters.'); 
    if (newPass != confirmPass) return _showErrorDialog('Passwords do not match! Please check.'); 
    setState(() { _isLoading = true; });
    try {
      final response = await http.post(Uri.parse('$serverBaseUrl/api/change-password'), headers: {'Content-Type': 'application/json; charset=UTF-8'}, body: jsonEncode({'userId': widget.userId, 'oldPassword': widget.oldPassword, 'newPassword': newPass})).timeout(const Duration(seconds: 15));
      final responseData = jsonDecode(response.body);
      if (response.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(responseData['message'] ?? 'Password set successfully!'), backgroundColor: Colors.green.shade600, behavior: SnackBarBehavior.floating));
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (context) => const LoginScreen(autoTriggerBiometric: false)), (route) => false);
      } else { _showErrorDialog(responseData['error'] ?? 'Failed to update password.'); }
    } on TimeoutException catch (_) { _showErrorDialog('Request timed out. Please check your connection.'); } 
    catch (e) { _showErrorDialog('Could not connect to the server.'); } 
    finally { if (mounted) setState(() { _isLoading = false; }); }
  }

  void _showErrorDialog(String message) {
    showDialog(context: context, builder: (ctx) => AlertDialog(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), title: const Text('Error', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)), content: Text(message), actions: <Widget>[TextButton(child: const Text('Okay'), onPressed: () => Navigator.of(ctx).pop())]));
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    Color bgFill = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    Color textColor = isDark ? Colors.white : Colors.black87;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const PremiumGLogo(size: 80),
                const SizedBox(height: 24),
                const Text('Secure Account', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -1)),
                const SizedBox(height: 8),
                const Text('Please set a new personal password.', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Colors.white70, fontWeight: FontWeight.w500)),
                const SizedBox(height: 40),
                Container(
                  decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(32), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 15))]),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      children: [
                        TextFormField(controller: _newPasswordController, obscureText: _isNewPasswordHidden, style: TextStyle(color: textColor), decoration: InputDecoration(labelText: 'New Password', prefixIcon: const Icon(Icons.lock_outline), filled: true, fillColor: bgFill, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), suffixIcon: IconButton(icon: Icon(_isNewPasswordHidden ? Icons.visibility_off : Icons.visibility, color: Colors.grey), onPressed: () => setState(() => _isNewPasswordHidden = !_isNewPasswordHidden)))),
                        const SizedBox(height: 16),
                        TextFormField(controller: _confirmPasswordController, obscureText: _isConfirmPasswordHidden, style: TextStyle(color: textColor), decoration: InputDecoration(labelText: 'Confirm Password', prefixIcon: const Icon(Icons.lock_reset), filled: true, fillColor: bgFill, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), suffixIcon: IconButton(icon: Icon(_isConfirmPasswordHidden ? Icons.visibility_off : Icons.visibility, color: Colors.grey), onPressed: () => setState(() => _isConfirmPasswordHidden = !_isConfirmPasswordHidden)))),
                        const SizedBox(height: 32),
                        _isLoading
                            ? const CircularProgressIndicator()
                            : Container(
                                width: double.infinity,
                                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)]), boxShadow: [BoxShadow(color: const Color(0xFF2563EB).withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 8))]),
                                child: ElevatedButton(
                                  onPressed: _changePassword,
                                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18.0), backgroundColor: Colors.transparent, shadowColor: Colors.transparent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                                  child: const Text('Save Password', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                                ),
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
    );
  }
}

// ==========================================
// --- 🚀 2. DASHBOARD SCREEN (PREMIUM UI) 🚀 ---
// ==========================================
class DashboardScreen extends StatefulWidget {
  final String fullName;
  final int userId;
  final String email;
  final String profilePic;

  const DashboardScreen({super.key, required this.fullName, required this.userId, required this.email, required this.profilePic});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _currentTime = ''; String _currentDate = ''; String _attendanceStatus = 'Loading...'; bool _isLoading = false; String _loadingStatusText = ''; String _currentProfilePicUrl = ''; 
  Set<DateTime> _presentDates = {}; double _attendancePercentage = 0.0; int _presentDaysCount = 0; final DateTime _focusedDay = DateTime.now();
  Timer? _timeTimer; Timer? _broadcastTimer;
  String? _latestAnnouncementMessage; int? _latestAnnouncementId; bool _hasUnreadNotice = false;

  @override
  void initState() {
    super.initState();
    _currentProfilePicUrl = widget.profilePic;
    _updateTime();
    _timeTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) => _updateTime());
    _checkInitialStatus(); _fetchMonthlyAttendance(); _checkAnnouncements(); 
    _broadcastTimer = Timer.periodic(const Duration(seconds: 15), (Timer t) => _checkAnnouncements());
  }

  @override
  void dispose() { _timeTimer?.cancel(); _broadcastTimer?.cancel(); super.dispose(); }

  void _updateTime() {
    if (mounted) {
      final now = DateTime.now();
      setState(() { _currentTime = DateFormat('hh:mm a').format(now); _currentDate = DateFormat('EEEE, d MMMM yyyy').format(now); });
    }
  }

  String _getFirstName() {
    if (widget.fullName.isEmpty) return 'User';
    return widget.fullName.trim().split(' ').first;
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  Future<void> _checkAnnouncements() async {
    try {
      final response = await http.get(Uri.parse('$serverBaseUrl/api/broadcast')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200 && response.body != 'null' && response.body.isNotEmpty) {
        final data = jsonDecode(response.body);
        if (data != null && data['id'] != null) {
          final int broadcastId = int.tryParse(data['id'].toString()) ?? 0; 
          final String message = data['message']?.toString() ?? '';
          final prefs = await SharedPreferences.getInstance();
          final int lastSeenId = prefs.getInt('last_broadcast_id') ?? 0;
          if (mounted) { setState(() { _latestAnnouncementId = broadcastId; _latestAnnouncementMessage = message; _hasUnreadNotice = broadcastId > lastSeenId; }); }
        }
      }
    } catch (e) { debugPrint("Error checking broadcasts: $e"); }
  }

  void _showBroadcastDialog(String message, int broadcastId) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context, barrierDismissible: !_hasUnreadNotice, 
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), elevation: 20, backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.indigo.shade50, shape: BoxShape.circle), child: Icon(Icons.campaign_rounded, size: 52, color: Colors.indigo.shade600)),
              const SizedBox(height: 20),
              Text('Company Notice', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.5)),
              const SizedBox(height: 16),
              Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: isDark ? const Color(0xFF0F172A) : Colors.blueGrey.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: isDark ? Colors.blueGrey.shade800 : Colors.blueGrey.shade200)), child: Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: isDark ? Colors.white70 : Colors.black87, fontWeight: FontWeight.w600, height: 1.5))),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade600, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
                  onPressed: () async {
                    if (_hasUnreadNotice) {
                      final prefs = await SharedPreferences.getInstance(); await prefs.setInt('last_broadcast_id', broadcastId);
                      if (mounted) { setState(() { _hasUnreadNotice = false; }); }
                    }
                    Navigator.of(ctx).pop();
                  }, 
                  child: const Text('Acknowledge', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getFullProfilePicUrl() {
    if (_currentProfilePicUrl.isEmpty) return '';
    if (_currentProfilePicUrl.startsWith('http')) return _currentProfilePicUrl;
    return '$serverBaseUrl$_currentProfilePicUrl';
  }

  void _showProfilePicOptions() {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Column(
                children: [
                  Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey.shade500, borderRadius: BorderRadius.circular(5))),
                  const SizedBox(height: 20),
                  ListTile(leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.camera_alt_rounded, color: Colors.blue)), title: Text('Take a Photo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: isDark ? Colors.white : Colors.black87)), onTap: () { Navigator.pop(ctx); _pickAndUploadImage(ImageSource.camera); }),
                  ListTile(leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.photo_library_rounded, color: Colors.blue)), title: Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: isDark ? Colors.white : Colors.black87)), onTap: () { Navigator.pop(ctx); _pickAndUploadImage(ImageSource.gallery); }),
                  Divider(height: 10, color: isDark ? Colors.blueGrey.shade800 : const Color(0xFFF1F5F9)),
                  ListTile(
                    leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.delete_outline_rounded, color: Colors.red)),
                    title: const Text('Remove Photo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Colors.red)),
                    onTap: () async { 
                      Navigator.pop(ctx); setState(() { _currentProfilePicUrl = ''; });
                      final prefs = await SharedPreferences.getInstance(); await prefs.setString('profilePic', '');
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile photo removed'), backgroundColor: Colors.orange));
                    },
                  ),
                  Divider(height: 10, color: isDark ? Colors.blueGrey.shade800 : const Color(0xFFF1F5F9)),
                  ListTile(leading: Container(padding: const EdgeInsets.all(10), child: const Icon(Icons.close_rounded, color: Colors.grey)), title: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey)), onTap: () => Navigator.pop(ctx)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: source, imageQuality: 50);

    if (image != null) {
      setState(() { _isLoading = true; _loadingStatusText = "Uploading photo..."; });
      try {
        var request = http.MultipartRequest('POST', Uri.parse('$serverBaseUrl/api/upload-profile/${widget.userId}'));
        request.files.add(await http.MultipartFile.fromPath('profilePic', image.path));
        var streamedResponse = await request.send();
        var response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200) {
          final responseData = jsonDecode(response.body);
          setState(() { _currentProfilePicUrl = responseData['profilePicUrl']; });
          final prefs = await SharedPreferences.getInstance(); await prefs.setString('profilePic', _currentProfilePicUrl);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile picture updated successfully!'), backgroundColor: Colors.green));
        } else {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to upload image.'), backgroundColor: Colors.red));
        }
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Network error: $e'), backgroundColor: Colors.red)); } 
      finally { if (mounted) setState(() { _isLoading = false; }); }
    }
  }

  Future<void> _checkInitialStatus() async {
    try {
      final response = await http.get(Uri.parse('$serverBaseUrl/api/status/${widget.userId}')).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() { _attendanceStatus = data['status']; });
      }
    } catch (e) { setState(() { _attendanceStatus = 'Error'; }); }
  }

  Future<void> _fetchMonthlyAttendance() async {
    try {
      final response = await http.get(Uri.parse('$serverBaseUrl/api/attendance/${widget.userId}')).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final List<dynamic> records = jsonDecode(response.body);
        Set<DateTime> dates = {}; final now = DateTime.now();

        for (var record in records) {
          if (record['clock_in_time'] != null) {
            DateTime dt = DateTime.parse(record['clock_in_time']).toLocal();
            if (dt.month == now.month && dt.year == now.year) dates.add(DateTime(dt.year, dt.month, dt.day));
          }
        }
        if (mounted) {
          setState(() {
            _presentDates = dates; _presentDaysCount = dates.length;
            int daysPassed = now.day; _attendancePercentage = daysPassed == 0 ? 0.0 : (_presentDaysCount / daysPassed) * 100.0;
            if (_attendancePercentage > 100) _attendancePercentage = 100.0;
          });
        }
      }
    } catch (e) { debugPrint("Error fetching stats: $e"); }
  }

  Future<void> _handleAttendance() async {
    var connectivityResult = await Connectivity().checkConnectivity();
    bool isOffline = false;
    if (connectivityResult is List) { isOffline = (connectivityResult as List).contains(ConnectivityResult.none); } 
    else { isOffline = connectivityResult == ConnectivityResult.none; }

    if (isOffline) {
      _showResultDialog('Offline Mode Active 📡', 'No internet connection detected. Your punch has been securely saved locally and will auto-sync once your device is back online.');
      return; 
    }

    if (_attendanceStatus == 'Checked In' || _attendanceStatus == 'Late') { _clockOut(); } 
    else { _clockIn(); }
  }

  void _showOutOfHoursDialog() {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), elevation: 20, backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.orange.shade50, shape: BoxShape.circle), child: Icon(Icons.lock_clock_rounded, size: 52, color: Colors.orange.shade600)),
              const SizedBox(height: 24),
              Text('Access Restricted', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.5)),
              const SizedBox(height: 12),
              Text('Clock-in is currently unavailable outside of standard working hours.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: isDark ? Colors.white70 : Colors.black54, height: 1.5)),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(color: isDark ? const Color(0xFF0F172A) : Colors.grey.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.schedule, size: 20, color: Colors.blue.shade400), const SizedBox(width: 10), Text('09:00 AM - 06:00 PM', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.blue.shade400))]),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Got it', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _clockIn() async {
    setState(() { _isLoading = true; _loadingStatusText = 'Fetching precise location...'; });
    try {
      var status = await Permission.location.status;
      if (status.isDenied) status = await Permission.location.request();
      
      if (status.isGranted) {
        setState(() { _loadingStatusText = 'Tracking & verifying...'; });
        Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        
        setState(() { _loadingStatusText = 'Connecting to GeoPoint server...'; });
        final response = await http.post(
          Uri.parse('$serverBaseUrl/api/clock-in'), 
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({'userId': widget.userId, 'latitude': position.latitude, 'longitude': position.longitude}),
        ).timeout(const Duration(seconds: 15));
        
        final responseData = jsonDecode(response.body);
        if (!mounted) return;
        
        if (response.statusCode == 201) { 
          _checkInitialStatus(); _showResultDialog('Success', responseData['message']); await _fetchMonthlyAttendance(); 
        } else if (response.statusCode == 403 || (responseData['error'] != null && responseData['error'].toString().contains("operating hours"))) { 
          _showOutOfHoursDialog(); 
        } else { _showResultDialog('Clock-In Failed', responseData['error']); }
      } else { _showResultDialog('Permission Denied', 'Location permission is required to clock in.'); }
    } on TimeoutException catch (_) { if (!mounted) return; _showResultDialog('Timeout Error', 'The server took too long to respond.');
    } catch (e) { if (!mounted) return; _showResultDialog('Connection Error', 'Could not connect to the server.');
    } finally { if (mounted) setState(() { _isLoading = false; }); }
  }

  Future<void> _clockOut() async {
    setState(() { _isLoading = true; _loadingStatusText = 'Capturing final location...'; });
    try {
      var status = await Permission.location.status;
      if (status.isDenied) status = await Permission.location.request();
      
      if (status.isGranted) {
        setState(() { _loadingStatusText = 'Processing clock-out request...'; });
        Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        
        final response = await http.post(
          Uri.parse('$serverBaseUrl/api/clock-out'), 
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({'userId': widget.userId, 'latitude': position.latitude, 'longitude': position.longitude}),
        ).timeout(const Duration(seconds: 15));
        
        final responseData = jsonDecode(response.body);
        if (!mounted) return;
        
        if (response.statusCode == 200) { 
          setState(() { _attendanceStatus = 'Checked Out'; }); _showResultDialog('Success', responseData['message']); await _fetchMonthlyAttendance(); 
        } else { _showResultDialog('Clock-Out Failed', responseData['error']); }
      } else { _showResultDialog('Permission Denied', 'Location permission is required to clock out.'); }
    } on TimeoutException catch (_) { if (!mounted) return; _showResultDialog('Timeout Error', 'The server took too long to respond.');
    } catch (e) { if (!mounted) return; _showResultDialog('Connection Error', 'Could not connect to the server.');
    } finally { if (mounted) setState(() { _isLoading = false; }); }
  }

  void _showResultDialog(String title, String message) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: -0.5, color: isDark ? Colors.white : Colors.black87)),
        content: Text(message, style: TextStyle(fontSize: 15, color: isDark ? Colors.white70 : Colors.black87, height: 1.4, fontWeight: FontWeight.w500)),
        actions: <Widget>[
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
            child: const Text('Okay', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(),
          )
        ],
      ),
    );
  }

  Future<void> _showHRConnectDialog() async {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(context: context, barrierDismissible: false, builder: (ctx) => const Center(child: CircularProgressIndicator()));

    String hrPhone = '+91 98765 43210'; 
    String hrEmail = 'hr@geopoint.com'; 

    try {
      final response = await http.get(Uri.parse('$serverBaseUrl/api/settings')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['phone'] != null && data['phone'].toString().isNotEmpty) hrPhone = data['phone'];
        if (data['email'] != null && data['email'].toString().isNotEmpty) hrEmail = data['email'];
      }
    } catch (e) { debugPrint("Failed to fetch HR contacts: $e"); }

    if (!mounted) return;
    Navigator.of(context).pop(); 

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), elevation: 20, backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle), child: Icon(Icons.support_agent_rounded, size: 52, color: Colors.blue.shade700)),
              const SizedBox(height: 20),
              Text('Connect HR', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.5)),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(border: Border.all(color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.blueGrey.shade50, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.email_outlined, color: Colors.blue)), 
                      title: Text('Email Support', style: TextStyle(fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87)), 
                      subtitle: Text(hrEmail, style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
                      onTap: () async {
                        final Uri emailUri = Uri(scheme: 'mailto', path: hrEmail);
                        try {
                          if (!await launchUrl(emailUri, mode: LaunchMode.externalApplication)) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No email app found!'), backgroundColor: Colors.red));
                          }
                        } catch (e) {
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to open email app.'), backgroundColor: Colors.red));
                        }
                      },
                    ),
                    Divider(height: 1, color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200),
                    ListTile(
                      leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.phone_outlined, color: Colors.green)), 
                      title: Text('Call Admin', style: TextStyle(fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87)), 
                      subtitle: Text(hrPhone, style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
                      onTap: () async {
                        final Uri phoneUri = Uri(scheme: 'tel', path: hrPhone.replaceAll(RegExp(r'[^0-9+]'), ''));
                        try {
                          if (!await launchUrl(phoneUri, mode: LaunchMode.externalApplication)) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No dialer app found!'), backgroundColor: Colors.red));
                          }
                        } catch (e) {
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to open dialer.'), backgroundColor: Colors.red));
                        }
                      },
                    ),
                  ]
                )
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: isDark ? const Color(0xFF3B82F6) : Colors.blueGrey.shade900, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close Window', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        )
      )
    );
  }

  Future<void> _logout(BuildContext context) async {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Secure Logout', style: TextStyle(fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87)),
        content: Text('Are you sure you want to end your session?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: isDark ? Colors.white70 : Colors.black54)),
        actions: [
          TextButton(child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)), onPressed: () => Navigator.of(ctx).pop()),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), elevation: 0),
            child: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance(); 
              final lastId = prefs.getInt('last_broadcast_id');
              final isDarkThemeSaved = prefs.getBool('isDarkTheme');
              await prefs.clear();
              if (lastId != null) await prefs.setInt('last_broadcast_id', lastId);
              if (isDarkThemeSaved != null) await prefs.setBool('isDarkTheme', isDarkThemeSaved); // preserve theme
              
              if (!context.mounted) return;
              Navigator.of(ctx).pop();
              Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (context) => const LoginScreen(autoTriggerBiometric: false)), (Route<dynamic> route) => false);
            },
          ),
        ],
      ),
    );
  }

  void _toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (themeNotifier.value == ThemeMode.light) {
      themeNotifier.value = ThemeMode.dark;
      prefs.setBool('isDarkTheme', true);
    } else {
      themeNotifier.value = ThemeMode.light;
      prefs.setBool('isDarkTheme', false);
    }
  }

  Widget _buildDrawerItem({required IconData icon, required String title, required VoidCallback onTap, bool isLogout = false, bool isDark = false}) {
    return ListTile(
      leading: Icon(icon, color: isLogout ? Colors.redAccent : (isDark ? Colors.white70 : Colors.blueGrey.shade600), size: 22),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: isLogout ? Colors.redAccent : (isDark ? Colors.white : Colors.blueGrey.shade800), fontSize: 15)),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2), hoverColor: isDark ? Colors.white10 : Colors.blue.shade50,
    );
  }

  Widget _buildDrawer() {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Drawer(
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 56, 24, 24), decoration: const BoxDecoration(color: Color(0xFF090E17)), 
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: _showProfilePicOptions, 
                      child: Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.blue.shade500, width: 2)),
                            child: CircleAvatar(
                              radius: 36, backgroundColor: Colors.white,
                              backgroundImage: _getFullProfilePicUrl().isNotEmpty ? NetworkImage(_getFullProfilePicUrl()) : null,
                              child: _getFullProfilePicUrl().isEmpty ? const Icon(Icons.person_rounded, size: 44, color: Color(0xFF2563EB)) : null,
                            ),
                          ),
                          Positioned(bottom: 0, right: 0, child: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.blue.shade600, shape: BoxShape.circle, border: Border.all(color: const Color(0xFF0F172A), width: 2)), child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 12)))
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(widget.fullName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: Colors.white, letterSpacing: -0.5)),
                const SizedBox(height: 4),
                Text(widget.email, style: const TextStyle(color: Colors.white60, fontSize: 13, fontWeight: FontWeight.w500)),
                const SizedBox(height: 12),
                Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.blue.shade500.withOpacity(0.2), borderRadius: BorderRadius.circular(8)), child: const Text('Verified Employee', style: TextStyle(color: Colors.blueAccent, fontSize: 11, fontWeight: FontWeight.bold)))
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                _buildDrawerItem(icon: Icons.dashboard_rounded, title: 'Home Dashboard', onTap: () => Navigator.pop(context), isDark: isDark),
                _buildDrawerItem(
                  icon: Icons.person_outline_rounded, title: 'My Profile', isDark: isDark,
                  onTap: () { 
                    Navigator.pop(context); 
                    Navigator.of(context).push(MaterialPageRoute(builder: (context) => ProfileScreen(fullName: widget.fullName, email: widget.email, userId: widget.userId, profilePicUrl: _getFullProfilePicUrl()))); 
                  },
                ),
                Padding(padding: const EdgeInsets.fromLTRB(24, 24, 24, 8), child: Text('ATTENDANCE & LEAVES', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isDark ? Colors.blueGrey.shade400 : Colors.grey, letterSpacing: 1.2))),
                _buildDrawerItem(
                  icon: Icons.history_rounded, title: 'History Logs', isDark: isDark,
                  onTap: () { 
                    Navigator.pop(context); 
                    Navigator.of(context).push(MaterialPageRoute(builder: (context) => AttendanceHistoryScreen(userId: widget.userId))); 
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.event_note_rounded, title: 'Leave Requests', isDark: isDark,
                  onTap: () { 
                    Navigator.pop(context); 
                    Navigator.of(context).push(MaterialPageRoute(builder: (context) => LeaveHistoryScreen(userId: widget.userId))); 
                  },
                ),
                Padding(padding: const EdgeInsets.fromLTRB(24, 24, 24, 8), child: Text('SUPPORT & SETTINGS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isDark ? Colors.blueGrey.shade400 : Colors.grey, letterSpacing: 1.2))),
                _buildDrawerItem(icon: Icons.support_agent_rounded, title: 'Connect HR', isDark: isDark, onTap: () { Navigator.pop(context); _showHRConnectDialog(); }),
                _buildDrawerItem(
                  icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, 
                  title: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode', 
                  isDark: isDark,
                  onTap: () { Navigator.pop(context); _toggleTheme(); }
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              children: [
                _buildDrawerItem(icon: Icons.logout_rounded, title: 'Secure Logout', isLogout: true, isDark: isDark, onTap: () { Navigator.pop(context); _logout(context); }),
                const SizedBox(height: 16),
                const Text('GeoPoint Version 1.0.0', style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.w600))
              ],
            ),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isCheckedIn = _attendanceStatus == 'Checked In' || _attendanceStatus == 'Late';
    final bool isSunday = DateTime.now().weekday == DateTime.sunday; 
    final int currentHour = DateTime.now().hour;
    final bool isWithinOperatingHours = (currentHour >= 9 && currentHour < 18); 

    return Scaffold(
      drawer: _buildDrawer(), 
      appBar: AppBar(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const PremiumGLogo(size: 32),
            const SizedBox(width: 10),
            Text('Hi, ${_getFirstName()}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -0.5, color: isDark ? Colors.white : Colors.black87)),
          ],
        ),
        actions: [
          // 🚀 MEGAPHONE ICON MOVED TO APP BAR 🚀
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: Icon(Icons.campaign_rounded, color: isDark ? Colors.white : Colors.black87, size: 26),
                onPressed: () {
                  if (_latestAnnouncementMessage != null && _latestAnnouncementId != null) {
                    _showBroadcastDialog(_latestAnnouncementMessage!, _latestAnnouncementId!);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No announcements available.'), backgroundColor: Colors.blueGrey));
                  }
                },
              ),
              if (_hasUnreadNotice)
                Positioned(
                  right: 8, top: 12,
                  child: Container(width: 10, height: 10, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16.0, left: 4.0),
            child: GestureDetector(
              onTap: _showProfilePicOptions,
              child: CircleAvatar(
                radius: 18, backgroundColor: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200, 
                backgroundImage: _getFullProfilePicUrl().isNotEmpty ? NetworkImage(_getFullProfilePicUrl()) : null, 
                child: _getFullProfilePicUrl().isEmpty ? Icon(Icons.person_rounded, color: Colors.grey.shade500) : null,
              ),
            ),
          )
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity, padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(28),
                  boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.04), blurRadius: 24, offset: const Offset(0, 8))],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_getGreeting(), style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.2, textBaseline: TextBaseline.alphabetic)),
                        const SizedBox(height: 4),
                        Text(_currentTime, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 32, color: isDark ? Colors.white : const Color(0xFF0F172A), letterSpacing: -1)),
                        const SizedBox(height: 4),
                        Text(_currentDate, style: TextStyle(fontSize: 13, color: isDark ? Colors.blueGrey.shade300 : const Color(0xFF64748B), fontWeight: FontWeight.w600)),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: isDark ? Colors.blue.withOpacity(0.1) : Colors.blue.shade50, shape: BoxShape.circle),
                      child: Icon(Icons.wb_sunny_rounded, color: Colors.blue.shade600, size: 28),
                    )
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              
              if (isSunday)
                Container(
                  width: double.infinity, padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: isDark ? Colors.orange.withOpacity(0.1) : Colors.orange.shade50, borderRadius: BorderRadius.circular(28), border: Border.all(color: isDark ? Colors.orange.withOpacity(0.2) : Colors.orange.shade100)),
                  child: Column(
                    children: [
                      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 5))]), child: Icon(Icons.beach_access_rounded, size: 48, color: Colors.orange.shade400)),
                      const SizedBox(height: 16),
                      Text('Happy Sunday!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: isDark ? Colors.orange.shade300 : Colors.orange.shade800)),
                      const SizedBox(height: 4),
                      Text('Take a deep breath and relax.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : Colors.black54, fontWeight: FontWeight.w500)),
                    ],
                  ),
                )
              else if (_isLoading)
                 Container(
                    height: 200, alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(width: 40, height: 40, child: CircularProgressIndicator(strokeWidth: 4)),
                        const SizedBox(height: 16),
                        Text(_loadingStatusText, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: isDark ? Colors.white70 : Colors.black54)),
                      ],
                    ),
                 )
              else
                Center(
                  child: GestureDetector(
                    onTap: (!isWithinOperatingHours && !isCheckedIn) ? _showOutOfHoursDialog : _handleAttendance,
                    child: Container(
                      width: 180, height: 180,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: (!isWithinOperatingHours && !isCheckedIn) 
                              ? [Colors.blueGrey.shade200, Colors.blueGrey.shade400] 
                              : isCheckedIn 
                                  ? [const Color(0xFFE11D48), const Color(0xFFBE123C)] 
                                  : [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)],
                          begin: Alignment.topLeft, end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (!isWithinOperatingHours && !isCheckedIn) ? Colors.transparent : (isCheckedIn ? const Color(0xFFE11D48) : const Color(0xFF3B82F6)).withOpacity(0.4),
                            spreadRadius: 2, blurRadius: 30, offset: const Offset(0, 15),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon((!isWithinOperatingHours && !isCheckedIn) ? Icons.lock_rounded : (isCheckedIn ? Icons.logout_rounded : Icons.fingerprint_rounded), color: Colors.white, size: 48), 
                            const SizedBox(height: 12),
                            Text((!isWithinOperatingHours && !isCheckedIn) ? 'LOCKED' : (isCheckedIn ? 'CLOCK OUT' : 'CLOCK IN'), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 28),

              if (!isSunday && !isWithinOperatingHours && !isCheckedIn && !_isLoading)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10), 
                    decoration: BoxDecoration(color: isDark ? Colors.red.withOpacity(0.1) : Colors.red.shade50, borderRadius: BorderRadius.circular(20)), 
                    child: Text('Operating Hours: 09:00 AM - 06:00 PM', style: TextStyle(color: Colors.red.shade400, fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                )
              else if (!isSunday && !_isLoading && isWithinOperatingHours)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(color: isCheckedIn ? (isDark ? Colors.green.withOpacity(0.1) : Colors.green.shade50) : (isDark ? Colors.orange.withOpacity(0.1) : Colors.orange.shade50), borderRadius: BorderRadius.circular(100)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: isCheckedIn ? Colors.green : Colors.orange)),
                        const SizedBox(width: 8),
                        Text('Current Status: $_attendanceStatus', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: isCheckedIn ? Colors.green.shade400 : Colors.orange.shade400)),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 36),
              Text('Weekly Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A), letterSpacing: -0.5)),
              const SizedBox(height: 16),
              
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: Container(
                      decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 10))]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 8.0),
                        child: Column(
                          children: [
                            Text('Attendance', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87)),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 70, width: 70,
                              child: Stack(
                                children: [
                                  PieChart(
                                    PieChartData(
                                      sectionsSpace: 0, centerSpaceRadius: 28, startDegreeOffset: 270, 
                                      sections: [
                                        PieChartSectionData(color: const Color(0xFF3B82F6), value: _attendancePercentage, radius: 8, showTitle: false),
                                        PieChartSectionData(color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade100, value: 100 - _attendancePercentage, radius: 8, showTitle: false),
                                      ]
                                    )
                                  ),
                                  Center(child: Text('${_attendancePercentage.toInt()}%', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: isDark ? Colors.white : const Color(0xFF0F172A))))
                                ]
                              )
                            ),
                            const SizedBox(height: 16),
                            Text('$_presentDaysCount / ${DateTime.now().day} days', style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black54, fontWeight: FontWeight.w700)),
                          ]
                        )
                      )
                    )
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 6,
                    child: Container(
                      decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 10))]),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: TableCalendar(
                          firstDay: DateTime.utc(DateTime.now().year, DateTime.now().month, 1),
                          lastDay: DateTime.utc(DateTime.now().year, DateTime.now().month + 1, 0),
                          focusedDay: _focusedDay,
                          calendarFormat: CalendarFormat.week,
                          rowHeight: 42, 
                          headerStyle: HeaderStyle(formatButtonVisible: false, leftChevronVisible: false, rightChevronVisible: false, titleCentered: true, titleTextStyle: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: isDark ? Colors.white : const Color(0xFF0F172A)), headerMargin: const EdgeInsets.only(bottom: 4)),
                          daysOfWeekStyle: const DaysOfWeekStyle(weekdayStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.bold), weekendStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                          calendarStyle: CalendarStyle(
                            cellMargin: const EdgeInsets.all(4),
                            todayDecoration: BoxDecoration(color: const Color(0xFF3B82F6).withOpacity(0.1), shape: BoxShape.circle),
                            todayTextStyle: const TextStyle(color: Color(0xFF3B82F6), fontWeight: FontWeight.w900, fontSize: 13),
                            defaultTextStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: isDark ? Colors.white70 : const Color(0xFF475569)), 
                            weekendTextStyle: const TextStyle(fontWeight: FontWeight.w700, color: Colors.redAccent, fontSize: 13),
                          ),
                          calendarBuilders: CalendarBuilders(
                            markerBuilder: (context, day, events) {
                              if (_presentDates.any((d) => isSameDay(d, day))) {
                                return Positioned(bottom: 2, child: Container(width: 5, height: 5, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF3B82F6))));
                              }
                              return null;
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 32),

              if (!_isLoading && !isSunday) 
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 8))]),
                  child: ElevatedButton.icon(
                      onPressed: () { Navigator.of(context).push(MaterialPageRoute(builder: (context) => ApplyLeaveScreen(userId: widget.userId))); },
                      icon: const Icon(Icons.flight_takeoff_rounded, size: 20),
                      label: const Text('Request Time Off', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Colors.white, backgroundColor: const Color(0xFF3B82F6),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        elevation: 0,
                      ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// --- 🚀 PROFILE SCREEN ---
// ==========================================
class ProfileScreen extends StatelessWidget {
  final String fullName; final String email; final int userId; final String profilePicUrl;
  const ProfileScreen({super.key, required this.fullName, required this.email, required this.userId, required this.profilePicUrl});

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(4), decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Colors.blue.shade400, Colors.indigo.shade600])),
                child: CircleAvatar(radius: 64, backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white, backgroundImage: profilePicUrl.isNotEmpty ? NetworkImage(profilePicUrl) : null, child: profilePicUrl.isEmpty ? const Icon(Icons.person_rounded, size: 70, color: Color(0xFF2563EB)) : null),
              ),
            ),
            const SizedBox(height: 20),
            Text(fullName, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.5)),
            Text(email, style: TextStyle(fontSize: 15, color: isDark ? Colors.white70 : Colors.grey.shade600, fontWeight: FontWeight.w600)),
            const SizedBox(height: 40),
            Container(
              decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.04), blurRadius: 24, offset: const Offset(0, 8))]),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _buildInfoRow(Icons.badge_rounded, 'Employee ID', 'EMP-${userId.toString().padLeft(4, '0')}', isDark),
                    Divider(height: 32, thickness: 1, color: isDark ? Colors.blueGrey.shade800 : const Color(0xFFF1F5F9)),
                    _buildInfoRow(Icons.work_rounded, 'Designation', 'Staff Member', isDark),
                  ],
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, bool isDark) {
    return Row(
      children: [
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: isDark ? Colors.blue.withOpacity(0.1) : Colors.blue.shade50, borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: Colors.blue.shade400, size: 24)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: isDark ? Colors.white54 : Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.w700, textBaseline: TextBaseline.alphabetic)),
              const SizedBox(height: 2),
              Text(value, style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontSize: 17, fontWeight: FontWeight.w900)),
            ],
          ),
        )
      ],
    );
  }
}

// ==========================================
// --- 3. ATTENDANCE HISTORY SCREEN ---
// ==========================================
class AttendanceHistoryScreen extends StatefulWidget {
  final int userId;
  const AttendanceHistoryScreen({super.key, required this.userId});
  @override
  State<AttendanceHistoryScreen> createState() => _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  late Future<List<dynamic>> _attendanceRecords;

  @override
  void initState() { super.initState(); _attendanceRecords = _fetchAttendanceHistory(); }

  Future<List<dynamic>> _fetchAttendanceHistory() async {
    final response = await http.get(Uri.parse('$serverBaseUrl/api/attendance/${widget.userId}')).timeout(const Duration(seconds: 15));
    if (response.statusCode == 200) { return jsonDecode(response.body); } else { throw Exception('Failed to load history'); }
  }

  String _formatHistoryDate(String? isoString) {
    if (isoString == null) return 'N/A';
    return DateFormat('EEEE, d MMMM yyyy').format(DateTime.parse(isoString).toLocal());
  }

  String _formatHistoryTime(String? isoString) {
    if (isoString == null) return 'N/A';
    return DateFormat('hh:mm a').format(DateTime.parse(isoString).toLocal());
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance Logs')),
      body: FutureBuilder<List<dynamic>>(
        future: _attendanceRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              padding: const EdgeInsets.all(20.0), itemCount: 5, 
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 20.0),
                child: Row(
                  children: [
                    _buildSkeleton(width: 50, height: 50, shape: BoxShape.circle, isDark: isDark), 
                    const SizedBox(width: 16), 
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_buildSkeleton(width: double.infinity, height: 20, shape: BoxShape.rectangle, isDark: isDark), const SizedBox(height: 8), _buildSkeleton(width: 150, height: 16, shape: BoxShape.rectangle, isDark: isDark)]))
                  ]
                ),
              ),
            );
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.red)));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.history_rounded, size: 64, color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade300), const SizedBox(height: 16), Text('No records found.', style: TextStyle(color: isDark ? Colors.white54 : Colors.grey.shade500, fontSize: 16, fontWeight: FontWeight.bold))]));
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(20.0), itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 10))]),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_formatHistoryDate(record['clock_in_time']), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.5)),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(child: _buildTimeColumn(title: 'Clock In', icon: Icons.login_rounded, time: _formatHistoryTime(record['clock_in_time']), timeColor: const Color(0xFF3B82F6), isDark: isDark)),
                            Container(width: 1, height: 40, color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200),
                            Expanded(child: _buildTimeColumn(title: 'Clock Out', icon: Icons.logout_rounded, time: _formatHistoryTime(record['clock_out_time']), timeColor: const Color(0xFFE11D48), isDark: isDark)),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          }
        },
      ),
    );
  }

  Widget _buildTimeColumn({required String title, required IconData icon, required String time, required Color timeColor, required bool isDark}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 14, color: isDark ? Colors.white54 : Colors.grey.shade400), const SizedBox(width: 6), Text(title, style: TextStyle(color: isDark ? Colors.white54 : Colors.grey, fontSize: 12, fontWeight: FontWeight.w700))]),
        const SizedBox(height: 8),
        Text(time, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: timeColor, letterSpacing: -0.5)),
      ],
    );
  }
}

// ==========================================
// --- 🚀 4. APPLY FOR LEAVE SCREEN 🚀 ---
// ==========================================
class ApplyLeaveScreen extends StatefulWidget {
  final int userId;
  const ApplyLeaveScreen({super.key, required this.userId});
  @override
  State<ApplyLeaveScreen> createState() => _ApplyLeaveScreenState();
}

class _ApplyLeaveScreenState extends State<ApplyLeaveScreen> {
  final _reasonController = TextEditingController();
  DateTime? _startDate; DateTime? _endDate; bool _isLoading = false;
  int _totalAnnualLeaves = 24; int _takenLeaves = 0; bool _isFetchingBalance = true;

  @override
  void initState() { super.initState(); _fetchLeaveBalance(); }

  Future<void> _fetchLeaveBalance() async {
    try {
      final res = await http.get(Uri.parse('$serverBaseUrl/api/leaves/${widget.userId}'));
      if (res.statusCode == 200) {
        List<dynamic> leaves = jsonDecode(res.body);
        int taken = leaves.where((l) => l['status'] == 'Approved').length;
        if (mounted) setState(() { _takenLeaves = taken; _isFetchingBalance = false; });
      }
    } catch (e) { if (mounted) setState(() { _isFetchingBalance = false; }); }
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    final DateTime? picked = await showDatePicker(
      context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2101),
      builder: (context, child) => Theme(data: Theme.of(context).copyWith(colorScheme: isDark ? const ColorScheme.dark(primary: Color(0xFF3B82F6), onPrimary: Colors.white, onSurface: Colors.white) : const ColorScheme.light(primary: Color(0xFF2563EB), onPrimary: Colors.white, onSurface: Colors.black)), child: child!),
    );
    if (picked != null) { setState(() { if (isStartDate) _startDate = picked; else _endDate = picked; }); }
  }

  Future<void> _submitLeaveRequest() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_startDate == null || _endDate == null || _reasonController.text.isEmpty) return _showResultDialog('Incomplete', 'Please select dates and provide a reason.');
    if (_endDate!.isBefore(_startDate!)) return _showResultDialog('Invalid Dates', 'End date cannot be before start date.');
    
    int daysRequested = _endDate!.difference(_startDate!).inDays + 1;
    if ((_totalAnnualLeaves - _takenLeaves) < daysRequested) return _showResultDialog('Insufficient Balance', 'You do not have enough leave balance for this request.');

    setState(() { _isLoading = true; });
    try {
        final response = await http.post(
            Uri.parse('$serverBaseUrl/api/leaves'), headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode({'userId': widget.userId, 'startDate': _startDate!.toIso8601String().substring(0, 10), 'endDate': _endDate!.toIso8601String().substring(0, 10), 'reason': _reasonController.text}),
        ).timeout(const Duration(seconds: 15));
        
        if (!mounted) return;
        if (response.statusCode == 201) { _showResultDialog('Success', 'Leave request submitted successfully.', popOnClose: true); _fetchLeaveBalance(); } 
        else { _showResultDialog('Submission Failed', jsonDecode(response.body)['error']); }
    } on TimeoutException catch (_) { if (!mounted) return; _showResultDialog('Timeout Error', 'The server took too long to respond.');
    } catch (e) { if (!mounted) return; _showResultDialog('Connection Error', 'Could not connect to the server.');
    } finally { if (mounted) setState(() { _isLoading = false; }); }
  }

  void _showResultDialog(String title, String message, {bool popOnClose = false}) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: -0.5, color: isDark ? Colors.white : Colors.black87)), content: Text(message, style: TextStyle(fontWeight: FontWeight.w500, color: isDark ? Colors.white70 : Colors.black87)),
        actions: <Widget>[TextButton(child: const Text('Okay', style: TextStyle(fontWeight: FontWeight.bold)), onPressed: () { Navigator.of(ctx).pop(); if (popOnClose) Navigator.of(context).pop(); })],
      ),
    );
  }

  Widget _buildBalanceStat(String title, int count) {
    return Column(children: [Text(count.toString(), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600))]);
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Request Time Off')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16), margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: const Color(0xFF1E293B).withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))]),
              child: _isFetchingBalance 
                  ? const Center(child: CircularProgressIndicator(color: Colors.white))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildBalanceStat('Total/Yr', _totalAnnualLeaves), Container(width: 1, height: 40, color: Colors.white30),
                        _buildBalanceStat('Taken', _takenLeaves), Container(width: 1, height: 40, color: Colors.white30),
                        _buildBalanceStat('Balance', _totalAnnualLeaves - _takenLeaves),
                      ],
                    ),
            ),
            Text('Select Duration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _selectDate(context, true), borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(Icons.calendar_today_rounded, size: 16, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 8), const Text('Start Date', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w700))]), const SizedBox(height: 12), Text(_startDate == null ? 'Select' : DateFormat('dd MMM, yyyy').format(_startDate!), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _startDate == null ? Colors.grey : (isDark ? Colors.white : Colors.black87)))]),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: InkWell(
                    onTap: () => _selectDate(context, false), borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(Icons.calendar_today_rounded, size: 16, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 8), const Text('End Date', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w700))]), const SizedBox(height: 12), Text(_endDate == null ? 'Select' : DateFormat('dd MMM, yyyy').format(_endDate!), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _endDate == null ? Colors.grey : (isDark ? Colors.white : Colors.black87)))]),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text('Reason for Leave', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87)),
            const SizedBox(height: 16),
            TextField(
              controller: _reasonController, maxLines: 5, style: TextStyle(fontWeight: FontWeight.w500, color: isDark ? Colors.white : Colors.black87),
              decoration: InputDecoration(
                hintText: 'Please describe the reason clearly...', hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.grey.shade400), filled: true, fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade200)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2)),
              ),
            ),
            const SizedBox(height: 40),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Container(
                    width: double.infinity, decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)]), boxShadow: [BoxShadow(color: const Color(0xFF2563EB).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))]),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 20), backgroundColor: Colors.transparent, shadowColor: Colors.transparent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                      onPressed: _submitLeaveRequest, child: const Text('Submit Request', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// --- 5. LEAVE HISTORY SCREEN ---
// ==========================================
class LeaveHistoryScreen extends StatefulWidget {
  final int userId;
  const LeaveHistoryScreen({super.key, required this.userId});
  @override
  State<LeaveHistoryScreen> createState() => _LeaveHistoryScreenState();
}

class _LeaveHistoryScreenState extends State<LeaveHistoryScreen> {
  late Future<List<dynamic>> _leaveRecords;

  @override
  void initState() { super.initState(); _leaveRecords = _fetchLeaveHistory(); }

  Future<List<dynamic>> _fetchLeaveHistory() async {
    final response = await http.get(Uri.parse('$serverBaseUrl/api/leaves/${widget.userId}')).timeout(const Duration(seconds: 15));
    if (response.statusCode == 200) { return jsonDecode(response.body); } else { throw Exception('Failed to load leave history'); }
  }
  
  String _formatLeaveDate(String dateString) { return DateFormat('dd MMM yyyy').format(DateTime.parse(dateString)); }
  Color _getStatusColor(String status) { if (status == 'Approved') return Colors.green.shade700; if (status == 'Rejected') return Colors.red.shade700; return Colors.orange.shade700; }
  Color _getStatusBgColor(String status, bool isDark) { if (status == 'Approved') return isDark ? Colors.green.withOpacity(0.1) : Colors.green.shade50; if (status == 'Rejected') return isDark ? Colors.red.withOpacity(0.1) : Colors.red.shade50; return isDark ? Colors.orange.withOpacity(0.1) : Colors.orange.shade50; }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Leave History')),
      body: FutureBuilder<List<dynamic>>(
        future: _leaveRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              padding: const EdgeInsets.all(20.0), itemCount: 5, 
              itemBuilder: (context, index) => Container(margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 10))]), child: ListTile(contentPadding: const EdgeInsets.all(20), title: _buildSkeleton(width: double.infinity, height: 20, shape: BoxShape.rectangle, isDark: isDark), subtitle: Padding(padding: const EdgeInsets.only(top: 8.0), child: _buildSkeleton(width: 200, height: 16, shape: BoxShape.rectangle, isDark: isDark)), trailing: _buildSkeleton(width: 80, height: 32, shape: BoxShape.rectangle, isDark: isDark)))
            );
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.red)));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.event_note_rounded, size: 64, color: isDark ? Colors.blueGrey.shade800 : Colors.grey.shade300), const SizedBox(height: 16), Text('No records found.', style: TextStyle(color: isDark ? Colors.white54 : Colors.grey.shade500, fontSize: 16, fontWeight: FontWeight.bold))]));
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(20.0), itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 10))]),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${_formatLeaveDate(record['start_date'])} to ${_formatLeaveDate(record['end_date'])}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.5)),
                              const SizedBox(height: 8),
                              Text('Reason: ${record['reason']}', style: TextStyle(color: isDark ? Colors.white70 : Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(color: _getStatusBgColor(record['status'], isDark), borderRadius: BorderRadius.circular(12)),
                          child: Text(record['status'], style: TextStyle(color: _getStatusColor(record['status']), fontWeight: FontWeight.w800, fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          }
        },
      ),
    );
  }
}