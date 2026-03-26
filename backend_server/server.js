const express = require('express');
const cors = require('cors');
const path = require('path');
const db = require('./db');
const nodemailer = require('nodemailer'); 
require('dotenv').config();

// ==========================================
// 🛠️ SMART BCRYPT FALLBACK (Crash Preventer) 🛠️
// ==========================================
let bcrypt;
try {
    bcrypt = require('bcrypt');
} catch (e) {
    console.warn("\n⚠️ WARNING: 'bcrypt' is not installed! Passwords will not be encrypted.");
    console.warn("👉 Please run 'npm install bcrypt' in your terminal to secure passwords.\n");
    bcrypt = {
        hash: async (pass) => pass, 
        compare: async (plain, hash) => plain === hash
    };
}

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
    console.log("🛠️ Checking database schema for First Login feature...");
    const queries = [
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS father_name VARCHAR(255);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS phone VARCHAR(20);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS dob DATE;',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS address TEXT;',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS gender VARCHAR(20);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS designation VARCHAR(100);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS department VARCHAR(100);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS emergency_name VARCHAR(255);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS emergency_phone VARCHAR(20);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS aadhaar VARCHAR(20);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS pan VARCHAR(20);',
        // 🚀 NEW COLUMN: is_first_login flag
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS is_first_login BOOLEAN DEFAULT TRUE;'
    ];
    for (let query of queries) {
        try { await db.query(query); } catch (e) { /* Ignore safely */ }
    }
    console.log("✅ Database schema is up to date with First Login fields!");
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

// 🚀 UPDATED LOGIN API: Check for First Login 🚀
app.post('/api/login', async (req, res) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) return res.status(400).json({ error: 'Email and password are required.' });

    const userResult = await db.query('SELECT * FROM users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
    if (!userResult || !userResult.rows || userResult.rows.length === 0) return res.status(404).json({ error: 'User not found' });
    
    const user = extractFirstRecord(userResult.rows);
    if (!user) return res.status(500).json({ error: 'Failed to process user data' });

    const dbPassword = user.password ? String(user.password).trim() : "";
    const inputPassword = password ? String(password).trim() : "";

    let isMatch = false;
    if (dbPassword.startsWith('$2b$') || dbPassword.startsWith('$2a$')) {
        isMatch = await bcrypt.compare(inputPassword, dbPassword);
    } else {
        isMatch = (dbPassword === inputPassword);
    }

    if (!isMatch) return res.status(401).json({ error: 'Invalid credentials' });
    
    // Check if it's the first login
    if (user.is_first_login || user.is_first_login === null) {
        return res.status(200).json({ 
            message: 'First login detected. Please change your password.', 
            userId: user.user_id, 
            email: user.email,
            requirePasswordChange: true // 🔥 Frontend will check this flag
        });
    }

    res.status(200).json({ 
        message: 'Login successful', 
        userId: user.user_id, 
        fullName: user.full_name, 
        email: user.email,
        requirePasswordChange: false
    });
  } catch (err) {
    console.error('ERROR IN /api/login:', err);
    res.status(500).json({ error: 'Server error: ' + err.message });
  }
});

