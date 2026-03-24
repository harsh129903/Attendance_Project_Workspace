const express = require('express');
const cors = require('cors');
const path = require('path');
const db = require('./db');
const nodemailer = require('nodemailer'); 
require('dotenv').config();

const app = express();
const port = 3000;

// --- MIDDLEWARE CONFIGURATION ---
app.use(cors());
app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

// ==========================================
// 🛠️ AUTO-HEALER (DATABASE MIGRATION) 🛠️
// ==========================================
async function autoHealDatabase() {
    console.log("🛠️ Checking database schema for Phase 6 columns...");
    const queries = [
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS father_name VARCHAR(255);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS phone VARCHAR(20);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS dob DATE;',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS address TEXT;'
    ];
    for (let query of queries) {
        try { await db.query(query); } catch (e) { /* Ignore safely */ }
    }
    console.log("✅ Database schema is up to date!");
}
autoHealDatabase();

// --- HELPER FUNCTIONS ---
function getDistance(lat1, lon1, lat2, lon2) {
  const R = 6371e3; 
  const φ1 = lat1 * Math.PI/180;
  const φ2 = lat2 * Math.PI/180;
  const Δφ = (lat2-lat1) * Math.PI/180;
  const Δλ = (lon2-lon1) * Math.PI/180;
  const a = Math.sin(Δφ/2) * Math.sin(Δφ/2) +
            Math.cos(φ1) * Math.cos(φ2) *
            Math.sin(Δλ/2) * Math.sin(Δλ/2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
  return R * c; 
}

function formatDistance(distanceInMeters) {
    if (distanceInMeters > 999) {
        const distanceInKm = (distanceInMeters / 1000).toFixed(2);
        return `${distanceInKm} km`;
    }
    return `${Math.round(distanceInMeters)} meters`;
}

function extractFirstRecord(rows) {
    if (!rows) return null;
    const flatArray = Array.isArray(rows) ? rows.flat(Infinity) : [rows];
    
    for (let item of flatArray) {
        if (item && typeof item === 'object') {
            const normalizedObj = {};
            for (let key in item) {
                normalizedObj[key.toLowerCase()] = item[key];
            }
            if (normalizedObj.password !== undefined || 
                normalizedObj.email !== undefined || 
                normalizedObj.user_id !== undefined || 
                normalizedObj.radius_meters !== undefined ||
                normalizedObj.attendance_id !== undefined ||
                normalizedObj.leave_id !== undefined) {
                return normalizedObj;
            }
        }
    }
    return null;
}

// --- EMAIL TRANSPORTER SETUP ---
const transporter = nodemailer.createTransport({
    service: 'gmail',
    auth: {
        user: process.env.EMAIL_USER,
        pass: process.env.EMAIL_PASS
    }
});

// ==========================================
// --- EMPLOYEE APP API ROUTES ---
// ==========================================

app.post('/api/login', async (req, res) => {
  console.log(`\n[DEBUG] Login request received for email: ${req.body.email}`);
  try {
    const { email, password } = req.body;
    if (!email || !password) {
        console.log(`[DEBUG] Missing email or password`);
        return res.status(400).json({ error: 'Email and password are required.' });
    }

    const userResult = await db.query('SELECT * FROM users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
    
    if (!userResult || !userResult.rows || userResult.rows.length === 0) {
        console.log(`[DEBUG] User not found in database`);
        return res.status(404).json({ error: 'User not found' });
    }
    
    const user = extractFirstRecord(userResult.rows);

    if (!user) {
        console.log(`[DEBUG] Failed to extract user object from database reply.`);
        return res.status(500).json({ error: 'Failed to process user data' });
    }

    const dbPassword = user.password ? String(user.password).trim() : "";
    const inputPassword = password ? String(password).trim() : "";

    console.log(`[DEBUG] Comparing Passwords -> DB: [${dbPassword}], Input: [${inputPassword}]`);

    if (dbPassword !== inputPassword) {
        console.log(`[DEBUG] Invalid credentials`);
        return res.status(401).json({ error: 'Invalid credentials' });
    }
    
    console.log(`[DEBUG] Login successful ✅`);
    res.status(200).json({
      message: 'Login successful',
      userId: user.user_id, 
      fullName: user.full_name,
      email: user.email
    });
  } catch (err) {
    console.error('ERROR IN /api/login:', err);
    res.status(500).send('Server error');
  }
});

app.post('/api/forgot-password', async (req, res) => {
    const { email } = req.body;
    console.log(`\n[DEBUG] Forgot password request for email: ${email}`);
    try {
        const userResult = await db.query('SELECT * FROM users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
        if (!userResult || !userResult.rows || userResult.rows.length === 0) {
            return res.status(404).json({ error: 'No user registered with this email!' });
        }

        const user = extractFirstRecord(userResult.rows);
        const otp = Math.floor(1000 + Math.random() * 9000).toString();
        const expiryTime = new Date();
        expiryTime.setMinutes(expiryTime.getMinutes() + 10);

        await db.query(
            'UPDATE users SET reset_otp = $1, otp_expiry = $2 WHERE email = $3',
            [otp, expiryTime, user.email]
        );

        const employeeName = user.full_name || 'Employee';
        const mailOptions = {
            from: process.env.EMAIL_USER,
            to: user.email,
            subject: 'GeoPoint Attendance - Password Reset OTP',
            html: `
                <div style="font-family: Arial, sans-serif; text-align: center; padding: 20px;">
                    <h2>Hello ${employeeName},</h2>
                    <p>You requested a password reset. Here is your 4-digit OTP:</p>
                    <h1 style="color: #0D47A1; letter-spacing: 5px; background: #f4f4f4; padding: 10px; border-radius: 8px; display: inline-block;">${otp}</h1>
                    <p><i>This OTP is valid for 10 minutes. Do not share it with anyone.</i></p>
                    <p>Regards,<br><b>HR Team</b></p>
                </div>
            `
        };

        console.log(`[DEBUG] Sending email via Nodemailer...`);
        await transporter.sendMail(mailOptions);
        console.log(`[DEBUG] Email sent successfully`);
        res.status(200).json({ message: 'OTP successfully sent to your email.' });

    } catch (error) {
        console.error('Error in forgot password:', error);
        res.status(500).json({ error: 'Server error while sending email.' });
    }
});

app.post('/api/reset-password', async (req, res) => {
    const { email, otp, newPassword } = req.body;
    try {
        const userResult = await db.query('SELECT * FROM users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
        if (!userResult || !userResult.rows || userResult.rows.length === 0) {
            return res.status(404).json({ error: 'User not found.' });
        }

        const user = extractFirstRecord(userResult.rows);

        if (!user) {
            return res.status(500).json({ error: 'Failed to extract user data.' });
        }

        const dbOtp = user.reset_otp || user.resetotp;
        const dbExpiry = user.otp_expiry || user.otpexpiry;

        if (dbOtp === undefined || dbOtp === null) {
            return res.status(500).json({ error: 'Database config error: OTP column missing.' });
        }

        if (String(dbOtp).trim() !== String(otp).trim()) {
            return res.status(400).json({ error: 'Invalid OTP! Please try again.' });
        }

        const currentTime = new Date();
        if (currentTime > new Date(dbExpiry)) {
            return res.status(400).json({ error: 'OTP has expired. Please request a new one.' });
        }

        await db.query(
            'UPDATE users SET password = $1, reset_otp = NULL, otp_expiry = NULL WHERE email = $2',
            [newPassword, user.email]
        );

        res.status(200).json({ message: 'Password reset successful! You can now login.' });
    } catch (error) {
        console.error('Error in reset password:', error);
        res.status(500).json({ error: 'Server error while resetting password.' });
    }
});

// --- CLOCK IN (PHASE 3: WITH AUTO-LATE AND 9-6 LOCK) ---
app.post('/api/clock-in', async (req, res) => {
  try {
    const { userId, latitude, longitude } = req.body;
    
    // 👇 PHASE 3: TIME LOGIC 👇
    const now = new Date();
    const currentHour = now.getHours();
    const currentMinute = now.getMinutes();

    // 1. STRICT 9 TO 6 TIME-LOCK 
    // ENABLED FOR TESTING (It will lock if outside 9 AM - 6 PM)
    if (currentHour < 9 || currentHour >= 18) {
        return res.status(403).json({ error: "Clock-in is strictly restricted outside operating hours (09:00 AM - 06:00 PM)." });
    }

    // 2. AUTO LATE-MARK (After 09:30 AM)
    let attendanceStatus = 'Checked In';
    if (currentHour > 9 || (currentHour === 9 && currentMinute > 30)) {
        attendanceStatus = 'Late';
    }
    // 👆 END PHASE 3 LOGIC 👆
    
    const geofenceResult = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
    if (!geofenceResult || !geofenceResult.rows || geofenceResult.rows.length === 0) {
        return res.status(500).json({ error: 'Office location not configured.' });
    }
    
    const office = extractFirstRecord(geofenceResult.rows);
    const distance = getDistance(latitude, longitude, office.latitude, office.longitude);

    if (distance > office.radius_meters) {
      return res.status(400).json({
        error: `You are ${formatDistance(distance)} away. You must be within ${office.radius_meters} meters to clock in.`,
      });
    }

    const lastAttendanceResult = await db.query(
      'SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1',
      [userId]
    );

    if (lastAttendanceResult && lastAttendanceResult.rows && lastAttendanceResult.rows.length > 0) {
        return res.status(409).json({ error: 'You are already clocked in.' });
    }

    // Insert with Dynamic Status ('Checked In' or 'Late')
    const newAttendance = await db.query(
      'INSERT INTO attendance (user_id, clock_in_latitude, clock_in_longitude, status) VALUES ($1, $2, $3, $4) RETURNING *',
      [userId, latitude, longitude, attendanceStatus]
    );

    const attRecord = extractFirstRecord(newAttendance.rows);

    res.status(201).json({
      message: `Clock-in successful! Status: ${attendanceStatus}`,
      attendance: attRecord,
    });
  } catch (err) {
    console.error('ERROR IN /api/clock-in:', err);
    res.status(500).send('Server error');
  }
});

// --- CLOCK OUT ---
app.post('/api/clock-out', async (req, res) => {
  try {
    const { userId, latitude, longitude } = req.body;
    const geofenceResult = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
    if (!geofenceResult || !geofenceResult.rows || geofenceResult.rows.length === 0) {
        return res.status(500).json({ error: 'Office location not configured.' });
    }
    
    const office = extractFirstRecord(geofenceResult.rows);
    const distance = getDistance(latitude, longitude, office.latitude, office.longitude);

    if (distance > office.radius_meters) {
      return res.status(400).json({
        error: `You are ${formatDistance(distance)} away. You must be within ${office.radius_meters} meters to clock out.`,
      });
    }

    const lastAttendanceResult = await db.query(
      'SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1',
      [userId]
    );

    if (!lastAttendanceResult || !lastAttendanceResult.rows || lastAttendanceResult.rows.length === 0) {
        return res.status(404).json({ error: 'No active clock-in found.' });
    }
    
    const attendanceRecord = extractFirstRecord(lastAttendanceResult.rows);

    const updatedAttendance = await db.query(
      'UPDATE attendance SET clock_out_time = NOW(), clock_out_latitude = $1, clock_out_longitude = $2, status = $3 WHERE attendance_id = $4 RETURNING *',
      [latitude, longitude, 'Checked Out', attendanceRecord.attendance_id]
    );

    const updatedRecord = extractFirstRecord(updatedAttendance.rows);

    res.status(200).json({
      message: 'Clock-out successful!',
      attendance: updatedRecord,
    });
  } catch (err) {
    console.error('ERROR IN /api/clock-out:', err);
    res.status(500).send('Server error');
  }
});

// --- STATUS & ATTENDANCE ---
app.get('/api/status/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const result = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [userId]);
        if (result && result.rows && result.rows.length > 0) {
            const status = extractFirstRecord(result.rows).status;
            res.json({ status: status }); 
        } else {
            res.json({ status: 'Checked Out' });
        }
    } catch (err) {
        console.error('ERROR IN /api/status:', err);
        res.status(500).send('Server error');
    }
});

app.get('/api/attendance/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const result = await db.query('SELECT * FROM attendance WHERE user_id = $1 ORDER BY clock_in_time DESC', [userId]);
        res.json(result.rows || []);
    } catch (err) {
        console.error('ERROR IN /api/attendance/:userId:', err);
        res.status(500).send('Server error');
    }
});

