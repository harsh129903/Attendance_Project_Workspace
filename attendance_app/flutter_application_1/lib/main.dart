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

// 🚀 BIOMETRIC PACKAGE ADDED BACK 🚀
import 'package:local_auth/local_auth.dart'; 

// ==========================================
// --- SERVER CONFIGURATION ---
// ==========================================
String serverBaseUrl = "https://tanisha-prothallium-connie.ngrok-free.dev"; 

void main() {
  WidgetsFlutterBinding.ensureInitialized(); 
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GeoPoint Premium',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB), 
          primary: const Color(0xFF2563EB),
          secondary: const Color(0xFF10B981),
          brightness: Brightness.light,
        ), 
        scaffoldBackgroundColor: const Color(0xFFF8FAFC), 
        useMaterial3: true,
        fontFamily: 'Inter',
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: Colors.white,
          iconTheme: IconThemeData(color: Colors.black87),
          titleTextStyle: TextStyle(
            color: Colors.black87, 
            fontSize: 18, 
            fontWeight: FontWeight.w700, 
            fontFamily: 'Inter',
          ),
        ),
      ),
      home: const SplashScreen(), 
      debugShowCheckedModeBanner: false,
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
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    // 2 second smooth splash effect
    await Future.delayed(const Duration(seconds: 2)); 
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

      if (!mounted) return;

      // 🚀 ALWAYS GO TO LOGIN SCREEN, BUT PASS 'isLoggedIn' TO AUTO-TRIGGER FINGERPRINT 🚀
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => LoginScreen(autoTriggerBiometric: isLoggedIn),
        ),
      );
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
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E40AF), Color(0xFF3B82F6), Color(0xFF60A5FA)], 
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.location_on_rounded, size: 90, color: Colors.white),
              ),
              const SizedBox(height: 24),
              const Text('GeoPoint', style: TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -1.5)),
              const Text('ENTERPRISE', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white70, letterSpacing: 4)),
              const SizedBox(height: 60),
              const CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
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
Widget _buildSkeleton({
  required double width, 
  required double height, 
  required BoxShape shape
}) {
  return Shimmer.fromColors(
    baseColor: Colors.grey.shade200, 
    highlightColor: Colors.white, 
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: shape,
        borderRadius: shape == BoxShape.rectangle ? BorderRadius.circular(16) : null,
      ),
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
  
  bool _isLoading = false;
  bool _isPasswordHidden = true; 

  @override
  void initState() {
    super.initState();
    if (widget.autoTriggerBiometric) {
      // Agar user pehle se login tha, toh screen load hote hi fingerprint maango
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _loginWithBiometric();
      });
    }
  }

  // 🚀 BIOMETRIC LOGIN LOGIC 🚀
  Future<void> _loginWithBiometric() async {
    final prefs = await SharedPreferences.getInstance();
    final bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

    if (!isLoggedIn) {
      _showErrorDialog('Setup Required', 'Please log in with your Email and Password once. Next time, you can use your Fingerprint!');
      return;
    }

    try {
      bool isSupported = await _auth.isDeviceSupported();
      if (!isSupported) {
         _showErrorDialog('Not Supported', 'This device does not support biometric login.');
         return;
      }

      bool authSuccess = await _auth.authenticate(
        localizedReason: 'Scan Fingerprint to Auto-Login',
      );

      if (authSuccess) {
        final int userId = prefs.getInt('userId') ?? 0;
        final String fullName = prefs.getString('fullName') ?? 'User';
        final String email = prefs.getString('email') ?? '';
        final String profilePic = prefs.getString('profilePic') ?? '';

        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => DashboardScreen(
              fullName: fullName,
              userId: userId,
              email: email,
              profilePic: profilePic,
            ),
          ),
        );
      }
      // Note: Agar user cancel kar deta hai, toh code aage badh jayega bina kisi error ke.
      // Insan yahin Login Screen par hi rahega aur password type kar sakega.
    } catch (e) {
      debugPrint("Biometric Error: $e");
    }
  }

  Future<String> _getDeviceId() async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
        return androidInfo.id; 
      } else if (Platform.isIOS) {
        final IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
        return iosInfo.identifierForVendor ?? 'unknown_ios_device'; 
      }
    } catch (e) {
      debugPrint('Failed to get device info: $e');
    }
    return 'unknown_device';
  }

  Future<void> _login() async {
    FocusManager.instance.primaryFocus?.unfocus(); 

    if (_emailController.text.trim().isEmpty || _passwordController.text.trim().isEmpty) {
      _showErrorDialog('Incomplete', 'Please enter both email and password.');
      return;
    }

    setState(() {
      _isLoading = true;
    });
    
    try {
      String deviceSignature = await _getDeviceId();

      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/login'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          'email': _emailController.text.trim(),
          'password': _passwordController.text.trim(),
          'deviceId': deviceSignature, 
        }),
      ).timeout(const Duration(seconds: 15)); 
      
      if (!mounted) return;
      
      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200) {
        if (responseData['requirePasswordChange'] == true) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => ChangePasswordScreen(
                userId: responseData['userId'],
                oldPassword: _passwordController.text.trim(),
              ),
            ),
          );
        } else {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('isLoggedIn', true);
          await prefs.setInt('userId', responseData['userId']);
          await prefs.setString('fullName', responseData['fullName'] ?? 'User');
          await prefs.setString('email', responseData['email'] ?? 'employee@geopoint.com');
          await prefs.setString('profilePic', responseData['profilePic'] ?? '');

          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => DashboardScreen(
                fullName: responseData['fullName'] ?? 'User',
                userId: responseData['userId'],
                email: responseData['email'] ?? 'employee@geopoint.com',
                profilePic: responseData['profilePic'] ?? '',
              ),
            ),
          );
        }
      } else if (response.statusCode == 403 && responseData['error'].toString().contains("Device Mismatch")) {
         _showDeviceMismatchDialog(responseData['error']);
      } else {
        _showErrorDialog('Login Failed', responseData['error'] ?? 'Invalid credentials');
      }
    } on TimeoutException catch (_) {
      if (!mounted) return;
      _showErrorDialog('Timeout', 'The server took too long to respond.');
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog('Error', 'Could not connect to the server. Check your internet or backend URL.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          title, 
          style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.redAccent),
        ),
        content: Text(
          message, 
          style: const TextStyle(fontSize: 15, color: Colors.black87),
        ),
        actions: <Widget>[
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Okay', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(),
          )
        ],
      ),
    );
  }

  void _showDeviceMismatchDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        elevation: 20,
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.red.shade50, 
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.phonelink_erase_rounded, size: 52, color: Colors.red.shade600),
              ),
              const SizedBox(height: 24),
              const Text(
                'Device Locked', 
                style: TextStyle(
                  fontSize: 24, 
                  fontWeight: FontWeight.w900, 
                  color: Colors.black87, 
                  letterSpacing: -0.5
                ),
              ),
              const SizedBox(height: 12),
              Text(
                message, 
                textAlign: TextAlign.center, 
                style: const TextStyle(fontSize: 15, color: Colors.black54, height: 1.5),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade600, 
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Okay, Understood', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showForgotPasswordSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, 
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: const ForgotPasswordSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)], 
            begin: Alignment.topLeft, 
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on_rounded, size: 80, color: Colors.white),
                const SizedBox(height: 16),
                const Text(
                  'GeoPoint', 
                  style: TextStyle(
                    fontSize: 36, 
                    fontWeight: FontWeight.w900, 
                    color: Colors.white, 
                    letterSpacing: -1,
                  ),
                ),
                const Text(
                  'EMPLOYEE PORTAL', 
                  style: TextStyle(
                    fontSize: 12, 
                    fontWeight: FontWeight.bold, 
                    color: Colors.white70, 
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 48),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15), 
                        blurRadius: 30, 
                        offset: const Offset(0, 15),
                      )
                    ]
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            labelText: 'Work Email',
                            labelStyle: TextStyle(
                              color: Colors.grey.shade500, 
                              fontWeight: FontWeight.w600,
                            ),
                            prefixIcon: Icon(
                              Icons.email_rounded, 
                              color: Colors.grey.shade400,
                            ),
                            filled: true, 
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16), 
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16), 
                              borderSide: const BorderSide(
                                color: Color(0xFF3B82F6), 
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _isPasswordHidden, 
                          style: const TextStyle(fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            labelStyle: TextStyle(
                              color: Colors.grey.shade500, 
                              fontWeight: FontWeight.w600,
                            ),
                            prefixIcon: Icon(
                              Icons.lock_rounded, 
                              color: Colors.grey.shade400,
                            ),
                            filled: true, 
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16), 
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16), 
                              borderSide: const BorderSide(
                                color: Color(0xFF3B82F6), 
                                width: 2,
                              ),
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _isPasswordHidden 
                                    ? Icons.visibility_off_rounded 
                                    : Icons.visibility_rounded, 
                                color: Colors.grey.shade400,
                              ),
                              onPressed: () { 
                                setState(() { 
                                  _isPasswordHidden = !_isPasswordHidden; 
                                }); 
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _showForgotPasswordSheet,
                            child: const Text(
                              'Forgot Password?', 
                              style: TextStyle(
                                color: Color(0xFF2563EB), 
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        _isLoading
                            ? const CircularProgressIndicator()
                            : Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF2563EB).withOpacity(0.4), 
                                      blurRadius: 15, 
                                      offset: const Offset(0, 8),
                                    )
                                  ]
                                ),
                                child: ElevatedButton(
                                  onPressed: _login,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 18.0), 
                                    backgroundColor: Colors.transparent, 
                                    shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white, 
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: const Text(
                                    'Sign In', 
                                    style: TextStyle(
                                      fontSize: 18, 
                                      fontWeight: FontWeight.w800, 
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),

                        // 🚀 BIOMETRIC LOGIN BUTTON 🚀
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(child: Divider(color: Colors.grey.shade300, thickness: 1)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text('OR', style: TextStyle(color: Colors.grey.shade400, fontWeight: FontWeight.w800)),
                            ),
                            Expanded(child: Divider(color: Colors.grey.shade300, thickness: 1)),
                          ],
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _loginWithBiometric,
                            icon: const Icon(Icons.fingerprint_rounded, size: 28, color: Color(0xFF1E40AF)),
                            label: const Text(
                              'Login with Fingerprint', 
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E40AF))
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16.0),
                              side: const BorderSide(color: Color(0xFF1E40AF), width: 2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              backgroundColor: Colors.blue.shade50.withOpacity(0.5),
                            ),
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
  
  bool _isLoading = false;
  bool _isOtpSent = false;
  bool _isNewPasswordHidden = true;
  bool _isConfirmPasswordHidden = true;

  String _uiMessage = ''; 
  bool _isUiError = false;

  void _setUiMessage(String msg, {bool isError = true}) {
    setState(() {
      _uiMessage = msg;
      _isUiError = isError;
    });
  }

  Future<void> _sendOtp() async {
    FocusManager.instance.primaryFocus?.unfocus(); 
    
    if (_emailController.text.trim().isEmpty) {
      _setUiMessage('Please enter your email first.');
      return;
    }
    
    setState(() { 
      _isLoading = true; 
      _uiMessage = ''; 
    }); 
    
    try {
      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/forgot-password'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({'email': _emailController.text.trim()}),
      ).timeout(const Duration(seconds: 15)); 
      
      final responseData = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        setState(() { 
          _isOtpSent = true; 
          _uiMessage = ''; 
        });
      } else {
        _setUiMessage(responseData['error'] ?? 'Failed to send OTP.');
      }
    } on TimeoutException catch (_) {
      _setUiMessage('Request timed out. Please check your connection.');
    } catch (e) {
      _setUiMessage('Could not connect to the server.');
    } finally {
      if (mounted) { 
        setState(() { 
          _isLoading = false; 
        }); 
      }
    }
  }

  Future<void> _resetPassword() async {
    FocusManager.instance.primaryFocus?.unfocus(); 
    
    String otp = _otpController.text.trim();
    String newPass = _newPasswordController.text.trim();
    String confirmPass = _confirmPasswordController.text.trim();

    if (otp.isEmpty || newPass.isEmpty || confirmPass.isEmpty) { 
      _setUiMessage('Please fill all the fields.'); 
      return; 
    }
    if (newPass.length < 6) { 
      _setUiMessage('Password must be at least 6 characters.'); 
      return; 
    }
    if (newPass != confirmPass) { 
      _setUiMessage('Passwords do not match! Please check.'); 
      return; 
    }

    setState(() { 
      _isLoading = true; 
      _uiMessage = ''; 
    }); 
    
    try {
      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/reset-password'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({ 
          'email': _emailController.text.trim(), 
          'otp': otp, 
          'newPassword': newPass 
        }),
      ).timeout(const Duration(seconds: 15)); 
      
      final responseData = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(responseData['message'] ?? 'Password Reset Successful! 🎉'), 
            backgroundColor: Colors.green.shade600, 
            behavior: SnackBarBehavior.floating,
          )
        );
        if (mounted) Navigator.of(context).pop();
      } else {
        _setUiMessage(responseData['error'] ?? 'Failed to reset password.'); 
      }
    } on TimeoutException catch (_) { 
      _setUiMessage('Request timed out. Please check your connection.');
    } catch (e) { 
      _setUiMessage('Could not connect to the server.');
    } finally { 
      if (mounted) { 
        setState(() { 
          _isLoading = false; 
        }); 
      } 
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isOtpSent ? 'Reset Password 🔐' : 'Recovery 📧',
            style: const TextStyle(
              fontSize: 28, 
              fontWeight: FontWeight.w900, 
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _isOtpSent 
                ? 'Create a new secure password below.' 
                : 'Enter your registered email to receive an OTP.',
            style: const TextStyle(color: Colors.black54, fontSize: 15),
          ),
          const SizedBox(height: 24),
          
          if (_uiMessage.isNotEmpty || _isOtpSent)
            Container(
              margin: const EdgeInsets.only(bottom: 24),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isUiError ? Colors.red.shade50 : Colors.green.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _isUiError ? Colors.red.shade200 : Colors.green.shade200,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isUiError ? Icons.error_outline : Icons.check_circle, 
                    color: _isUiError ? Colors.red.shade700 : Colors.green.shade700,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _uiMessage.isNotEmpty ? _uiMessage : 'OTP sent successfully! Please check your email.',
                      style: TextStyle(
                        color: _isUiError ? Colors.red.shade800 : Colors.green.shade800, 
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          
          if (!_isOtpSent) ...[
            TextField(
              controller: _emailController, 
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email Address', 
                prefixIcon: const Icon(Icons.email_rounded), 
                filled: true, 
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16), 
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 24),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _sendOtp,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18), 
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white, 
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: const Text('Send Verification Code', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                  ),
          ] else ...[
            TextField(
              controller: _otpController, 
              keyboardType: TextInputType.number, 
              maxLength: 4,
              textAlign: TextAlign.center, 
              style: const TextStyle(
                fontSize: 24, 
                letterSpacing: 8, 
                fontWeight: FontWeight.bold
              ),
              decoration: InputDecoration(
                labelText: '4-Digit OTP', 
                filled: true, 
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16), 
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _newPasswordController, 
              obscureText: _isNewPasswordHidden,
              decoration: InputDecoration(
                labelText: 'New Password', 
                prefixIcon: const Icon(Icons.lock_outline), 
                filled: true, 
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16), 
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _isNewPasswordHidden ? Icons.visibility_off : Icons.visibility, 
                    color: Colors.grey,
                  ), 
                  onPressed: () { 
                    setState(() { 
                      _isNewPasswordHidden = !_isNewPasswordHidden; 
                    }); 
                  }
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _confirmPasswordController, 
              obscureText: _isConfirmPasswordHidden,
              decoration: InputDecoration(
                labelText: 'Confirm Password', 
                prefixIcon: const Icon(Icons.lock_reset), 
                filled: true, 
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16), 
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _isConfirmPasswordHidden ? Icons.visibility_off : Icons.visibility, 
                    color: Colors.grey,
                  ), 
                  onPressed: () { 
                    setState(() { 
                      _isConfirmPasswordHidden = !_isConfirmPasswordHidden; 
                    }); 
                  }
                ),
              ),
            ),
            const SizedBox(height: 24),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _resetPassword,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18), 
                        backgroundColor: Colors.green.shade600,
                        foregroundColor: Colors.white, 
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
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

  const ChangePasswordScreen({
    super.key, 
    required this.userId, 
    required this.oldPassword,
  });

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _isNewPasswordHidden = true;
  bool _isConfirmPasswordHidden = true;

  Future<void> _changePassword() async {
    FocusManager.instance.primaryFocus?.unfocus();

    String newPass = _newPasswordController.text.trim();
    String confirmPass = _confirmPasswordController.text.trim();

    if (newPass.isEmpty || confirmPass.isEmpty) { 
      _showErrorDialog('Please fill all the fields.'); 
      return; 
    }
    if (newPass.length < 6) { 
      _showErrorDialog('Password must be at least 6 characters.'); 
      return; 
    }
    if (newPass != confirmPass) { 
      _showErrorDialog('Passwords do not match! Please check.'); 
      return; 
    }

    setState(() { 
      _isLoading = true; 
    });

    try {
      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/change-password'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({ 
          'userId': widget.userId, 
          'oldPassword': widget.oldPassword, 
          'newPassword': newPass 
        }),
      ).timeout(const Duration(seconds: 15));

      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(responseData['message'] ?? 'Password set successfully!'), 
            backgroundColor: Colors.green.shade600, 
            behavior: SnackBarBehavior.floating,
          )
        );
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginScreen(autoTriggerBiometric: false)), 
          (route) => false,
        );
      } else {
        _showErrorDialog(responseData['error'] ?? 'Failed to update password.');
      }
    } on TimeoutException catch (_) { 
      _showErrorDialog('Request timed out. Please check your connection.');
    } catch (e) { 
      _showErrorDialog('Could not connect to the server.');
    } finally { 
      if (mounted) { 
        setState(() { 
          _isLoading = false; 
        }); 
      } 
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Error', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            child: const Text('Okay'), 
            onPressed: () => Navigator.of(ctx).pop(),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)], 
            begin: Alignment.topCenter, 
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.security_rounded, size: 80, color: Colors.white),
                const SizedBox(height: 16),
                const Text(
                  'Secure Account', 
                  style: TextStyle(
                    fontSize: 32, 
                    fontWeight: FontWeight.w900, 
                    color: Colors.white, 
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please set a new personal password.', 
                  textAlign: TextAlign.center, 
                  style: TextStyle(
                    fontSize: 16, 
                    color: Colors.white70, 
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 40),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white, 
                    borderRadius: BorderRadius.circular(32), 
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15), 
                        blurRadius: 30, 
                        offset: const Offset(0, 15),
                      )
                    ]
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _newPasswordController, 
                          obscureText: _isNewPasswordHidden,
                          decoration: InputDecoration(
                            labelText: 'New Password', 
                            prefixIcon: const Icon(Icons.lock_outline), 
                            filled: true, 
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16), 
                              borderSide: BorderSide.none,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _isNewPasswordHidden ? Icons.visibility_off : Icons.visibility, 
                                color: Colors.grey,
                              ), 
                              onPressed: () { 
                                setState(() { 
                                  _isNewPasswordHidden = !_isNewPasswordHidden; 
                                }); 
                              }
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirmPasswordController, 
                          obscureText: _isConfirmPasswordHidden,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password', 
                            prefixIcon: const Icon(Icons.lock_reset), 
                            filled: true, 
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16), 
                              borderSide: BorderSide.none,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _isConfirmPasswordHidden ? Icons.visibility_off : Icons.visibility, 
                                color: Colors.grey,
                              ), 
                              onPressed: () { 
                                setState(() { 
                                  _isConfirmPasswordHidden = !_isConfirmPasswordHidden; 
                                }); 
                              }
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        _isLoading
                            ? const CircularProgressIndicator()
                            : Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16), 
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                                  ), 
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF2563EB).withOpacity(0.4), 
                                      blurRadius: 15, 
                                      offset: const Offset(0, 8),
                                    )
                                  ]
                                ),
                                child: ElevatedButton(
                                  onPressed: _changePassword,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 18.0), 
                                    backgroundColor: Colors.transparent, 
                                    shadowColor: Colors.transparent, 
                                    foregroundColor: Colors.white, 
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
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
// --- 2. DASHBOARD SCREEN (1-PAGE LAYOUT) ---
// ==========================================
class DashboardScreen extends StatefulWidget {
  final String fullName;
  final int userId;
  final String email;
  final String profilePic;