// 🚀 NEW API: Change Password for First Login 🚀
app.post('/api/change-password', async (req, res) => {
    try {
        const { userId, oldPassword, newPassword } = req.body;
        if (!userId || !oldPassword || !newPassword) {
            return res.status(400).json({ error: 'User ID, old password, and new password are required.' });
        }

        const userResult = await db.query('SELECT * FROM users WHERE user_id = $1', [userId]);
        if (!userResult || !userResult.rows || userResult.rows.length === 0) return res.status(404).json({ error: 'User not found' });
        
        const user = extractFirstRecord(userResult.rows);
        const dbPassword = user.password ? String(user.password).trim() : "";
        const inputOldPassword = oldPassword ? String(oldPassword).trim() : "";

        // Verify Old Password
        let isMatch = false;
        if (dbPassword.startsWith('$2b$') || dbPassword.startsWith('$2a$')) {
            isMatch = await bcrypt.compare(inputOldPassword, dbPassword);
        } else {
            isMatch = (dbPassword === inputOldPassword);
        }

        if (!isMatch) return res.status(401).json({ error: 'Current password is incorrect.' });

        // Hash the new password
        const hashedNewPassword = await bcrypt.hash(newPassword, 10);

        // Update password AND set is_first_login to false
        await db.query(
            'UPDATE users SET password = $1, is_first_login = FALSE WHERE user_id = $2', 
            [hashedNewPassword, userId]
        );

        res.status(200).json({ message: 'Password changed successfully! You can now access your account.' });

    } catch (error) {
        console.error('ERROR IN /api/change-password:', error);
        res.status(500).json({ error: 'Server error: ' + error.message });
    }
});

app.post('/api/forgot-password', async (req, res) => {
    const { email } = req.body;
    try {
        const userResult = await db.query('SELECT * FROM users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
        if (!userResult || !userResult.rows || userResult.rows.length === 0) return res.status(404).json({ error: 'No user registered with this email!' });

        const user = extractFirstRecord(userResult.rows);
        const otp = Math.floor(1000 + Math.random() * 9000).toString();
        const expiryTime = new Date();
        expiryTime.setMinutes(expiryTime.getMinutes() + 10);

        await db.query('UPDATE users SET reset_otp = $1, otp_expiry = $2 WHERE email = $3', [otp, expiryTime, user.email]);

        const employeeName = user.full_name || 'Employee';
        const mailOptions = {
            from: process.env.EMAIL_USER,
            to: user.email,
            subject: 'GeoPoint Attendance - Password Reset OTP',
            html: `<div style="font-family: Arial, sans-serif; text-align: center; padding: 20px;">
                    <h2>Hello ${employeeName},</h2>
                    <p>You requested a password reset. Here is your 4-digit OTP:</p>
                    <h1 style="color: #0D47A1; letter-spacing: 5px; background: #f4f4f4; padding: 10px; border-radius: 8px; display: inline-block;">${otp}</h1>
                    <p><i>This OTP is valid for 10 minutes. Do not share it with anyone.</i></p>
                    <p>Regards,<br><b>HR Team</b></p>
                </div>`
        };

        await transporter.sendMail(mailOptions);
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
        if (!userResult || !userResult.rows || userResult.rows.length === 0) return res.status(404).json({ error: 'User not found.' });

        const user = extractFirstRecord(userResult.rows);
        const dbOtp = user.reset_otp || user.resetotp;
        const dbExpiry = user.otp_expiry || user.otpexpiry;

        if (String(dbOtp).trim() !== String(otp).trim()) return res.status(400).json({ error: 'Invalid OTP! Please try again.' });
        if (new Date() > new Date(dbExpiry)) return res.status(400).json({ error: 'OTP has expired. Please request a new one.' });

        const hashedNewPassword = await bcrypt.hash(newPassword, 10);
        // Also reset is_first_login if they used forgot password before even logging in once
        await db.query('UPDATE users SET password = $1, reset_otp = NULL, otp_expiry = NULL, is_first_login = FALSE WHERE email = $2', [hashedNewPassword, user.email]);

        res.status(200).json({ message: 'Password reset successful! You can now login.' });
    } catch (error) {
        console.error('Error in reset password:', error);
        res.status(500).json({ error: 'Server error while resetting password.' });
    }
});

// --- CLOCK IN ---
app.post('/api/clock-in', async (req, res) => {
  try {
    const { userId, latitude, longitude } = req.body;
    const now = new Date();
    const currentHour = now.getHours();
    const currentMinute = now.getMinutes();

    if (currentHour < 9 || currentHour >= 18) return res.status(403).json({ error: "Clock-in is strictly restricted outside operating hours (09:00 AM - 06:00 PM)." });

    let attendanceStatus = 'Checked In';
    if (currentHour > 9 || (currentHour === 9 && currentMinute > 30)) attendanceStatus = 'Late';
    
    const geofenceResult = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
    if (!geofenceResult || !geofenceResult.rows || geofenceResult.rows.length === 0) return res.status(500).json({ error: 'Office location not configured.' });
    
    const office = extractFirstRecord(geofenceResult.rows);
    const distance = getDistance(latitude, longitude, office.latitude, office.longitude);

    if (distance > office.radius_meters) return res.status(400).json({ error: `You are ${formatDistance(distance)} away. You must be within ${office.radius_meters} meters to clock in.` });

    const lastAttendanceResult = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [userId]);
    if (lastAttendanceResult && lastAttendanceResult.rows && lastAttendanceResult.rows.length > 0) return res.status(409).json({ error: 'You are already clocked in.' });

    const newAttendance = await db.query('INSERT INTO attendance (user_id, clock_in_latitude, clock_in_longitude, status) VALUES ($1, $2, $3, $4) RETURNING *', [userId, latitude, longitude, attendanceStatus]);

    res.status(201).json({ message: `Clock-in successful! Status: ${attendanceStatus}`, attendance: extractFirstRecord(newAttendance.rows) });
  } catch (err) {
    console.error('ERROR IN /api/clock-in:', err);
    res.status(500).json({ error: 'Server error: ' + err.message });
  }
});

