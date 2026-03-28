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
import 'package:device_info_plus/device_info_plus.dart'; // 🚀 IMPORT FOR DEVICE ID

// ==========================================
// --- SERVER CONFIGURATION ---
// ==========================================
String serverBaseUrl = "https://tanisha-prothallium-connie.ngrok-free.dev"; // Apni ngrok id yahan rakhein

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GeoPoint Attendance',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB), 
          brightness: Brightness.light,
        ), 
        scaffoldBackgroundColor: const Color(0xFFF8FAFC), 
        useMaterial3: true,
        fontFamily: 'Inter',
      ),
      home: const LoginScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// ==========================================
// --- REUSABLE SHIMMER SKELETON WIDGET ---
// ==========================================
Widget _buildSkeleton({required double width, required double height, required BoxShape shape}) {
  return Shimmer.fromColors(
    baseColor: Colors.grey.shade200, 
    highlightColor: Colors.grey.shade50, 
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: shape,
        borderRadius: shape == BoxShape.rectangle ? BorderRadius.circular(12) : null,
      ),
    ),
  );
}

// ==========================================
// --- 1. LOGIN SCREEN ---
// ==========================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _isPasswordHidden = true; 

  // 🚀 GET UNIQUE DEVICE ID FOR BINDING 🚀
  Future<String> _getDeviceId() async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
        return androidInfo.id; // Unique hardware ID for Android
      } else if (Platform.isIOS) {
        final IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
        return iosInfo.identifierForVendor ?? 'unknown_ios_device'; // Unique for iOS app vendor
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

    setState(() { _isLoading = true; });
    
    try {
      // 📱 Fetch device signature before calling API
      String deviceSignature = await _getDeviceId();

      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/login'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          'email': _emailController.text.trim(),
          'password': _passwordController.text.trim(),
          'deviceId': deviceSignature, // 🚀 SENDING DEVICE ID TO BACKEND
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
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => DashboardScreen(
                fullName: responseData['fullName'],
                userId: responseData['userId'],
              ),
            ),
          );
        }
      } 
      // 🚨 HANDLING DEVICE MISMATCH ERROR 🚨
      else if (response.statusCode == 403 && responseData['error'].toString().contains("Device Mismatch")) {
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
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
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

  // 🚀 BEAUTIFUL DEVICE MISMATCH DIALOG 🚀
  void _showDeviceMismatchDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        elevation: 10,
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.red.shade50, shape: BoxShape.circle),
                child: Icon(Icons.phonelink_erase_rounded, size: 48, color: Colors.red.shade600),
              ),
              const SizedBox(height: 20),
              const Text('Device Locked', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.black87)),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Colors.grey, height: 1.5)),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade600, foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
          gradient: LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on, size: 80, color: Colors.white),
                const SizedBox(height: 16),
                const Text('GeoPoint', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -1)),
                const SizedBox(height: 48),
                Card(
                  elevation: 20,
                  shadowColor: Colors.black.withOpacity(0.2),
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: 'Email', prefixIcon: const Icon(Icons.email_outlined),
                            filled: true, fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _isPasswordHidden, 
                          decoration: InputDecoration(
                            labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline),
                            filled: true, fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                            suffixIcon: IconButton(
                              icon: Icon(_isPasswordHidden ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                              onPressed: () { setState(() { _isPasswordHidden = !_isPasswordHidden; }); },
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _showForgotPasswordSheet,
                            child: Text('Forgot Password?', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _isLoading
                            ? SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: null, 
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                                    backgroundColor: Colors.blue.shade700.withOpacity(0.5),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                  child: const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
                                ),
                              )
                            : Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)]),
                                  boxShadow: [BoxShadow(color: const Color(0xFF2563EB).withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6))]
                                ),
                                child: ElevatedButton(
                                  onPressed: _login,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0), backgroundColor: Colors.transparent, shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                  child: const Text('Login', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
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

    setState(() { _isLoading = true; _uiMessage = ''; }); 
    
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
      if (mounted) { setState(() { _isLoading = false; }); }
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

    setState(() { _isLoading = true; _uiMessage = ''; }); 
    
    try {
      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/reset-password'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          'email': _emailController.text.trim(),
          'otp': otp,
          'newPassword': newPass,
        }),
      ).timeout(const Duration(seconds: 15)); 
      
      final responseData = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(responseData['message'] ?? 'Password Reset Successful! 🎉'),
            backgroundColor: Colors.green.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        if (mounted) Navigator.of(context).pop();
        
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(responseData['error'] ?? 'Failed to reset password.'),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        _setUiMessage(responseData['error'] ?? 'Failed to reset password.'); 
      }
    } on TimeoutException catch (_) {
      _setUiMessage('Request timed out. Please check your connection.');
    } catch (e) {
      _setUiMessage('Could not connect to the server.');
    } finally {
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isOtpSent ? 'Reset Password 🔐' : 'Forgot Password? 📧',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            _isOtpSent 
                ? 'Create a new password below.'
                : 'Enter your registered email address to receive an OTP.',
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          
          if (_uiMessage.isNotEmpty || _isOtpSent)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isUiError ? Colors.red.shade50 : Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _isUiError ? Colors.red.shade200 : Colors.green.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    _isUiError ? Icons.error_outline : Icons.check_circle, 
                    color: _isUiError ? Colors.red.shade700 : Colors.green.shade700
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _uiMessage.isNotEmpty ? _uiMessage : 'OTP successfully sent! Please check your email.',
                      style: TextStyle(
                        color: _isUiError ? Colors.red.shade800 : Colors.green.shade800, 
                        fontWeight: FontWeight.bold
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
                prefixIcon: const Icon(Icons.email_outlined),
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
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
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text('Send OTP', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),
          ] else ...[
            TextField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: InputDecoration(
                labelText: '4-Digit OTP',
                prefixIcon: const Icon(Icons.password),
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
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
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                suffixIcon: IconButton(
                  icon: Icon(_isNewPasswordHidden ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                  onPressed: () {
                    setState(() { _isNewPasswordHidden = !_isNewPasswordHidden; });
                  },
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
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                suffixIcon: IconButton(
                  icon: Icon(_isConfirmPasswordHidden ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                  onPressed: () {
                    setState(() { _isConfirmPasswordHidden = !_isConfirmPasswordHidden; });
                  },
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
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text('Verify & Reset Password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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

    setState(() { _isLoading = true; });

    try {
      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/change-password'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          'userId': widget.userId,
          'oldPassword': widget.oldPassword,
          'newPassword': newPass,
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
          ),
        );
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (Route<dynamic> route) => false,
        );
      } else {
        _showErrorDialog(responseData['error'] ?? 'Failed to update password.');
      }
    } on TimeoutException catch (_) {
      _showErrorDialog('Request timed out. Please check your connection.');
    } catch (e) {
      _showErrorDialog('Could not connect to the server.');
    } finally {
      if (mounted) { setState(() { _isLoading = false; }); }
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
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.security, size: 80, color: Colors.white),
                const SizedBox(height: 16),
                const Text(
                  'Account Security',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please set a new password to continue.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.white70),
                ),
                const SizedBox(height: 32),
                Card(
                  elevation: 20,
                  shadowColor: Colors.black.withOpacity(0.2),
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
                            fillColor: Colors.grey.shade50,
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
                                setState(() { _isNewPasswordHidden = !_isNewPasswordHidden; });
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _isConfirmPasswordHidden,
                          decoration: InputDecoration(
                            labelText: 'Confirm New Password',
                            prefixIcon: const Icon(Icons.lock_reset),
                            filled: true,
                            fillColor: Colors.grey.shade50,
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
                                setState(() { _isConfirmPasswordHidden = !_isConfirmPasswordHidden; });
                              },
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
                                    BoxShadow(color: const Color(0xFF2563EB).withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6))
                                  ]
                                ),
                                child: ElevatedButton(
                                  onPressed: _changePassword,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                  child: const Text('Update Password', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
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
// --- 2. DASHBOARD SCREEN (WITH CHART & CALENDAR) ---
// ==========================================
class DashboardScreen extends StatefulWidget {
  final String fullName;
  final int userId;
  const DashboardScreen({super.key, required this.fullName, required this.userId});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _currentTime = '';
  String _currentDate = '';
  String _attendanceStatus = 'Loading...';
  bool _isLoading = false;
  String _loadingStatusText = '';

  Set<DateTime> _presentDates = {};
  double _attendancePercentage = 0.0;
  int _presentDaysCount = 0;
  final DateTime _focusedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    _updateTime();
    Timer.periodic(const Duration(seconds: 1), (Timer t) => _updateTime());
    _checkInitialStatus();
    _fetchMonthlyAttendance(); 
  }

  void _updateTime() {
    if (mounted) {
      final now = DateTime.now();
      setState(() {
        _currentTime = DateFormat('hh:mm:ss a').format(now);
        _currentDate = DateFormat('EEEE, d MMMM yyyy').format(now);
      });
    }
  }

  Future<void> _checkInitialStatus() async {
    try {
      final response = await http.get(
        Uri.parse('$serverBaseUrl/api/status/${widget.userId}'),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _attendanceStatus = data['status'];
        });
      }
    } catch (e) {
      setState(() { _attendanceStatus = 'Error'; });
    }
  }

  Future<void> _fetchMonthlyAttendance() async {
    try {
      final response = await http.get(
        Uri.parse('$serverBaseUrl/api/attendance/${widget.userId}'),
      ).timeout(const Duration(seconds: 15));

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
      debugPrint("Error fetching monthly stats: $e");
    }
  }

  Future<void> _handleAttendance() async {
    if (_attendanceStatus == 'Checked In' || _attendanceStatus == 'Late') {
      _clockOut();
    } else {
      _clockIn();
    }
  }

  // 🚀 BEAUTIFUL "OUT OF HOURS" DIALOG 🚀
  void _showOutOfHoursDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        elevation: 10,
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lock_clock_rounded, size: 48, color: Colors.orange.shade600),
              ),
              const SizedBox(height: 20),
              const Text(
                'Access Restricted',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              const Text(
                'Clock-in is currently unavailable outside of standard working hours.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: Colors.grey, height: 1.5),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200)
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.schedule, size: 18, color: Colors.blue.shade700),
                    const SizedBox(width: 8),
                    Text(
                      '09:00 AM - 06:00 PM',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.blue.shade800),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
      if (status.isDenied) {
        status = await Permission.location.request();
      }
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
            'longitude': position.longitude,
          }),
        ).timeout(const Duration(seconds: 15));

        final responseData = jsonDecode(response.body);
        if (!mounted) return;
        
        if (response.statusCode == 201) {
          _checkInitialStatus(); 
          _showResultDialog('Success', responseData['message']);
          await _fetchMonthlyAttendance(); 
        } 
        // 🚀 Intercepting the specific Out of Hours error 🚀
        else if (response.statusCode == 403 || (responseData['error'] != null && responseData['error'].toString().contains("operating hours"))) {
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
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  Future<void> _clockOut() async {
    setState(() { 
      _isLoading = true; 
      _loadingStatusText = 'Capturing final location...';
    });

    try {
      var status = await Permission.location.status;
      if (status.isDenied) {
        status = await Permission.location.request();
      }
      if (status.isGranted) {
        setState(() { _loadingStatusText = 'Processing clock-out request...'; });
        
        Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        
        final response = await http.post(
          Uri.parse('$serverBaseUrl/api/clock-out'),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({
            'userId': widget.userId,
            'latitude': position.latitude,
            'longitude': position.longitude,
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
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  void _showResultDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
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

  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          TextButton(
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                (Route<dynamic> route) => false,
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isCheckedIn = _attendanceStatus == 'Checked In' || _attendanceStatus == 'Late';
    final bool isSunday = DateTime.now().weekday == DateTime.monday; // Current logic

    // 🚀 STRICT 9-TO-6 TIME LOCK LOGIC 🚀
    final int currentHour = DateTime.now().hour;
    // Check if current time is between 9 AM (9) and 6 PM (18)
    final bool isWithinOperatingHours = (currentHour >= 9 && currentHour < 18); 

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor, 
      appBar: AppBar(
        title: Text('Welcome, ${widget.fullName}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0.5,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Attendance History',
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => AttendanceHistoryScreen(userId: widget.userId),
              ));
            },
          ),
          IconButton(
            icon: const Icon(Icons.calendar_today),
            tooltip: 'Leave Requests',
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => LeaveHistoryScreen(userId: widget.userId),
              ));
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            tooltip: 'Logout',
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _currentTime,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 48, 
                    color: Theme.of(context).colorScheme.primary,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 2))
                  ]
                ),
                child: Text(
                  _currentDate,
                  style: const TextStyle(fontSize: 16, color: Colors.grey, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 24),
              
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.grey.shade200, width: 1)),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    children: [
                      SizedBox(
                        height: 80, width: 80,
                        child: Stack(
                          children: [
                            PieChart(
                              PieChartData(
                                sectionsSpace: 0,
                                centerSpaceRadius: 32,
                                startDegreeOffset: 270,
                                sections: [
                                  PieChartSectionData(
                                    color: Colors.green.shade500,
                                    value: _attendancePercentage,
                                    radius: 8,
                                    showTitle: false,
                                  ),
                                  PieChartSectionData(
                                    color: Colors.grey.shade100,
                                    value: 100 - _attendancePercentage,
                                    radius: 8,
                                    showTitle: false,
                                  ),
                                ],
                              ),
                            ),
                            Center(
                              child: Text(
                                '${_attendancePercentage.toInt()}%', 
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
                              ),
                            )
                          ]
                        )
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Monthly Attendance', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
                            const SizedBox(height: 6),
                            Text('$_presentDaysCount out of ${DateTime.now().day} days present', style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
                          ]
                        )
                      )
                    ]
                  )
                )
              ),
              const SizedBox(height: 16),

              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.grey.shade200, width: 1)),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: TableCalendar(
                    firstDay: DateTime.utc(DateTime.now().year, DateTime.now().month, 1),
                    lastDay: DateTime.utc(DateTime.now().year, DateTime.now().month + 1, 0),
                    focusedDay: _focusedDay,
                    calendarFormat: CalendarFormat.week,
                    headerStyle: const HeaderStyle(
                      formatButtonVisible: false, 
                      titleCentered: true,
                      titleTextStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)
                    ),
                    calendarStyle: CalendarStyle(
                      todayDecoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withOpacity(0.1), 
                        shape: BoxShape.circle
                      ),
                      todayTextStyle: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
                    ),
                    calendarBuilders: CalendarBuilders(
                      markerBuilder: (context, day, events) {
                        if (_presentDates.any((d) => isSameDay(d, day))) {
                          return Positioned(
                            bottom: 6,
                            child: Container(
                              width: 6, height: 6,
                              decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.green),
                            ),
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),
              
              if (!isSunday)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 12, height: 12,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: isCheckedIn ? Colors.green : Colors.orange),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Status: $_attendanceStatus',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isCheckedIn ? Colors.green.shade700 : Colors.orange.shade700,
                      ),
                    ),
                  ],
                ),
              
              const SizedBox(height: 16),
              
              if (isSunday)
                Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: Colors.orange.shade100, width: 1)
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(36),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.orange.shade100, Colors.orange.shade50],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: Colors.orange.withOpacity(0.15), blurRadius: 20, offset: const Offset(0, 10))
                            ]
                          ),
                          child: Icon(Icons.beach_access_rounded, size: 80, color: Colors.orange.shade600),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          'Happy Sunday! 🌴',
                          style: TextStyle(
                            fontSize: 28, 
                            fontWeight: FontWeight.w800, 
                            color: Colors.orange.shade700,
                            letterSpacing: -0.5
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Take a deep breath, relax, and enjoy your well-deserved day off.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 15, color: Colors.grey, height: 1.6, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                )
              else 
                _isLoading
                    ? Column(
                        children: [
                          const SizedBox(height: 20,),
                          SizedBox(
                            width: 80,
                            height: 80,
                            child: CircularProgressIndicator(
                              strokeWidth: 6,
                              valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            _loadingStatusText,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          GestureDetector(
                            // 🚀 SMART TAP LOGIC WITH NEW DIALOG 🚀
                            onTap: (!isWithinOperatingHours && !isCheckedIn) 
                                ? _showOutOfHoursDialog 
                                : _handleAttendance,
                            child: Container(
                              margin: const EdgeInsets.only(top: 10),
                              width: 170, 
                              height: 170,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  // Grey color if locked
                                  colors: (!isWithinOperatingHours && !isCheckedIn)
                                      ? [Colors.grey.shade400, Colors.grey.shade600]
                                      : isCheckedIn
                                          ? [Colors.red.shade400, Colors.red.shade600]
                                          : [const Color(0xFF34A853), const Color(0xFF188038)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (!isWithinOperatingHours && !isCheckedIn)
                                        ? Colors.grey.withOpacity(0.4)
                                        : (isCheckedIn ? Colors.red.shade400 : const Color(0xFF34A853)).withOpacity(0.4),
                                    spreadRadius: 4,
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  (!isWithinOperatingHours && !isCheckedIn) ? 'Locked' : (isCheckedIn ? 'Clock Out' : 'Clock In'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Warning Text if locked
                          if (!isWithinOperatingHours && !isCheckedIn) ...[
                            const SizedBox(height: 16),
                            const Text('Operating Hours: 09:00 AM - 06:00 PM', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 14)),
                          ]
                        ],
                      ),
              const SizedBox(height: 24),
              if (!_isLoading && !isSunday) 
                OutlinedButton.icon(
                    onPressed: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) => ApplyLeaveScreen(userId: widget.userId),
                        ));
                    },
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Request Leave', style: TextStyle(fontWeight: FontWeight.w600)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      side: BorderSide(color: Theme.of(context).colorScheme.primary.withOpacity(0.3), width: 1.5),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      backgroundColor: Colors.white,
                    ),
                )
            ],
          ),
        ),
      ),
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
      Uri.parse('$serverBaseUrl/api/attendance/${widget.userId}'),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load attendance history');
    }
  }

  String _formatHistoryDate(String? isoString) {
    if (isoString == null) return 'N/A';
    final DateTime dateTime = DateTime.parse(isoString).toLocal();
    return DateFormat('EEEE, d MMMM yyyy').format(dateTime);
  }

  String _formatHistoryTime(String? isoString) {
    if (isoString == null) return 'N/A';
    final DateTime dateTime = DateTime.parse(isoString).toLocal();
    return DateFormat('hh:mm a').format(dateTime);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Attendance History', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent, 
        elevation: 0.5,
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _attendanceRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: 5,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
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
                          _buildSkeleton(width: 150, height: 16, shape: BoxShape.rectangle),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.red)));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No attendance records found.', style: TextStyle(color: Colors.grey)));
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  elevation: 0, 
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Colors.grey.shade200), 
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatHistoryDate(record['clock_in_time']),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: Colors.black87
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: _buildTimeColumn(
                                title: 'Clock In', 
                                icon: Icons.login_rounded,
                                time: _formatHistoryTime(record['clock_in_time']), 
                                timeColor: Colors.green.shade700
                              ),
                            ),
                            Container(width: 1, height: 40, color: Colors.grey.shade200),
                            Expanded(
                              child: _buildTimeColumn(
                                title: 'Clock Out', 
                                icon: Icons.logout_rounded,
                                time: _formatHistoryTime(record['clock_out_time']), 
                                timeColor: Colors.red.shade700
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

  Widget _buildTimeColumn({required String title, required IconData icon, required String time, required Color timeColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: Colors.grey.shade500),
            const SizedBox(width: 4),
            Text(title, style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w500)),
          ],
        ),
        const SizedBox(height: 6),
        Text(time, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: timeColor, letterSpacing: -0.5)),
      ],
    );
  }
}