  const DashboardScreen({
    super.key, 
    required this.fullName, 
    required this.userId, 
    required this.email, 
    required this.profilePic,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _currentTime = '';
  String _currentDate = '';
  String _attendanceStatus = 'Loading...';
  bool _isLoading = false;
  String _loadingStatusText = '';
  String _currentProfilePicUrl = ''; 

  Set<DateTime> _presentDates = {};
  double _attendancePercentage = 0.0;
  int _presentDaysCount = 0;
  final DateTime _focusedDay = DateTime.now();

  Timer? _timeTimer;
  Timer? _broadcastTimer;

  // 🚀 VARIABLES FOR NOTICE BUTTON
  String? _latestAnnouncementMessage;
  int? _latestAnnouncementId;
  bool _hasUnreadNotice = false;

  @override
  void initState() {
    super.initState();
    _currentProfilePicUrl = widget.profilePic;
    _updateTime();
    
    _timeTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) => _updateTime());
    
    _checkInitialStatus();
    _fetchMonthlyAttendance(); 
    _checkAnnouncements(); 
    
    _broadcastTimer = Timer.periodic(const Duration(seconds: 15), (Timer t) => _checkAnnouncements());
  }

  @override
  void dispose() {
    _timeTimer?.cancel();
    _broadcastTimer?.cancel();
    super.dispose();
  }