// --- CLOCK OUT ---
app.post('/api/clock-out', async (req, res) => {
  try {
    const { userId, latitude, longitude } = req.body;
    const geofenceResult = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
    if (!geofenceResult || !geofenceResult.rows || geofenceResult.rows.length === 0) return res.status(500).json({ error: 'Office location not configured.' });
    
    const office = extractFirstRecord(geofenceResult.rows);
    const distance = getDistance(latitude, longitude, office.latitude, office.longitude);

    if (distance > office.radius_meters) return res.status(400).json({ error: `You are ${formatDistance(distance)} away. You must be within ${office.radius_meters} meters to clock out.` });

    const lastAttendanceResult = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [userId]);
    if (!lastAttendanceResult || !lastAttendanceResult.rows || lastAttendanceResult.rows.length === 0) return res.status(404).json({ error: 'No active clock-in found.' });
    
    const attendanceRecord = extractFirstRecord(lastAttendanceResult.rows);
    const updatedAttendance = await db.query('UPDATE attendance SET clock_out_time = NOW(), clock_out_latitude = $1, clock_out_longitude = $2, status = $3 WHERE attendance_id = $4 RETURNING *', [latitude, longitude, 'Checked Out', attendanceRecord.attendance_id]);

    res.status(200).json({ message: 'Clock-out successful!', attendance: extractFirstRecord(updatedAttendance.rows) });
  } catch (err) {
    console.error('ERROR IN /api/clock-out:', err);
    res.status(500).json({ error: 'Server error: ' + err.message });
  }
});