// ==========================================
// --- 4. APPLY FOR LEAVE SCREEN ---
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

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).colorScheme.primary,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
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
      _showResultDialog('Incomplete', 'Please select dates and provide a reason.');
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      _showResultDialog('Invalid Dates', 'End date cannot be before start date.');
      return;
    }

    setState(() { _isLoading = true; });

    try {
        final response = await http.post(
            Uri.parse('$serverBaseUrl/api/leaves'),
            headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode({
                'userId': widget.userId,
                'startDate': _startDate!.toIso8601String().substring(0, 10), 
                'endDate': _endDate!.toIso8601String().substring(0, 10),
                'reason': _reasonController.text,
            }),
        ).timeout(const Duration(seconds: 15));

        if (!mounted) return;
        
        if (response.statusCode == 201) {
            _showResultDialog('Success', 'Leave request submitted successfully.', popOnClose: true);
        } else {
            final responseData = jsonDecode(response.body);
            _showResultDialog('Submission Failed', responseData['error']);
        }
    } on TimeoutException catch (_) {
        if (!mounted) return;
        _showResultDialog('Timeout Error', 'The server took too long to respond.');
    } catch (e) {
        if (!mounted) return;
        _showResultDialog('Connection Error', 'Could not connect to the server.');
    } finally {
        if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  void _showResultDialog(String title, String message, {bool popOnClose = false}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            child: const Text('Okay'),
            onPressed: () {
                Navigator.of(ctx).pop();
                if (popOnClose) {
                    Navigator.of(context).pop();
                }
            },
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Apply for Leave', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)), 
        backgroundColor: Colors.white, 
        elevation: 0.5,
        surfaceTintColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select Duration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _selectDate(context, true),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200)
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 16, color: Theme.of(context).colorScheme.primary),
                              const SizedBox(width: 8),
                              const Text('Start Date', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w500)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _startDate == null ? 'Select' : DateFormat('dd MMM, yyyy').format(_startDate!),
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _startDate == null ? Colors.grey : Colors.black),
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
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200)
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 16, color: Theme.of(context).colorScheme.primary),
                              const SizedBox(width: 8),
                              const Text('End Date', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w500)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _endDate == null ? 'Select' : DateFormat('dd MMM, yyyy').format(_endDate!),
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _endDate == null ? Colors.grey : Colors.black),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            const Text('Reason for Leave', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87)),
            const SizedBox(height: 16),
            TextField(
              controller: _reasonController,
              decoration: InputDecoration(
                hintText: 'Please describe the reason...',
                hintStyle: const TextStyle(color: Colors.grey),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade200)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade200)),
              ),
              maxLines: 5,
            ),
            const SizedBox(height: 40),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                      ),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF2563EB).withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6))
                      ]
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _submitLeaveRequest,
                      child: const Text('Submit Request', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
      Uri.parse('$serverBaseUrl/api/leaves/${widget.userId}'),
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
      switch (status) {
          case 'Approved':
              return Colors.green.shade700;
          case 'Rejected':
              return Colors.red.shade700;
          default:
              return Colors.orange.shade700;
      }
  }

  Color _getStatusBgColor(String status) {
      switch (status) {
          case 'Approved':
              return Colors.green.shade50;
          case 'Rejected':
              return Colors.red.shade50;
          default:
              return Colors.orange.shade50;
      }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Leave History', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)), 
        backgroundColor: Colors.white, 
        surfaceTintColor: Colors.transparent,
        elevation: 0.5,
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _leaveRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: 5,
              itemBuilder: (context, index) => Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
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
                ),
              ),
            );
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.red)));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No leave records found.', style: TextStyle(color: Colors.grey)));
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  elevation: 0, 
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Colors.grey.shade200), 
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_formatLeaveDate(record['start_date'])} to ${_formatLeaveDate(record['end_date'])}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Colors.black87),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Reason: ${record['reason']}',
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: _getStatusBgColor(record['status']),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                              record['status'],
                              style: TextStyle(color: _getStatusColor(record['status']), fontWeight: FontWeight.w700, fontSize: 13),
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