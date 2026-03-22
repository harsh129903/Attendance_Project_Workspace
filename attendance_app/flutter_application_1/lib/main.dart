import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shimmer/shimmer.dart'; 

// ==========================================
// --- SERVER CONFIGURATION ---
// IMPORTANT: Update this URL whenever you restart Ngrok.
// Do NOT add a trailing slash (/) at the end.
// ==========================================
String serverBaseUrl = "https://tanisha-prothallium-connie.ngrok-free.dev";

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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0D47A1)), 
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

  Future<void> _login() async {
    FocusManager.instance.primaryFocus?.unfocus(); 

    if (_emailController.text.trim().isEmpty || _passwordController.text.trim().isEmpty) {
      _showErrorDialog('Please enter both email and password.');
      return;
    }

    setState(() { _isLoading = true; });
    
    try {
      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/login'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: jsonEncode({
          'email': _emailController.text.trim(),
          'password': _passwordController.text.trim(),
        }),
      ).timeout(const Duration(seconds: 15)); 
      
      if (!mounted) return;
      
      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => DashboardScreen(
              fullName: responseData['fullName'],
              userId: responseData['userId'],
            ),
          ),
        );
      } else {
        _showErrorDialog('Login Failed: ${responseData['error']}');
      }
    } on TimeoutException catch (_) {
      if (!mounted) return;
      _showErrorDialog('Connection Timeout: The server took too long to respond. Please check your Ngrok URL and internet connection.');
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog('Connection Error: Could not connect to the server. Please verify the server is running.');
    } finally {
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Login Issue', style: TextStyle(fontWeight: FontWeight.bold)),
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
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue.shade800, Colors.blue.shade600],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on, size: 80, color: Colors.white),
                const SizedBox(height: 20),
                const Text(
                  'GeoPoint',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 40),
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      children: [
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: 'Email',
                            prefixIcon: const Icon(Icons.email_outlined),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _passwordController,
                          obscureText: _isPasswordHidden, 
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _isPasswordHidden ? Icons.visibility_off : Icons.visibility,
                                color: Colors.grey,
                              ),
                              onPressed: () {
                                setState(() {
                                  _isPasswordHidden = !_isPasswordHidden;
                                });
                              },
                            ),
                          ),
                        ),
                        
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _showForgotPasswordSheet,
                            child: Text(
                              'Forgot Password?',
                              style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),

                        const SizedBox(height: 10),
                        
                        _isLoading
                            ? SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: null, 
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                                    backgroundColor: Colors.blue.shade700.withOpacity(0.5),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: const SizedBox(
                                    height: 24,
                                    width: 24,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                                  ),
                                ),
                              )
                            : SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _login,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                                    backgroundColor: Colors.blue.shade700,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: const Text('Login', style: TextStyle(fontSize: 18)),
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
      _setUiMessage('Request timed out. Please check your internet or Ngrok connection.');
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
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        if (mounted) Navigator.of(context).pop();
        
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(responseData['error'] ?? 'Failed to reset password.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
        _setUiMessage(responseData['error'] ?? 'Failed to reset password.'); 
      }
    } on TimeoutException catch (_) {
      _setUiMessage('Request timed out. Please check your internet connection.');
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
                borderRadius: BorderRadius.circular(8),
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
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Send OTP', style: TextStyle(fontSize: 16)),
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
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _newPasswordController,
              obscureText: _isNewPasswordHidden,
              decoration: InputDecoration(
                labelText: 'New Password',
                prefixIcon: const Icon(Icons.lock_outline),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Verify & Reset Password', style: TextStyle(fontSize: 16)),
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
// --- 2. DASHBOARD SCREEN ---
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

  @override
  void initState() {
    super.initState();
    _updateTime();
    Timer.periodic(const Duration(seconds: 1), (Timer t) => _updateTime());
    _checkInitialStatus();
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
      setState(() {
        _attendanceStatus = 'Error';
      });
    }
  }

  Future<void> _handleAttendance() async {
    if (_attendanceStatus == 'Checked In') {
      _clockOut();
    } else {
      _clockIn();
    }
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
          setState(() { _attendanceStatus = 'Checked In'; });
          _showResultDialog('Success', responseData['message']);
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
    final bool isCheckedIn = _attendanceStatus == 'Checked In';
    return Scaffold(
      backgroundColor: Colors.white, 
      appBar: AppBar(
        title: Text('Welcome, ${widget.fullName}'),
        backgroundColor: Colors.white,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'View Attendance History',
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => AttendanceHistoryScreen(userId: widget.userId),
              ));
            },
          ),
          IconButton(
            icon: const Icon(Icons.calendar_today),
            tooltip: 'View Leave Requests',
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
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _currentTime,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 56,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              Text(
                _currentDate,
                style: const TextStyle(fontSize: 18, color: Colors.grey),
              ),
              const SizedBox(height: 40),
              Card(
                elevation: 4,
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Status:', style: TextStyle(fontSize: 20, color: Colors.grey)),
                      const SizedBox(width: 10),
                      Text(
                        _attendanceStatus,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isCheckedIn ? Colors.green : Colors.orange,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 60),
              
              _isLoading
                  ? Column(
                      children: [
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
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    )
                  : GestureDetector(
                      onTap: _handleAttendance,
                      child: Container(
                        width: 180,
                        height: 180,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: isCheckedIn
                                ? [Colors.red.shade500, Colors.red.shade700]
                                : [Colors.green.shade500, Colors.green.shade700],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              spreadRadius: 2,
                              blurRadius: 10,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            isCheckedIn ? 'Clock Out' : 'Clock In',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
              const SizedBox(height: 20),
              if (!_isLoading) 
                TextButton.icon(
                    onPressed: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) => ApplyLeaveScreen(userId: widget.userId),
                        ));
                    },
                    icon: const Icon(Icons.send),
                    label: const Text('Request Leave'),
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
    return DateFormat('EEEE, dd MMMM yyyy').format(dateTime);
  }

  String _formatHistoryTime(String? isoString) {
    if (isoString == null) return 'N/A';
    final DateTime dateTime = DateTime.parse(isoString).toLocal();
    return DateFormat('hh:mm a').format(dateTime);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Attendance History'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent, 
        elevation: 1,
        shadowColor: Colors.black.withOpacity(0.1),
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
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No attendance records found.'));
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(8.0),
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  elevation: 0, 
                  color: Colors.white,
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Colors.grey.shade200), 
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatHistoryDate(record['clock_in_time']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildTimeColumn('Clock In', _formatHistoryTime(record['clock_in_time']), Colors.green),
                            _buildTimeColumn('Clock Out', _formatHistoryTime(record['clock_out_time']), Colors.red),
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

  Widget _buildTimeColumn(String title, String time, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        const SizedBox(height: 4),
        Text(time, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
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
    // Hide keyboard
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
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Apply for Leave'), backgroundColor: Colors.white, elevation: 1,),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _startDate == null ? 'Select Start Date' : 'Start: ${DateFormat('dd-MMM-yyyy').format(_startDate!)}',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.calendar_month, color: Colors.blue),
                  onPressed: () => _selectDate(context, true),
                ),
              ],
            ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _endDate == null ? 'Select End Date' : 'End: ${DateFormat('dd-MMM-yyyy').format(_endDate!)}',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.calendar_month, color: Colors.blue),
                  onPressed: () => _selectDate(context, false),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 16),
            TextField(
              controller: _reasonController,
              decoration: InputDecoration(
                labelText: 'Reason for Leave',
                alignLabelWithHint: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              maxLines: 4,
            ),
            const SizedBox(height: 32),
            _isLoading
                ? const CircularProgressIndicator()
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _submitLeaveRequest,
                      child: const Text('Submit Leave Request', style: TextStyle(fontSize: 16)),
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
              return Colors.green;
          case 'Rejected':
              return Colors.red;
          default:
              return Colors.orange;
      }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Leave History'), 
        backgroundColor: Colors.white, 
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        shadowColor: Colors.black.withOpacity(0.1),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _leaveRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            // 👇 SHIMMER EFFECT FOR LEAVE HISTORY ADDED HERE 👇
            return ListView.builder(
              padding: const EdgeInsets.all(8.0),
              itemCount: 5,
              itemBuilder: (context, index) => Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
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
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No leave records found.'));
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              padding: const EdgeInsets.all(8.0),
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  elevation: 0, 
                  color: Colors.white,
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Colors.grey.shade200), 
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(
                      '${_formatLeaveDate(record['start_date'])} to ${_formatLeaveDate(record['end_date'])}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text('Reason: ${record['reason']}'),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _getStatusColor(record['status']).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                          record['status'],
                          style: TextStyle(color: _getStatusColor(record['status']), fontWeight: FontWeight.bold),
                      ),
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