// --- LEAVES ---
app.post('/api/leaves', async (req, res) => {
    try {
        const { userId, startDate, endDate, reason } = req.body;
        if (!userId || !startDate || !endDate || !reason) {
            return res.status(400).json({ error: 'All fields are required.' });
        }
        
        const newLeave = await db.query(
            'INSERT INTO leaves (user_id, start_date, end_date, reason) VALUES ($1, $2, $3, $4) RETURNING *',
            [userId, startDate, endDate, reason]
        );
        const leaveData = extractFirstRecord(newLeave.rows);
        res.status(201).json(leaveData);
    } catch (err) {
        console.error('ERROR IN POST /api/leaves:', err);
        res.status(500).send('Server error');
    }
});

app.get('/api/leaves/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const result = await db.query('SELECT * FROM leaves WHERE user_id = $1 ORDER BY start_date DESC', [userId]);
        res.json(result.rows || []);
    } catch (err) {
        console.error('ERROR IN GET /api/leaves/:userId:', err);
        res.status(500).send('Server error');
    }
});

// ==========================================
// --- ADMIN ROUTES ---
// ==========================================
app.post('/api/admin/login', (req, res) => {
    const { username, password } = req.body;
    if (username === 'admin' && password === 'admin123') {
        res.json({ message: 'Admin login successful', token: 'fake-admin-token' });
    } else {
        res.status(401).json({ error: 'Invalid admin credentials' });
    }
});