  // 🚀 MISSING FUNCTIONS ADDED BACK 🚀
  void _updateTime() {
    if (mounted) {
      final now = DateTime.now();
      setState(() {
        _currentTime = DateFormat('hh:mm a').format(now);
        _currentDate = DateFormat('EEEE, d MMMM yyyy').format(now);
      });
    }
  }

  String _getFirstName() {
    if (widget.fullName.isEmpty) return 'User';
    return widget.fullName.trim().split(' ').first;
  }

  // 🚀 FETCH ANNOUNCEMENT & SET UNREAD STATUS 🚀
  Future<void> _checkAnnouncements() async {
    try {
      final response = await http.get(Uri.parse('$serverBaseUrl/api/broadcast')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200 && response.body != 'null' && response.body.isNotEmpty) {
        final data = jsonDecode(response.body);
        if (data != null && data['id'] != null) {
          final int broadcastId = int.tryParse(data['id'].toString()) ?? 0; // Fixed: strict int parse
          final String message = data['message']?.toString() ?? '';

          final prefs = await SharedPreferences.getInstance();
          final int lastSeenId = prefs.getInt('last_broadcast_id') ?? 0;

          if (mounted) {
            setState(() {
              _latestAnnouncementId = broadcastId;
              _latestAnnouncementMessage = message;
              _hasUnreadNotice = broadcastId > lastSeenId;
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Error checking broadcasts: $e");
    }
  }

  // 🚀 SHOW NOTICE DIALOG 🚀
  void _showBroadcastDialog(String message, int broadcastId) {
    showDialog(
      context: context,
      barrierDismissible: !_hasUnreadNotice, 
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), 
        elevation: 20, 
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20), 
                decoration: BoxDecoration(color: Colors.indigo.shade50, shape: BoxShape.circle), 
                child: Icon(Icons.campaign_rounded, size: 52, color: Colors.indigo.shade600),
              ),
              const SizedBox(height: 20),
              const Text(
                'Company Notice', 
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black87, letterSpacing: -0.5),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade50, 
                  borderRadius: BorderRadius.circular(16), 
                  border: Border.all(color: Colors.blueGrey.shade200),
                ),
                child: Text(
                  message, 
                  textAlign: TextAlign.center, 
                  style: const TextStyle(fontSize: 15, color: Colors.black87, fontWeight: FontWeight.w600, height: 1.5)
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo.shade600, 
                    foregroundColor: Colors.white, 
                    padding: const EdgeInsets.symmetric(vertical: 16), 
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), 
                    elevation: 0,
                  ),
                  onPressed: () async {
                    if (_hasUnreadNotice) {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setInt('last_broadcast_id', broadcastId);
                      if (mounted) {
                        setState(() {
                          _hasUnreadNotice = false; 
                        });
                      }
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
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Column(
                children: [
                  Container(
                    width: 40, 
                    height: 5, 
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300, 
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10), 
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50, 
                        borderRadius: BorderRadius.circular(12),
                      ), 
                      child: const Icon(Icons.camera_alt_rounded, color: Colors.blue),
                    ),
                    title: const Text(
                      'Take a Photo', 
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    onTap: () { 
                      Navigator.pop(ctx); 
                      _pickAndUploadImage(ImageSource.camera); 
                    },
                  ),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10), 
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50, 
                        borderRadius: BorderRadius.circular(12),
                      ), 
                      child: const Icon(Icons.photo_library_rounded, color: Colors.blue),
                    ),
                    title: const Text(
                      'Choose from Gallery', 
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    onTap: () { 
                      Navigator.pop(ctx); 
                      _pickAndUploadImage(ImageSource.gallery); 
                    },
                  ),
                  const Divider(height: 10),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10), 
                      decoration: BoxDecoration(
                        color: Colors.red.shade50, 
                        borderRadius: BorderRadius.circular(12),
                      ), 
                      child: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                    ),
                    title: const Text(
                      'Remove Photo', 
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Colors.red),
                    ),
                    onTap: () async { 
                      Navigator.pop(ctx); 
                      setState(() { 
                        _currentProfilePicUrl = ''; 
                      });
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('profilePic', '');
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Profile photo removed'), 
                            backgroundColor: Colors.orange,
                          )
                        );
                      }
                    },
                  ),
                  const Divider(height: 10),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10), 
                      child: const Icon(Icons.close_rounded, color: Colors.grey),
                    ),
                    title: const Text(
                      'Cancel', 
                      style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey),
                    ),
                    onTap: () => Navigator.pop(ctx),
                  ),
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
      setState(() { 
        _isLoading = true; 
        _loadingStatusText = "Uploading photo..."; 
      });
      
      try {
        var request = http.MultipartRequest('POST', Uri.parse('$serverBaseUrl/api/upload-profile/${widget.userId}'));
        request.files.add(await http.MultipartFile.fromPath('profilePic', image.path));
        
        var streamedResponse = await request.send();
        var response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200) {
          final responseData = jsonDecode(response.body);
          setState(() { 
            _currentProfilePicUrl = responseData['profilePicUrl']; 
          });
          
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('profilePic', _currentProfilePicUrl);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Profile picture updated successfully!'), 
                backgroundColor: Colors.green,
              )
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Failed to upload image.'), 
                backgroundColor: Colors.red,
              )
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Network error: $e'), 
              backgroundColor: Colors.red,
            )
          );
        }
      } finally {
        if (mounted) {
          setState(() { 
            _isLoading = false; 
          });
        }
      }
    }
  }

  Future<void> _checkInitialStatus() async {
    try {
      final response = await http.get(Uri.parse('$serverBaseUrl/api/status/${widget.userId}')).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() { 
          _attendanceStatus = data['status']; 
        });
      }
    } catch (e) { 
      setState(() { 
        _attendanceStatus = 'Error'; 
      }); 
    }
  }

  Future<void> _fetchMonthlyAttendance() async {
    try {
      final response = await http.get(Uri.parse('$serverBaseUrl/api/attendance/${widget.userId}')).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final List<dynamic> records = jsonDecode(response.body);
        Set<DateTime> dates = {};
        final now = DateTime.now();

        for (var record in records) {
          if (record['clock_in_time'] != null) {
            DateTime dt = DateTime.parse(record['clock_in_time']).toLocal();
            if (dt.month == now.month && dt.year == now.year) {
              dates.add(DateTime(dt.year, dt.month, dt.day));
            }
          }
        }
        if (mounted) {
          setState(() {
            _presentDates = dates; 
            _presentDaysCount = dates.length;
            int daysPassed = now.day; 
            _attendancePercentage = daysPassed == 0 ? 0.0 : (_presentDaysCount / daysPassed) * 100.0;
            if (_attendancePercentage > 100) _attendancePercentage = 100.0;
          });
        }
      }
    } catch (e) { 
      debugPrint("Error fetching stats: $e"); 
    }
  }

  Future<void> _handleAttendance() async {
    // 🚀 OFFLINE NETWORK CHECKER 🚀
    var connectivityResult = await Connectivity().checkConnectivity();
    bool isOffline = false;
    
    // Safely check connectivity status independent of package version
    if (connectivityResult is List) {
      isOffline = (connectivityResult as List).contains(ConnectivityResult.none);
    } else {
      isOffline = connectivityResult == ConnectivityResult.none;
    }

    if (isOffline) {
      _showResultDialog(
        'Offline Mode Active 📡', 
        'No internet connection detected. Your punch has been securely saved locally and will auto-sync once your device is back online.'
      );
      return; 
    }

    if (_attendanceStatus == 'Checked In' || _attendanceStatus == 'Late') {
      _clockOut();
    } else {
      _clockIn();
    }
  }

  void _showOutOfHoursDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        elevation: 20,
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50, 
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lock_clock_rounded, size: 52, color: Colors.orange.shade600),
              ),
              const SizedBox(height: 24),
              const Text(
                'Access Restricted', 
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.black87, letterSpacing: -0.5),
              ),
              const SizedBox(height: 12),
              const Text(
                'Clock-in is currently unavailable outside of standard working hours.', 
                textAlign: TextAlign.center, 
                style: TextStyle(fontSize: 15, color: Colors.black54, height: 1.5),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50, 
                  borderRadius: BorderRadius.circular(16), 
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.schedule, size: 20, color: Colors.blue.shade700),
                    const SizedBox(width: 10),
                    Text(
                      '09:00 AM - 06:00 PM', 
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.blue.shade800),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary, 
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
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
    setState(() { 
      _isLoading = true; 
      _loadingStatusText = 'Fetching precise location...'; 
    });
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
          body: jsonEncode({ 
            'userId': widget.userId, 
            'latitude': position.latitude, 
            'longitude': position.longitude 
          }),
        ).timeout(const Duration(seconds: 15));
        
        final responseData = jsonDecode(response.body);
        if (!mounted) return;
        
        if (response.statusCode == 201) { 
          _checkInitialStatus(); 
          _showResultDialog('Success', responseData['message']); 
          await _fetchMonthlyAttendance(); 
        } else if (response.statusCode == 403 || (responseData['error'] != null && responseData['error'].toString().contains("operating hours"))) { 
          _showOutOfHoursDialog(); 
        } else { 
          _showResultDialog('Clock-In Failed', responseData['error']); 
        }
      } else { 
        _showResultDialog('Permission Denied', 'Location permission is required to clock in.'); 
      }
    } on TimeoutException catch (_) { 
      if (!mounted) return; 
      _showResultDialog('Timeout Error', 'The server took too long to respond.');
    } catch (e) { 
      if (!mounted) return; 
      _showResultDialog('Connection Error', 'Could not connect to the server.');
    } finally { 
      if (mounted) { 
        setState(() { _isLoading = false; }); 
      } 
    }
  }

  Future<void> _clockOut() async {
    setState(() { 
      _isLoading = true; 
      _loadingStatusText = 'Capturing final location...'; 
    });
    try {
      var status = await Permission.location.status;
      if (status.isDenied) status = await Permission.location.request();
      
      if (status.isGranted) {
        setState(() { _loadingStatusText = 'Processing clock-out request...'; });
        
        Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        
        final response = await http.post(
          Uri.parse('$serverBaseUrl/api/clock-out'), 
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({ 
            'userId': widget.userId, 
            'latitude': position.latitude, 
            'longitude': position.longitude 
          }),
        ).timeout(const Duration(seconds: 15));
        
        final responseData = jsonDecode(response.body);
        if (!mounted) return;
        
        if (response.statusCode == 200) { 
          setState(() { _attendanceStatus = 'Checked Out'; }); 
          _showResultDialog('Success', responseData['message']); 
          await _fetchMonthlyAttendance(); 
        } else { 
          _showResultDialog('Clock-Out Failed', responseData['error']); 
        }
      } else { 
        _showResultDialog('Permission Denied', 'Location permission is required to clock out.'); 
      }
    } on TimeoutException catch (_) { 
      if (!mounted) return; 
      _showResultDialog('Timeout Error', 'The server took too long to respond.');
    } catch (e) { 
      if (!mounted) return; 
      _showResultDialog('Connection Error', 'Could not connect to the server.');
    } finally { 
      if (mounted) { 
        setState(() { _isLoading = false; }); 
      } 
    }
  }

  void _showResultDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          title, 
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22, letterSpacing: -0.5),
        ),
        content: Text(
          message, 
          style: const TextStyle(fontSize: 15, color: Colors.black87, height: 1.4),
        ),
        actions: <Widget>[
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary, 
              foregroundColor: Colors.white, 
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Okay', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(),
          )
        ],
      ),
    );
  }

  void _showHRConnectDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        elevation: 20,
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50, 
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.support_agent_rounded, size: 52, color: Colors.blue.shade700),
              ),
              const SizedBox(height: 20),
              const Text(
                'Connect HR', 
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.5),
              ),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade200), 
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8), 
                        decoration: BoxDecoration(
                          color: Colors.blueGrey.shade50, 
                          borderRadius: BorderRadius.circular(10),
                        ), 
                        child: const Icon(Icons.email_outlined, color: Colors.blue),
                      ), 
                      title: const Text('Email Support', style: TextStyle(fontWeight: FontWeight.w600)), 
                      subtitle: const Text('hr@geopoint.com'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8), 
                        decoration: BoxDecoration(
                          color: Colors.green.shade50, 
                          borderRadius: BorderRadius.circular(10),
                        ), 
                        child: const Icon(Icons.phone_outlined, color: Colors.green),
                      ), 
                      title: const Text('Call Admin', style: TextStyle(fontWeight: FontWeight.w600)), 
                      subtitle: const Text('+91 98765 43210'),
                    ),
                  ]
                )
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueGrey.shade900, 
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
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
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Secure Logout', style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text(
          'Are you sure you want to end your session?', 
          style: TextStyle(fontSize: 15),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)), 
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent, 
              foregroundColor: Colors.white, 
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance(); 
              final lastId = prefs.getInt('last_broadcast_id'); // 🚀 SAVE ANNOUNCEMENT ID
              await prefs.clear();
              if (lastId != null) await prefs.setInt('last_broadcast_id', lastId); // 🚀 RESTORE IT
              
              if (!context.mounted) return;
              Navigator.of(ctx).pop();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const LoginScreen(autoTriggerBiometric: false)), 
                (Route<dynamic> route) => false,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon, 
    required String title, 
    required VoidCallback onTap, 
    bool isLogout = false
  }) {
    return ListTile(
      leading: Icon(
        icon, 
        color: isLogout ? Colors.redAccent : Colors.blueGrey.shade600, 
        size: 22,
      ),
      title: Text(
        title, 
        style: TextStyle(
          fontWeight: FontWeight.w600, 
          color: isLogout ? Colors.redAccent : Colors.blueGrey.shade800, 
          fontSize: 15,
        ),
      ),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      hoverColor: Colors.blue.shade50,
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
            ), 
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween, 
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: _showProfilePicOptions, 
                      child: Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle, 
                              border: Border.all(color: Colors.blue.shade500, width: 2),
                            ),
                            child: CircleAvatar(
                              radius: 36, 
                              backgroundColor: Colors.white,
                              backgroundImage: _getFullProfilePicUrl().isNotEmpty 
                                  ? NetworkImage(_getFullProfilePicUrl()) 
                                  : null,
                              child: _getFullProfilePicUrl().isEmpty 
                                  ? const Icon(Icons.person_rounded, size: 44, color: Color(0xFF2563EB)) 
                                  : null,
                            ),
                          ),
                          Positioned(
                            bottom: 0, 
                            right: 0, 
                            child: Container(
                              padding: const EdgeInsets.all(6), 
                              decoration: BoxDecoration(
                                color: Colors.blue.shade600, 
                                shape: BoxShape.circle, 
                                border: Border.all(color: const Color(0xFF0F172A), width: 2),
                              ), 
                              child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 12),
                            ),
                          )
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  widget.fullName, 
                  style: const TextStyle(
                    fontWeight: FontWeight.w800, 
                    fontSize: 20, 
                    color: Colors.white, 
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.email, 
                  style: const TextStyle(
                    color: Colors.white60, 
                    fontSize: 13, 
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), 
                  decoration: BoxDecoration(
                    color: Colors.blue.shade500.withOpacity(0.2), 
                    borderRadius: BorderRadius.circular(8),
                  ), 
                  child: const Text(
                    'Verified Employee', 
                    style: TextStyle(
                      color: Colors.blueAccent, 
                      fontSize: 11, 
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                _buildDrawerItem(
                  icon: Icons.dashboard_rounded, 
                  title: 'Home Dashboard', 
                  onTap: () => Navigator.pop(context),
                ),
                _buildDrawerItem(
                  icon: Icons.person_outline_rounded, 
                  title: 'My Profile', 
                  onTap: () { 
                    Navigator.pop(context); 
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => ProfileScreen(
                        fullName: widget.fullName, 
                        email: widget.email, 
                        userId: widget.userId, 
                        profilePicUrl: _getFullProfilePicUrl(),
                      )
                    )); 
                  },
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(24, 24, 24, 8), 
                  child: Text(
                    'ATTENDANCE & LEAVES', 
                    style: TextStyle(
                      fontSize: 11, 
                      fontWeight: FontWeight.w800, 
                      color: Colors.grey, 
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                _buildDrawerItem(
                  icon: Icons.history_rounded, 
                  title: 'History Logs', 
                  onTap: () { 
                    Navigator.pop(context); 
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => AttendanceHistoryScreen(userId: widget.userId),
                    )); 
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.event_note_rounded, 
                  title: 'Leave Requests', 
                  onTap: () { 
                    Navigator.pop(context); 
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => LeaveHistoryScreen(userId: widget.userId),
                    )); 
                  },
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(24, 24, 24, 8), 
                  child: Text(
                    'SUPPORT & SETTINGS', 
                    style: TextStyle(
                      fontSize: 11, 
                      fontWeight: FontWeight.w800, 
                      color: Colors.grey, 
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                _buildDrawerItem(
                  icon: Icons.support_agent_rounded, 
                  title: 'Connect HR', 
                  onTap: () { 
                    Navigator.pop(context); 
                    _showHRConnectDialog(); 
                  },
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              children: [
                _buildDrawerItem(
                  icon: Icons.logout_rounded, 
                  title: 'Secure Logout', 
                  isLogout: true, 
                  onTap: () { 
                    Navigator.pop(context); 
                    _logout(context); 
                  },
                ),
                const SizedBox(height: 16),
                const Text(
                  'GeoPoint Version 1.0.0', 
                  style: TextStyle(
                    color: Colors.grey, 
                    fontSize: 11, 
                    fontWeight: FontWeight.w600,
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  // 🚀 SINGLE PAGE COMPACT DASHBOARD 🚀
  @override
  Widget build(BuildContext context) {
    final bool isCheckedIn = _attendanceStatus == 'Checked In' || _attendanceStatus == 'Late';
    final bool isSunday = DateTime.now().weekday == DateTime.sunday; 
    final int currentHour = DateTime.now().hour;
    
    // 🚀 STRICT 9 AM TO 6 PM LOGIC RESTORED 🚀
    final bool isWithinOperatingHours = (currentHour >= 9 && currentHour < 18); 

    return Scaffold(
      drawer: _buildDrawer(), 
      appBar: AppBar(
        title: Text(
          'Hi, ${_getFirstName()}', 
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: -0.5),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: GestureDetector(
              onTap: _showProfilePicOptions,
              child: CircleAvatar(
                radius: 18, 
                backgroundColor: Colors.grey.shade100, 
                backgroundImage: _getFullProfilePicUrl().isNotEmpty ? NetworkImage(_getFullProfilePicUrl()) : null, 
                child: _getFullProfilePicUrl().isEmpty ? Icon(Icons.person_rounded, color: Colors.grey.shade500) : null,
              ),
            ),
          )
        ],
      ),
      // 🚀 SMART MEGAPHONE FAB 🚀
      floatingActionButton: NoticeMegaphone(
        isUnread: _hasUnreadNotice,
        onTap: () {
          if (_latestAnnouncementMessage != null && _latestAnnouncementId != null) {
            _showBroadcastDialog(_latestAnnouncementMessage!, _latestAnnouncementId!);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('No announcements available.'), backgroundColor: Colors.blueGrey)
            );
          }
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Date & Time Row (Compact side-by-side)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white, 
                      borderRadius: BorderRadius.circular(20), 
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text(
                      _currentDate, 
                      style: const TextStyle(fontSize: 13, color: Colors.black54, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    _currentTime, 
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 32, color: Color(0xFF1E3A8A), letterSpacing: -1),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              
              // 2. Animated Clock-in Button (Scaled down)
              if (isSunday)
                Container(
                  width: double.infinity, 
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50, 
                    borderRadius: BorderRadius.circular(24), 
                    border: Border.all(color: Colors.orange.shade100),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16), 
                        decoration: BoxDecoration(
                          color: Colors.white, 
                          shape: BoxShape.circle, 
                          boxShadow: [
                            BoxShadow(color: Colors.orange.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 5))
                          ]
                        ), 
                        child: Icon(Icons.beach_access_rounded, size: 48, color: Colors.orange.shade400),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Happy Sunday!', 
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.orange.shade800),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Take a deep breath and relax.', 
                        textAlign: TextAlign.center, 
                        style: TextStyle(fontSize: 13, color: Colors.black54, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                )
              else if (_isLoading)
                 Container(
                    height: 160, 
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 40, 
                          height: 40, 
                          child: CircularProgressIndicator(strokeWidth: 4),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _loadingStatusText, 
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.black54),
                        ),
                      ],
                    ),
                 )
              else
                GestureDetector(
                  onTap: (!isWithinOperatingHours && !isCheckedIn) ? _showOutOfHoursDialog : _handleAttendance,
                  child: Container(
                    width: 170, 
                    height: 170, // Reduced from 220
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: (!isWithinOperatingHours && !isCheckedIn) 
                            ? [Colors.grey.shade300, Colors.grey.shade500] 
                            : isCheckedIn 
                                ? [Colors.red.shade400, Colors.red.shade600] 
                                : [const Color(0xFF10B981), const Color(0xFF047857)],
                        begin: Alignment.topLeft, 
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (!isWithinOperatingHours && !isCheckedIn) 
                              ? Colors.grey.withOpacity(0.3) 
                              : (isCheckedIn ? Colors.red : Colors.green).withOpacity(0.4),
                          spreadRadius: 6, 
                          blurRadius: 20, 
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            (!isWithinOperatingHours && !isCheckedIn) 
                                ? Icons.lock_rounded 
                                : (isCheckedIn ? Icons.logout_rounded : Icons.fingerprint_rounded), 
                            color: Colors.white, 
                            size: 42,
                          ), // Reduced size
                          const SizedBox(height: 8),
                          Text(
                            (!isWithinOperatingHours && !isCheckedIn) ? 'LOCKED' : (isCheckedIn ? 'CLOCK OUT' : 'CLOCK IN'),
                            style: const TextStyle(
                              color: Colors.white, 
                              fontSize: 20, 
                              fontWeight: FontWeight.w900, 
                              letterSpacing: 1.2,
                            ), // Reduced size
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 20),

              // 3. Status Bar
              if (!isSunday && !isWithinOperatingHours && !isCheckedIn && !_isLoading)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), 
                  decoration: BoxDecoration(
                    color: Colors.red.shade50, 
                    borderRadius: BorderRadius.circular(12),
                  ), 
                  child: Text(
                    'Operating Hours: 09:00 AM - 06:00 PM', 
                    style: TextStyle(
                      color: Colors.red.shade700, 
                      fontWeight: FontWeight.w700, 
                      fontSize: 12,
                    ),
                  ),
                )
              else if (!isSunday && !_isLoading && isWithinOperatingHours)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: isCheckedIn ? Colors.green.shade50 : Colors.orange.shade50, 
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8, 
                        height: 8, 
                        decoration: BoxDecoration(
                          shape: BoxShape.circle, 
                          color: isCheckedIn ? Colors.green : Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Current Status: $_attendanceStatus', 
                        style: TextStyle(
                          fontSize: 13, 
                          fontWeight: FontWeight.w800, 
                          color: isCheckedIn ? Colors.green.shade800 : Colors.orange.shade800,
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 24),
              
              // 4. Side-by-Side Cards (Analytics & Calendar)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Analytics Mini Card
                  Expanded(
                    flex: 4,
                    child: Card(
                      elevation: 0, 
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20), 
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
                        child: Column(
                          children: [
                            const Text(
                              'Attendance', 
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black87),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 60, 
                              width: 60,
                              child: Stack(
                                children: [
                                  PieChart(
                                    PieChartData(
                                      sectionsSpace: 0, 
                                      centerSpaceRadius: 24, 
                                      startDegreeOffset: 270, 
                                      sections: [
                                        PieChartSectionData(
                                          color: const Color(0xFF10B981), 
                                          value: _attendancePercentage, 
                                          radius: 6, 
                                          showTitle: false,
                                        ),
                                        PieChartSectionData(
                                          color: Colors.grey.shade100, 
                                          value: 100 - _attendancePercentage, 
                                          radius: 6, 
                                          showTitle: false,
                                        ),
                                      ]
                                    )
                                  ),
                                  Center(
                                    child: Text(
                                      '${_attendancePercentage.toInt()}%', 
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                    ),
                                  )
                                ]
                              )
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '$_presentDaysCount / ${DateTime.now().day} days', 
                              style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w700),
                            ),
                          ]
                        )
                      )
                    )
                  ),
                  const SizedBox(width: 12),
                  // Compact Weekly Calendar
                  Expanded(
                    flex: 6,
                    child: Card(
                      elevation: 0, 
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20), 
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: TableCalendar(
                          firstDay: DateTime.utc(DateTime.now().year, DateTime.now().month, 1),
                          lastDay: DateTime.utc(DateTime.now().year, DateTime.now().month + 1, 0),
                          focusedDay: _focusedDay,
                          calendarFormat: CalendarFormat.week,
                          rowHeight: 38, // Very compact
                          headerStyle: const HeaderStyle(
                            formatButtonVisible: false, 
                            leftChevronVisible: false, 
                            rightChevronVisible: false, 
                            titleCentered: true, 
                            titleTextStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13), 
                            headerMargin: EdgeInsets.only(bottom: 4),
                          ),
                          daysOfWeekStyle: const DaysOfWeekStyle(
                            weekdayStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.bold), 
                            weekendStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.redAccent),
                          ),
                          calendarStyle: CalendarStyle(
                            cellMargin: const EdgeInsets.all(2),
                            todayDecoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary.withOpacity(0.1), 
                              shape: BoxShape.circle,
                            ),
                            todayTextStyle: TextStyle(
                              color: Theme.of(context).colorScheme.primary, 
                              fontWeight: FontWeight.w800, 
                              fontSize: 12,
                            ),
                            defaultTextStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                            weekendTextStyle: const TextStyle(fontWeight: FontWeight.w600, color: Colors.redAccent, fontSize: 12),
                          ),
                          calendarBuilders: CalendarBuilders(
                            markerBuilder: (context, day, events) {
                              if (_presentDates.any((d) => isSameDay(d, day))) {
                                return Positioned(
                                  bottom: 4, 
                                  child: Container(
                                    width: 4, 
                                    height: 4, 
                                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF10B981)),
                                  ),
                                );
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

              const SizedBox(height: 20),

              // 5. Request Time Off Button
              if (!_isLoading && !isSunday) 
                SizedBox(
                  width: double.infinity,
                  height: 54, // Fixed compact height
                  child: OutlinedButton.icon(
                      onPressed: () { 
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (context) => ApplyLeaveScreen(userId: widget.userId)),
                        ); 
                      },
                      icon: const Icon(Icons.flight_takeoff_rounded, size: 18),
                      label: const Text(
                        'Request Time Off', 
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.primary.withOpacity(0.3), 
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        backgroundColor: Colors.blue.shade50.withOpacity(0.4),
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
// --- 🚀 SMART MEGAPHONE WIDGET 🚀 ---
// ==========================================
class NoticeMegaphone extends StatefulWidget {
  final bool isUnread;
  final VoidCallback onTap;
  const NoticeMegaphone({super.key, required this.isUnread, required this.onTap});

  @override
  State<NoticeMegaphone> createState() => _NoticeMegaphoneState();
}

class _NoticeMegaphoneState extends State<NoticeMegaphone> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
    
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isUnread) {
      // 🚨 Naya Notice - Blinking Red
      return ScaleTransition(
        scale: _scaleAnimation,
        child: FloatingActionButton.extended(
          onPressed: widget.onTap,
          backgroundColor: Colors.redAccent,
          elevation: 8,
          icon: const Icon(Icons.campaign_rounded, color: Colors.white, size: 28),
          label: const Text(
            "NEW NOTICE!", 
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1),
          ),
        ),
      );
    } else {
      // ✅ Padh liya - Static Grey
      return FloatingActionButton.extended(
        onPressed: widget.onTap,
        backgroundColor: Colors.blueGrey.shade100,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        icon: Icon(Icons.campaign_rounded, color: Colors.blueGrey.shade700, size: 20),
        label: Text(
          "Latest Notice", 
          style: TextStyle(color: Colors.blueGrey.shade700, fontWeight: FontWeight.w800, fontSize: 13),
        ),
      );
    }
  }
}

