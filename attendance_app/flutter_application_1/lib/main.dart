import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shimmer/shimmer.dart'; // <-- ADDED SHIMMER PACKAGE

// --- Server Configuration ---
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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0D47A1)), // Deep Blue
        useMaterial3: true,
        fontFamily: 'Inter',
      ),
      home: const LoginScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// --- 1. LOGIN SCREEN ---
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  
  // --- ADDED FOR PASSWORD VISIBILITY ---
  bool _isPasswordHidden = true; 
  // -------------------------------------

  Future<void> _login() async {
    setState(() { _isLoading = true; });
    try {
      final response = await http.post(
        Uri.parse('$serverBaseUrl/api/login'),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode({
          'email': _emailController.text,
          'password': _passwordController.text,
        }),
      ).timeout(const Duration(seconds: 10));
      
      if (!mounted) return;
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => DashboardScreen(
              fullName: responseData['fullName'],
              userId: responseData['userId'],
            ),
          ),
        );
      } else {
        final responseData = jsonDecode(response.body);
        _showErrorDialog('Login Failed: ${responseData['error']}');
      }
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog('Error: Could not connect to the server. Issue: $e');
    } finally {
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('An Error Occurred'),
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
                          // --- CHANGED FOR PASSWORD VISIBILITY ---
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
                          // ---------------------------------------
                        ),
                        const SizedBox(height: 30),
                        _isLoading
                            // --- CHANGED FOR SHIMMER LOADING ---
                            ? Shimmer.fromColors(
                                baseColor: Colors.grey.shade300,
                                highlightColor: Colors.grey.shade100,
                                child: Container(
                                  width: double.infinity,
                                  height: 56, // Match button height
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              )
                            // -----------------------------------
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

// --- 2. DASHBOARD SCREEN ---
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
      );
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
    setState(() { _isLoading = true; });
    try {
      var status = await Permission.location.status;
      if (status.isDenied) {
        status = await Permission.location.request();
      }
      if (status.isGranted) {
        Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        final response = await http.post(
          Uri.parse('$serverBaseUrl/api/clock-in'),
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: jsonEncode({
            'userId': widget.userId,
            'latitude': position.latitude,
            'longitude': position.longitude,
          }),
        );
        final responseData = jsonDecode(response.body);
        if (!mounted) return;
        if (response.statusCode == 201) {
          setState(() { _attendanceStatus = 'Checked In'; });
          _showResultDialog('Success', responseData['message']);
        } else {
          _showResultDialog('Clock-In Failed', responseData['error']);
        }
      } else {
        _showResultDialog('Permission Denied', 'Location permission is required.');
      }
    } catch (e) {
      if (!mounted) return;
      _showResultDialog('Error', e.toString());
    } finally {
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  Future<void> _clockOut() async {
    setState(() { _isLoading = true; });
    try {
      var status = await Permission.location.status;
      if (status.isDenied) {
        status = await Permission.location.request();
      }
      if (status.isGranted) {
        Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        final response = await http.post(
          Uri.parse('$serverBaseUrl/api/clock-out'),
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: jsonEncode({
            'userId': widget.userId,
            'latitude': position.latitude,
            'longitude': position.longitude,
          }),
        );
        final responseData = jsonDecode(response.body);
        if (!mounted) return;
        if (response.statusCode == 200) {
          setState(() { _attendanceStatus = 'Checked Out'; });
          _showResultDialog('Success', responseData['message']);
        } else {
          _showResultDialog('Clock-Out Failed', responseData['error']);
        }
      } else {
        _showResultDialog('Permission Denied', 'Location permission is required.');
      }
    } catch (e) {
      if (!mounted) return;
      _showResultDialog('Error', e.toString());
    } finally {
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  void _showResultDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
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
    final bool isCheckedIn = _attendanceStatus == 'Checked In';
    return Scaffold(
      backgroundColor: Colors.grey,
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
                  // --- CHANGED FOR SHIMMER LOADING ---
                  ? Shimmer.fromColors(
                      baseColor: Colors.grey.shade300,
                      highlightColor: Colors.grey.shade100,
                      child: Container(
                        width: 180,
                        height: 180,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  // -----------------------------------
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

// --- 3. ATTENDANCE HISTORY SCREEN ---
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
    );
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
      backgroundColor: Colors.grey,
      appBar: AppBar(
        title: const Text('Attendance History'),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _attendanceRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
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
                  elevation: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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

// --- 4. APPLY FOR LEAVE SCREEN ---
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
    if (_startDate == null || _endDate == null || _reasonController.text.isEmpty) {
      _showResultDialog('Error', 'Please fill all fields.');
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      _showResultDialog('Error', 'End date cannot be before start date.');
      return;
    }

    setState(() { _isLoading = true; });

    try {
        final response = await http.post(
            Uri.parse('$serverBaseUrl/api/leaves'),
            headers: {
              'Content-Type': 'application/json; charset=UTF-8',
            },
            body: jsonEncode({
                'userId': widget.userId,
                'startDate': _startDate!.toIso8601String().substring(0, 10), // Format as YYYY-MM-DD
                'endDate': _endDate!.toIso8601String().substring(0, 10),
                'reason': _reasonController.text,
            }),
        );
        if (!mounted) return;
        if (response.statusCode == 201) {
            _showResultDialog('Success', 'Leave request submitted successfully.', popOnClose: true);
        } else {
            final responseData = jsonDecode(response.body);
            _showResultDialog('Failed', responseData['error']);
        }
    } catch (e) {
        if (!mounted) return;
        _showResultDialog('Error', 'Could not connect to the server.');
    } finally {
        if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  void _showResultDialog(String title, String message, {bool popOnClose = false}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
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
      appBar: AppBar(title: const Text('Apply for Leave')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(_startDate == null ? 'Select Start Date' : DateFormat('dd-MM-yyyy').format(_startDate!)),
                ),
                IconButton(
                  icon: const Icon(Icons.calendar_month),
                  onPressed: () => _selectDate(context, true),
                ),
              ],
            ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(_endDate == null ? 'Select End Date' : DateFormat('dd-MM-yyyy').format(_endDate!)),
                ),
                IconButton(
                  icon: const Icon(Icons.calendar_month),
                  onPressed: () => _selectDate(context, false),
                ),
              ],
            ),
            const Divider(),
            TextField(
              controller: _reasonController,
              decoration: const InputDecoration(labelText: 'Reason for Leave'),
              maxLines: 3,
            ),
            const SizedBox(height: 20),
            _isLoading
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: _submitLeaveRequest,
                    child: const Text('Submit Request'),
                  ),
          ],
        ),
      ),
    );
  }
}

// --- 5. LEAVE HISTORY SCREEN ---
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
    );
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
      appBar: AppBar(title: const Text('Leave History')),
      body: FutureBuilder<List<dynamic>>(
        future: _leaveRecords,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No leave records found.'));
          } else {
            final records = snapshot.data!;
            return ListView.builder(
              itemCount: records.length,
              itemBuilder: (context, index) {
                final record = records[index];
                return Card(
                  margin: const EdgeInsets.all(8.0),
                  child: ListTile(
                    title: Text('Dates: ${_formatLeaveDate(record['start_date'])} to ${_formatLeaveDate(record['end_date'])}'),
                    subtitle: Text('Reason: ${record['reason']}'),
                    trailing: Text(
                        record['status'],
                        style: TextStyle(color: _getStatusColor(record['status']), fontWeight: FontWeight.bold),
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