// 🚨 PHASE 6: GET ALL USERS (Crash Proof)
app.get('/api/admin/users', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM users ORDER BY user_id ASC');
        res.json(result.rows || []);
    } catch (err) {
        console.error('ERROR IN /api/admin/users:', err);
        res.status(500).send('Server error');
    }
});

// 🚨 PHASE 6: ADD USER & SEND EMAIL (FULL COMPREHENSIVE FORM) 🚨
app.post('/api/admin/users', async (req, res) => {
    try {
        const { fullName, email, password, fatherName, phone, dob, address } = req.body; 
        if (!fullName || !email || !password) {
            return res.status(400).json({ error: 'Full name, email, and password are required.' });
        }
        if (password.length < 6) {
           return res.status(400).json({ error: 'Password must be at least 6 characters.' });
        }

        const newUser = await db.query(
            `INSERT INTO users (full_name, email, password, father_name, phone, dob, address) 
             VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
            [fullName, email, password, fatherName || null, phone || null, dob || null, address || null] 
        );
        
        const newUserData = extractFirstRecord(newUser.rows);

        // Send Welcome Email
        try {
            const mailOptions = {
                from: process.env.EMAIL_USER,
                to: email,
                subject: 'Welcome to GeoPoint Attendance! 🎉',
                html: `
                    <div style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; max-width: 600px; margin: auto; padding: 30px; border: 1px solid #e2e8f0; border-radius: 16px; background-color: #ffffff;">
                        <h2 style="color: #2563EB; text-align: center;">Welcome to GeoPoint! 🚀</h2>
                        <p style="font-size: 16px; color: #334155;">Hello <b>${fullName}</b>,</p>
                        <p style="font-size: 16px; color: #334155;">Your employee profile has been officially created. Download the app to clock-in and manage your leaves.</p>
                        <div style="background-color: #f8fafc; padding: 20px; border-radius: 12px; margin: 25px 0; border: 1px dashed #cbd5e1;">
                            <p style="margin: 0 0 10px 0; font-size: 14px; color: #64748b; text-transform: uppercase;"><b>Your Login Credentials</b></p>
                            <p style="margin: 5px 0; font-size: 16px; color: #0f172a;"><b>Email:</b> ${email}</p>
                            <p style="margin: 5px 0; font-size: 16px; color: #0f172a;"><b>Password:</b> ${password}</p>
                        </div>
                        <p style="font-size: 14px; color: #ef4444;"><i>*Please do not share these credentials.</i></p>
                    </div>
                `
            };
            await transporter.sendMail(mailOptions);
        } catch (emailError) { console.error('Failed to send welcome email:', emailError); }

        res.status(201).json(newUserData);
    } catch (err) {
        if (err.code === '23505') { 
            return res.status(409).json({ error: 'An employee with this email already exists in the database.' });
        }
        console.error('ERROR IN POST /api/admin/users:', err);
        res.status(500).send('Server error');
    }
});

// 🚨 PHASE 6: UPDATE USER (FULL COMPREHENSIVE FORM) 🚨
app.put('/api/admin/users/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const { fullName, email, fatherName, phone, dob, address } = req.body;
        if (!fullName || !email) return res.status(400).json({ error: 'Full name and email are required.' });
        
        const updatedUser = await db.query(
            `UPDATE users SET full_name = $1, email = $2, father_name = $3, phone = $4, dob = $5, address = $6 
             WHERE user_id = $7 RETURNING *`,
            [fullName, email, fatherName || null, phone || null, dob || null, address || null, userId]
        );

        if (!updatedUser || !updatedUser.rows || updatedUser.rows.length === 0) {
            return res.status(404).json({ error: 'User not found.' });
        }
        
        const updatedUserData = extractFirstRecord(updatedUser.rows);
        res.json(updatedUserData);
    } catch (err) {
        if (err.code === '23505') return res.status(409).json({ error: 'An employee with this email already exists.' });
        console.error('ERROR IN PUT /api/admin/users/:userId:', err);
        res.status(500).send('Server error');
    }
});

app.delete('/api/admin/users/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        await db.query('DELETE FROM users WHERE user_id = $1', [userId]);
        res.status(204).send(); 
    } catch (err) {
        console.error('ERROR IN DELETE /api/admin/users/:userId:', err);
        res.status(500).send('Server error');
    }
});

app.get('/api/admin/attendance', async (req, res) => {
    try {
        const result = await db.query(`
            SELECT a.attendance_id, u.full_name, a.clock_in_time, a.clock_out_time, a.status
            FROM attendance a JOIN users u ON a.user_id = u.user_id ORDER BY a.clock_in_time DESC
        `);
        res.json(result.rows || []);
    } catch (err) {
        console.error('ERROR IN /api/admin/attendance:', err);
        res.status(500).send('Server error');
    }
});

app.post('/api/admin/manual-attendance', async (req, res) => {
    const { employeeName, employeeEmail, date, time, type, reason } = req.body;

    if (!employeeName || !employeeEmail || !date || !time || !type || !reason) {
        return res.status(400).json({ error: 'All fields are required.' });
    }

    const clockEventTime = new Date(`${date}T${time}`);

    try {
        const userResult = await db.query('SELECT user_id, full_name FROM users WHERE email = $1', [employeeEmail]);
        if (!userResult || !userResult.rows || userResult.rows.length === 0) {
            return res.status(404).json({ error: 'Employee with that email not found.' });
        }
        
        const user = extractFirstRecord(userResult.rows);
        const userId = user.user_id;

        const lastAttendanceResult = await db.query(
          'SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1',
          [userId]
        );

        let newAttendanceRecord;
        if (type === 'Check-in') {
            if (lastAttendanceResult && lastAttendanceResult.rows && lastAttendanceResult.rows.length > 0) {
                return res.status(409).json({ error: `${employeeName} is already clocked in.` });
            }
            const result = await db.query(
                `INSERT INTO attendance (user_id, clock_in_time, status, reason) VALUES ($1, $2, $3, $4) RETURNING *;`,
                [userId, clockEventTime, 'Checked In', `Manual Entry: ${reason}`]
            );
            newAttendanceRecord = extractFirstRecord(result.rows);
        } else { 
            if (!lastAttendanceResult || !lastAttendanceResult.rows || lastAttendanceResult.rows.length === 0) {
                return res.status(404).json({ error: `No active clock-in found for ${employeeName} to clock-out.` });
            }
            const attendanceRecord = extractFirstRecord(lastAttendanceResult.rows);

            const result = await db.query(
              'UPDATE attendance SET clock_out_time = $1, status = $2, reason = $3 WHERE attendance_id = $4 RETURNING *',
              [clockEventTime, 'Checked Out', `Manual Entry: ${reason}`, attendanceRecord.attendance_id]
            );
            newAttendanceRecord = extractFirstRecord(result.rows);
        }

        res.status(201).json({ 
            message: 'Manual attendance recorded successfully!',
            data: newAttendanceRecord 
        });

    } catch (err) {
        console.error('Server error at /manual-attendance:', err);
        res.status(500).send('Server error');
    }
});

app.get('/api/admin/leaves', async (req, res) => {
    try {
        const result = await db.query('SELECT l.leave_id, u.full_name, l.start_date, l.end_date, l.reason, l.status FROM leaves l JOIN users u ON l.user_id = u.user_id ORDER BY l.start_date DESC');
        res.json(result.rows || []);
    } catch (err) {
        console.error('ERROR IN GET /api/admin/leaves:', err);
        res.status(500).send('Server error');
    }
});

app.put('/api/admin/leaves/:leaveId', async (req, res) => {
    try {
        const { leaveId } = req.params;
        const { status } = req.body;
        if (!status || !['Approved', 'Rejected'].includes(status)) {
            return res.status(400).json({ error: 'Invalid status provided.' });
        }
        
        const updatedLeave = await db.query(
            'UPDATE leaves SET status = $1 WHERE leave_id = $2 RETURNING *',
            [status, leaveId]
        );
        if (!updatedLeave || !updatedLeave.rows || updatedLeave.rows.length === 0) {
            return res.status(404).json({ error: 'Leave request not found.' });
        }
        
        const updatedData = extractFirstRecord(updatedLeave.rows);
        res.json(updatedData);
    } catch (err) {
        console.error('ERROR IN PUT /api/admin/leaves/:leaveId:', err);
        res.status(500).send('Server error');
    }
});

// 🚨 PHASE 3: EXPORT ATTENDANCE TO CSV 🚨
app.get('/api/admin/export-attendance', async (req, res) => {
    try {
        const query = `
            SELECT u.full_name, a.clock_in_time, a.clock_out_time, a.status 
            FROM attendance a 
            JOIN users u ON a.user_id = u.user_id 
            ORDER BY a.clock_in_time DESC
        `;
        const result = await db.query(query);
        let records = result.rows || [];
        
        const csvHeader = "Employee Name,Clock In,Clock Out,Status\n";
        const csvRows = records.map(r => {
            const name = `"${r.full_name || 'N/A'}"`;
            const cIn = `"${r.clock_in_time || 'N/A'}"`;
            const cOut = `"${r.clock_out_time || 'N/A'}"`;
            const stat = `"${r.status || 'N/A'}"`;
            return `${name},${cIn},${cOut},${stat}`;
        }).join('\n');

        res.header('Content-Type', 'text/csv');
        res.attachment('GeoPoint_Attendance_Report.csv');
        return res.send(csvHeader + csvRows);
    } catch (error) {
        console.error("Export Error:", error);
        res.status(500).send("Error generating report");
    }
});

// --- FRONTEND ROUTES ---
app.get('/dashboard', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'employees.html')); });
app.get('/attendance', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'attendance.html')); });
app.get('/leaves', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'leaves.html')); });
app.get('/', (req, res) => { res.redirect('/dashboard'); });

// --- START SERVER ---
app.listen(port, '0.0.0.0', () => {
  console.log(`✅ Server is successfully running!`);
  console.log(`🌐 Accessible on local network at: http://0.0.0.0:${port}`);
});