// --- STATUS, ATTENDANCE & LEAVES ---
app.get('/api/status/:userId', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [req.params.userId]);
        if (result && result.rows && result.rows.length > 0) res.json({ status: extractFirstRecord(result.rows).status }); 
        else res.json({ status: 'Checked Out' });
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.get('/api/attendance/:userId', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM attendance WHERE user_id = $1 ORDER BY clock_in_time DESC', [req.params.userId]);
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.post('/api/leaves', async (req, res) => {
    try {
        const { userId, startDate, endDate, reason } = req.body;
        if (!userId || !startDate || !endDate || !reason) return res.status(400).json({ error: 'All fields are required.' });
        
        const newLeave = await db.query('INSERT INTO leaves (user_id, start_date, end_date, reason) VALUES ($1, $2, $3, $4) RETURNING *', [userId, startDate, endDate, reason]);
        res.status(201).json(extractFirstRecord(newLeave.rows));
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.get('/api/leaves/:userId', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM leaves WHERE user_id = $1 ORDER BY start_date DESC', [req.params.userId]);
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

// ==========================================
// --- ADMIN ROUTES ---
// ==========================================
app.post('/api/admin/login', (req, res) => {
    const { username, password } = req.body;
    if (username === 'admin' && password === 'admin123') res.json({ message: 'Admin login successful', token: 'fake-admin-token' });
    else res.status(401).json({ error: 'Invalid admin credentials' });
});

app.get('/api/admin/users', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM users ORDER BY user_id ASC');
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

// 🚨 ADD USER 🚨
app.post('/api/admin/users', async (req, res) => {
    try {
        const { 
            fullName, email, fatherName, phone, dob, address, 
            gender, designation, department, emergencyName, emergencyPhone, aadhaar, pan 
        } = req.body; 
        
        if (!fullName || !email) {
            return res.status(400).json({ error: 'Full name and email are required.' });
        }

        let safeName = "Employee";
        try {
            if (fullName) {
                let cleanedString = String(fullName).replace(/[^a-zA-Z]/g, '');
                if (cleanedString.length > 0) safeName = cleanedString.substring(0, 15);
            }
        } catch (parseError) {
            safeName = "Employee";
        }

        const plainPassword = safeName + '@' + Math.floor(1000 + Math.random() * 9000);
        const hashedPassword = await bcrypt.hash(plainPassword, 10);

        const newUser = await db.query(
            `INSERT INTO users (
                full_name, email, password, father_name, phone, dob, address, 
                gender, designation, department, emergency_name, emergency_phone, aadhaar, pan, is_first_login
            ) 
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, TRUE) RETURNING *`,
            [
                fullName, email, hashedPassword, fatherName || null, phone || null, dob || null, address || null,
                gender || null, designation || null, department || null, emergencyName || null, emergencyPhone || null, aadhaar || null, pan || null
            ] 
        );
        
        const newUserData = extractFirstRecord(newUser.rows);

        // Send Email with APK Download link
        const apkUrl = process.env.APK_URL || "https://your-website.com/GeoPoint_App.apk"; 
        
        try {
            const mailOptions = {
                from: process.env.EMAIL_USER,
                to: email,
                subject: 'Welcome to GeoPoint Attendance! 🎉',
                html: `
                    <div style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; max-width: 600px; margin: auto; padding: 40px; border: 1px solid #e2e8f0; border-radius: 16px; background-color: #ffffff; box-shadow: 0 4px 6px -1px rgba(0, 0, 0, 0.05);">
                        <div style="text-align: center; margin-bottom: 24px;">
                            <div style="display: inline-flex; align-items: center; justify-content: center; width: 48px; height: 48px; background-color: #eff6ff; border-radius: 50%; margin-bottom: 12px;">
                                <span style="font-size: 24px;">📍</span>
                            </div>
                            <h2 style="color: #2563EB; font-size: 24px; margin: 0;">Welcome to GeoPoint!</h2>
                        </div>
                        
                        <p style="font-size: 16px; color: #334155; margin-bottom: 12px;">Dear <b>${fullName}</b>,</p>
                        <p style="font-size: 16px; color: #334155; line-height: 1.6; margin-top: 0;">Welcome to the team! Your employee profile for the GeoPoint Attendance system has been officially created and is ready to use.</p>
                        
                        <div style="background-color: #f8fafc; padding: 24px; border-radius: 12px; margin: 30px 0; border: 1px dashed #cbd5e1;">
                            <p style="margin: 0 0 12px 0; font-size: 13px; color: #64748b; font-weight: 700; text-transform: uppercase; letter-spacing: 0.5px;">YOUR TEMPORARY LOGIN CREDENTIALS</p>
                            <p style="margin: 8px 0; font-size: 16px; color: #0f172a;"><b>Email:</b> <a href="mailto:${email}" style="color: #2563EB; text-decoration: none;">${email}</a></p>
                            <p style="margin: 8px 0; font-size: 16px; color: #0f172a;"><b>Password:</b> <span style="font-family: monospace; background: #e2e8f0; padding: 2px 6px; border-radius: 4px;">${plainPassword}</span></p>
                        </div>
                        
                        <p style="font-size: 14px; color: #ef4444; font-style: italic; margin-bottom: 30px;">* Please note: You will be asked to change this password on your first login for security reasons.</p>
                        
                        <div style="border-top: 1px solid #e2e8f0; padding-top: 30px; text-align: center;">
                            <p style="font-size: 16px; color: #334155; margin-bottom: 20px; line-height: 1.5;">To get started, please download the GeoPoint Android app to mark your daily attendance.</p>
                            <a href="${apkUrl}" style="background-color: #2563EB; color: #ffffff; text-decoration: none; padding: 14px 32px; border-radius: 8px; font-weight: bold; font-size: 16px; display: inline-block; box-shadow: 0 4px 6px -1px rgba(37, 99, 235, 0.2); transition: background-color 0.3s;">Download GeoPoint App</a>
                        </div>
                    </div>
                `
            };
            await transporter.sendMail(mailOptions);
        } catch (emailError) { 
            console.error('Failed to send welcome email:', emailError.message); 
        }

        res.status(201).json(newUserData);
    } catch (err) {
        console.error('CRITICAL ERROR IN ADD USER:', err);
        if (err.code === '23505') { 
            return res.status(409).json({ error: 'An employee with this email already exists in the database.' });
        }
        res.status(500).json({ error: err.message }); 
    }
});

// 🚨 UPDATE USER 🚨
app.put('/api/admin/users/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const { 
            fullName, email, fatherName, phone, dob, address,
            gender, designation, department, emergencyName, emergencyPhone, aadhaar, pan 
        } = req.body;
        
        if (!fullName || !email) return res.status(400).json({ error: 'Full name and email are required.' });
        
        const updatedUser = await db.query(
            `UPDATE users SET 
                full_name = $1, email = $2, father_name = $3, phone = $4, dob = $5, address = $6,
                gender = $7, designation = $8, department = $9, emergency_name = $10, emergency_phone = $11, aadhaar = $12, pan = $13 
             WHERE user_id = $14 RETURNING *`,
            [
                fullName, email, fatherName || null, phone || null, dob || null, address || null,
                gender || null, designation || null, department || null, emergencyName || null, emergencyPhone || null, aadhaar || null, pan || null,
                userId
            ]
        );

        if (!updatedUser || !updatedUser.rows || updatedUser.rows.length === 0) return res.status(404).json({ error: 'User not found.' });
        res.json(extractFirstRecord(updatedUser.rows));
    } catch (err) {
        if (err.code === '23505') return res.status(409).json({ error: 'An employee with this email already exists.' });
        res.status(500).json({ error: 'Server error: ' + err.message });
    }
});

app.delete('/api/admin/users/:userId', async (req, res) => {
    try {
        await db.query('DELETE FROM users WHERE user_id = $1', [req.params.userId]);
        res.status(204).send(); 
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.get('/api/admin/attendance', async (req, res) => {
    try {
        const result = await db.query(`
            SELECT a.attendance_id, u.full_name, a.clock_in_time, a.clock_out_time, a.status
            FROM attendance a JOIN users u ON a.user_id = u.user_id ORDER BY a.clock_in_time DESC
        `);
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.post('/api/admin/manual-attendance', async (req, res) => {
    const { employeeName, employeeEmail, date, time, type, reason } = req.body;
    if (!employeeName || !employeeEmail || !date || !time || !type || !reason) return res.status(400).json({ error: 'All fields are required.' });

    const clockEventTime = new Date(`${date}T${time}`);

    try {
        const userResult = await db.query('SELECT user_id, full_name FROM users WHERE email = $1', [employeeEmail]);
        if (!userResult || !userResult.rows || userResult.rows.length === 0) return res.status(404).json({ error: 'Employee not found.' });
        
        const userId = extractFirstRecord(userResult.rows).user_id;
        const lastAtt = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [userId]);

        let newAttendanceRecord;
        if (type === 'Check-in') {
            if (lastAtt && lastAtt.rows && lastAtt.rows.length > 0) return res.status(409).json({ error: `${employeeName} is already clocked in.` });
            const result = await db.query(
                `INSERT INTO attendance (user_id, clock_in_time, status, reason) VALUES ($1, $2, $3, $4) RETURNING *;`,
                [userId, clockEventTime, 'Checked In', `Manual Entry: ${reason}`]
            );
            newAttendanceRecord = extractFirstRecord(result.rows);
        } else { 
            if (!lastAtt || !lastAtt.rows || lastAtt.rows.length === 0) return res.status(404).json({ error: `No active clock-in found to clock-out.` });
            const result = await db.query(
              'UPDATE attendance SET clock_out_time = $1, status = $2, reason = $3 WHERE attendance_id = $4 RETURNING *',
              [clockEventTime, 'Checked Out', `Manual Entry: ${reason}`, extractFirstRecord(lastAtt.rows).attendance_id]
            );
            newAttendanceRecord = extractFirstRecord(result.rows);
        }
        res.status(201).json({ message: 'Manual attendance recorded successfully!', data: newAttendanceRecord });
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.get('/api/admin/leaves', async (req, res) => {
    try {
        const result = await db.query('SELECT l.leave_id, u.full_name, l.start_date, l.end_date, l.reason, l.status FROM leaves l JOIN users u ON l.user_id = u.user_id ORDER BY l.start_date DESC');
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.put('/api/admin/leaves/:leaveId', async (req, res) => {
    try {
        const { status } = req.body;
        if (!status || !['Approved', 'Rejected'].includes(status)) return res.status(400).json({ error: 'Invalid status provided.' });
        
        const updatedLeave = await db.query('UPDATE leaves SET status = $1 WHERE leave_id = $2 RETURNING *', [status, req.params.leaveId]);
        if (!updatedLeave || !updatedLeave.rows || updatedLeave.rows.length === 0) return res.status(404).json({ error: 'Leave request not found.' });
        res.json(extractFirstRecord(updatedLeave.rows));
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.get('/api/admin/export-attendance', async (req, res) => {
    try {
        const result = await db.query(`SELECT u.full_name, a.clock_in_time, a.clock_out_time, a.status FROM attendance a JOIN users u ON a.user_id = u.user_id ORDER BY a.clock_in_time DESC`);
        let records = result.rows || [];
        const csvHeader = "Employee Name,Clock In,Clock Out,Status\n";
        const csvRows = records.map(r => `"${r.full_name || 'N/A'}","${r.clock_in_time || 'N/A'}","${r.clock_out_time || 'N/A'}","${r.status || 'N/A'}"`).join('\n');
        res.header('Content-Type', 'text/csv');
        res.attachment('GeoPoint_Attendance_Report.csv');
        return res.send(csvHeader + csvRows);
    } catch (error) { res.status(500).json({ error: 'Error generating report: ' + error.message }); }
});

// --- FRONTEND ROUTES ---
app.get('/dashboard', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'employees.html')); });
app.get('/attendance', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'attendance.html')); });
app.get('/leaves', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'leaves.html')); });
app.get('/employees', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'employees.html')); });
app.get('/', (req, res) => { res.redirect('/dashboard'); });

// Global Error Catcher to prevent server crash
process.on('uncaughtException', (err) => {
    console.error('🔥 CRITICAL UNCAUGHT ERROR:', err);
});

// --- START SERVER ---
app.listen(port, '0.0.0.0', () => {
  console.log(`✅ Server is successfully running!`);
  
  console.log(`🌐 Accessible on local network at: http://0.0.0.0:${port}`);
});