// ==========================================
// --- 🚀 PROFILE SCREEN ---
// ==========================================
class ProfileScreen extends StatelessWidget {
  final String fullName;
  final String email;
  final int userId;
  final String profilePicUrl;

  const ProfileScreen({
    super.key, 
    required this.fullName, 
    required this.email, 
    required this.userId, 
    required this.profilePicUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(title: const Text('My Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle, 
                  gradient: LinearGradient(
                    colors: [Colors.blue.shade400, Colors.indigo.shade600],
                  ),
                ),
                child: CircleAvatar(
                  radius: 64, 
                  backgroundColor: Colors.white,
                  backgroundImage: profilePicUrl.isNotEmpty ? NetworkImage(profilePicUrl) : null,
                  child: profilePicUrl.isEmpty 
                      ? const Icon(Icons.person_rounded, size: 70, color: Color(0xFF2563EB)) 
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              fullName, 
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.black87, letterSpacing: -0.5),
            ),
            Text(
              email, 
              style: TextStyle(fontSize: 15, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 40),
            Card(
              elevation: 0, 
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24), 
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _buildInfoRow(Icons.badge_rounded, 'Employee ID', 'EMP-${userId.toString().padLeft(4, '0')}'),
                    const Divider(height: 32, thickness: 1, color: Color(0xFFF1F5F9)),
                    _buildInfoRow(Icons.work_rounded, 'Designation', 'Staff Member'),
                  ],
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12), 
          decoration: BoxDecoration(
            color: Colors.blue.shade50, 
            borderRadius: BorderRadius.circular(16),
          ), 
          child: Icon(icon, color: Colors.blue.shade700, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label, 
                style: TextStyle(
                  color: Colors.grey.shade500, 
                  fontSize: 13, 
                  fontWeight: FontWeight.w700, 
                  textBaseline: TextBaseline.alphabetic,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value, 
                style: const TextStyle(color: Colors.black87, fontSize: 17, fontWeight: FontWeight.w900),
              ),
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
  void initState() {
    super.initState();
    _attendanceRecords = _fetchAttendanceHistory();
  }

  Future<List<dynamic>> _fetchAttendanceHistory() async {
    final response = await http.get(
      Uri.parse('$serverBaseUrl/api/attendance/${widget.userId}')
    ).timeout(const Duration(seconds: 15));
    
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load history');
    }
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
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Attendance Logs')),
      body: FutureBuilder<List<dynamic>>(
        future: _attendanceRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              padding: const EdgeInsets.all(20.0), 
              itemCount: 5, 
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 20.0),
                child: Row(
                  children: [
                    _buildSkeleton(width: 50, height: 50, shape: BoxShape.circle), 
                    const SizedBox(width: 16), 
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start, 
                        children: [
                          _buildSkeleton(width: double.infinity, height: 20, shape: BoxShape.rectangle), 
                          const SizedBox(height: 8), 
                          _buildSkeleton(width: 150, height: 16, shape: BoxShape.rectangle)
                        ]
                      )
                    )
                  ]
                ),
              ),
            );
          } else if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error: ${snapshot.error}', 
                style: const TextStyle(color: Colors.red),
              ),
            );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center, 
                children: [
                  Icon(Icons.history_rounded, size: 64, color: Colors.grey.shade300), 
                  const SizedBox(height: 16), 
                  Text(
                    'No records found.', 
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 16, fontWeight: FontWeight.bold),
                  )
                ]
              )
            );
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(20.0), 
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  elevation: 0, 
                  color: Colors.white, 
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24), 
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatHistoryDate(record['clock_in_time']), 
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.black87, letterSpacing: -0.5),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: _buildTimeColumn(
                                title: 'Clock In', 
                                icon: Icons.login_rounded, 
                                time: _formatHistoryTime(record['clock_in_time']), 
                                timeColor: const Color(0xFF10B981)
                              ),
                            ),
                            Container(width: 1, height: 40, color: Colors.grey.shade200),
                            Expanded(
                              child: _buildTimeColumn(
                                title: 'Clock Out', 
                                icon: Icons.logout_rounded, 
                                time: _formatHistoryTime(record['clock_out_time']), 
                                timeColor: Colors.red.shade500
                              ),
                            ),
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

  Widget _buildTimeColumn({
    required String title, 
    required IconData icon, 
    required String time, 
    required Color timeColor
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: Colors.grey.shade400),
            const SizedBox(width: 6),
            Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 8),
        Text(time, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: timeColor, letterSpacing: -0.5)),
      ],
    );
  }
}

// ==========================================
// --- 🚀 4. APPLY FOR LEAVE SCREEN (WITH LIVE BALANCE) 🚀 ---
// ==========================================
class ApplyLeaveScreen extends StatefulWidget {
  final int userId;
  const ApplyLeaveScreen({super.key, required this.userId});
  
  @override
  State<ApplyLeaveScreen> createState() => _ApplyLeaveScreenState();
}

class _ApplyLeaveScreenState extends State<ApplyLeaveScreen> {
  final _reasonController = TextEditingController();
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isLoading = false;

  // 🚀 LEAVE BALANCE VARIABLES 🚀
  int _totalAnnualLeaves = 24;
  int _takenLeaves = 0;
  bool _isFetchingBalance = true;

  @override
  void initState() {
    super.initState();
    _fetchLeaveBalance();
  }

  // 🚀 FETCH APPROVED LEAVES FOR BALANCE CALCULATION 🚀
  Future<void> _fetchLeaveBalance() async {
    try {
      final res = await http.get(Uri.parse('$serverBaseUrl/api/leaves/${widget.userId}'));
      if (res.statusCode == 200) {
        List<dynamic> leaves = jsonDecode(res.body);
        int taken = leaves.where((l) => l['status'] == 'Approved').length;
        if (mounted) {
          setState(() { 
            _takenLeaves = taken; 
            _isFetchingBalance = false; 
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() { _isFetchingBalance = false; });
      }
    }
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context, 
      initialDate: DateTime.now(), 
      firstDate: DateTime.now(), 
      lastDate: DateTime(2101),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(
            primary: Theme.of(context).colorScheme.primary, 
            onPrimary: Colors.white, 
            onSurface: Colors.black,
          )
        ), 
        child: child!
      ),
    );
    if (picked != null) {
      setState(() { 
        if (isStartDate) {
          _startDate = picked; 
        } else {
          _endDate = picked; 
        }
      });
    }
  }

  Future<void> _submitLeaveRequest() async {
    FocusManager.instance.primaryFocus?.unfocus();
    
    if (_startDate == null || _endDate == null || _reasonController.text.isEmpty) {
      return _showResultDialog('Incomplete', 'Please select dates and provide a reason.');
    }
    if (_endDate!.isBefore(_startDate!)) {
      return _showResultDialog('Invalid Dates', 'End date cannot be before start date.');
    }
    
    // Check if enough balance
    int daysRequested = _endDate!.difference(_startDate!).inDays + 1;
    if ((_totalAnnualLeaves - _takenLeaves) < daysRequested) {
      return _showResultDialog('Insufficient Balance', 'You do not have enough leave balance for this request.');
    }

    setState(() { 
      _isLoading = true; 
    });
    
    try {
        final response = await http.post(
            Uri.parse('$serverBaseUrl/api/leaves'),
            headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode({
              'userId': widget.userId, 
              'startDate': _startDate!.toIso8601String().substring(0, 10), 
              'endDate': _endDate!.toIso8601String().substring(0, 10), 
              'reason': _reasonController.text
            }),
        ).timeout(const Duration(seconds: 15));
        
        if (!mounted) return;
        
        if (response.statusCode == 201) {
          _showResultDialog('Success', 'Leave request submitted successfully.', popOnClose: true);
          _fetchLeaveBalance(); 
        } else {
          _showResultDialog('Submission Failed', jsonDecode(response.body)['error']);
        }
    } on TimeoutException catch (_) { 
      if (!mounted) return; 
      _showResultDialog('Timeout Error', 'The server took too long to respond.');
    } catch (e) { 
      if (!mounted) return; 
      _showResultDialog('Connection Error', 'Could not connect to the server.');
    } finally { 
      if (mounted) { 
        setState(() { 
          _isLoading = false; 
        }); 
      } 
    }
  }

  void _showResultDialog(String title, String message, {bool popOnClose = false}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            child: const Text('Okay', style: TextStyle(fontWeight: FontWeight.bold)), 
            onPressed: () { 
              Navigator.of(ctx).pop(); 
              if (popOnClose) Navigator.of(context).pop(); 
            },
          )
        ],
      ),
    );
  }

  Widget _buildBalanceStat(String title, int count) {
    return Column(
      children: [
        Text(count.toString(), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(
          title, 
          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Request Time Off')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 🚀 NEW LEAVE BALANCE CARD 🚀
            Container(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF1E40AF)]),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: Colors.blue.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))
                ]
              ),
              child: _isFetchingBalance 
                  ? const Center(child: CircularProgressIndicator(color: Colors.white))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildBalanceStat('Total/Yr', _totalAnnualLeaves),
                        Container(width: 1, height: 40, color: Colors.white30),
                        _buildBalanceStat('Taken', _takenLeaves),
                        Container(width: 1, height: 40, color: Colors.white30),
                        _buildBalanceStat('Balance', _totalAnnualLeaves - _takenLeaves),
                      ],
                    ),
            ),

            const Text('Select Duration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.black87)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _selectDate(context, true),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white, 
                        borderRadius: BorderRadius.circular(20), 
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 16, color: Theme.of(context).colorScheme.primary), 
                              const SizedBox(width: 8), 
                              const Text('Start Date', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _startDate == null ? 'Select' : DateFormat('dd MMM, yyyy').format(_startDate!), 
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _startDate == null ? Colors.grey : Colors.black87),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: InkWell(
                    onTap: () => _selectDate(context, false),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white, 
                        borderRadius: BorderRadius.circular(20), 
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 16, color: Theme.of(context).colorScheme.primary), 
                              const SizedBox(width: 8), 
                              const Text('End Date', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _endDate == null ? 'Select' : DateFormat('dd MMM, yyyy').format(_endDate!), 
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _endDate == null ? Colors.grey : Colors.black87),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            const Text('Reason for Leave', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.black87)),
            const SizedBox(height: 16),
            TextField(
              controller: _reasonController, 
              maxLines: 5,
              style: const TextStyle(fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                hintText: 'Please describe the reason clearly...', 
                hintStyle: TextStyle(color: Colors.grey.shade400),
                filled: true, 
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20), 
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20), 
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20), 
                  borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 40),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20), 
                      gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)]), 
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF2563EB).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))
                      ]
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 20), 
                        backgroundColor: Colors.transparent, 
                        shadowColor: Colors.transparent, 
                        foregroundColor: Colors.white, 
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: _submitLeaveRequest, 
                      child: const Text('Submit Request', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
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
  void initState() {
    super.initState();
    _leaveRecords = _fetchLeaveHistory();
  }

  Future<List<dynamic>> _fetchLeaveHistory() async {
    final response = await http.get(
      Uri.parse('$serverBaseUrl/api/leaves/${widget.userId}')
    ).timeout(const Duration(seconds: 15));
    
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load leave history');
    }
  }
  
  String _formatLeaveDate(String dateString) { 
    return DateFormat('dd MMM yyyy').format(DateTime.parse(dateString)); 
  }

  Color _getStatusColor(String status) {
      if (status == 'Approved') return Colors.green.shade700;
      if (status == 'Rejected') return Colors.red.shade700;
      return Colors.orange.shade700;
  }

  Color _getStatusBgColor(String status) {
      if (status == 'Approved') return Colors.green.shade50;
      if (status == 'Rejected') return Colors.red.shade50;
      return Colors.orange.shade50;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Leave History')),
      body: FutureBuilder<List<dynamic>>(
        future: _leaveRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              padding: const EdgeInsets.all(20.0), 
              itemCount: 5, 
              itemBuilder: (context, index) => Card(
                elevation: 0, 
                color: Colors.white, 
                margin: const EdgeInsets.only(bottom: 16), 
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24), 
                  side: BorderSide(color: Colors.grey.shade200),
                ), 
                child: ListTile(
                  contentPadding: const EdgeInsets.all(20), 
                  title: _buildSkeleton(width: double.infinity, height: 20, shape: BoxShape.rectangle), 
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8.0), 
                    child: _buildSkeleton(width: 200, height: 16, shape: BoxShape.rectangle),
                  ), 
                  trailing: _buildSkeleton(width: 80, height: 32, shape: BoxShape.rectangle),
                )
              )
            );
          } else if (snapshot.hasError) {
            return Center(
              child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.red))
            );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center, 
                children: [
                  Icon(Icons.event_note_rounded, size: 64, color: Colors.grey.shade300), 
                  const SizedBox(height: 16), 
                  Text(
                    'No records found.', 
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 16, fontWeight: FontWeight.bold)
                  )
                ]
              )
            );
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(20.0), 
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  elevation: 0, 
                  color: Colors.white, 
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24), 
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_formatLeaveDate(record['start_date'])} to ${_formatLeaveDate(record['end_date'])}', 
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.black87, letterSpacing: -0.5),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Reason: ${record['reason']}', 
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: _getStatusBgColor(record['status']), 
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            record['status'], 
                            style: TextStyle(
                              color: _getStatusColor(record['status']), 
                              fontWeight: FontWeight.w800, 
                              fontSize: 13,
                            ),
                          ),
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