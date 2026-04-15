const express = require('express');
const cors = require('cors');
const path = require('path');
const fs = require('fs'); 
const db = require('./db');
const nodemailer = require('nodemailer'); 
require('dotenv').config();

// ==========================================
// 🛠️ SMART BCRYPT FALLBACK & MULTER SETUP
// ==========================================
let bcrypt;
try {
    bcrypt = require('bcrypt');
} catch (e) {
    console.warn("\n⚠️ WARNING: 'bcrypt' is not installed! Passwords will not be encrypted.");
    bcrypt = { hash: async (pass) => pass, compare: async (plain, hash) => plain === hash };
}

let multer;
let upload;
try {
    multer = require('multer');
    const uploadDir = path.join(__dirname, 'public', 'uploads');
    if (!fs.existsSync(uploadDir)) { fs.mkdirSync(uploadDir, { recursive: true }); }
    
    const storage = multer.diskStorage({
        destination: function (req, file, cb) { cb(null, uploadDir); },
        filename: function (req, file, cb) {
            const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
            cb(null, 'profile-' + uniqueSuffix + path.extname(file.originalname));
        }
    });
    upload = multer({ storage: storage });
} catch(e) {
    console.warn("\n⚠️ WARNING: 'multer' is not installed! Profile uploads will fail.");
    upload = { single: () => (req, res, next) => next() };
}

const app = express();
const port = 3000;

app.use(cors());
app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

// ==========================================
// 🛠️ AUTO-HEALER (DATABASE MIGRATION)
// ==========================================
async function autoHealDatabase() {
    console.log("🛠️ Checking database schema for Features & Auto-Healing...");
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
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS is_first_login BOOLEAN DEFAULT TRUE;',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS device_id VARCHAR(255);',
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS profile_pic TEXT;', 
        
        // 🚀 SETTINGS & GEOFENCE TABLE UPDATE 🚀
        `CREATE TABLE IF NOT EXISTS geofence (
            geofence_id SERIAL PRIMARY KEY, 
            latitude DOUBLE PRECISION, 
            longitude DOUBLE PRECISION, 
            radius_meters INTEGER,
            support_phone VARCHAR(50),
            support_email VARCHAR(255)
        );`,
        
        // Ensure columns exist if table was already created before
        'ALTER TABLE geofence ADD COLUMN IF NOT EXISTS support_phone VARCHAR(50);',
        'ALTER TABLE geofence ADD COLUMN IF NOT EXISTS support_email VARCHAR(255);',

        // 🚀 NEW: Broadcast Announcements Table
        `CREATE TABLE IF NOT EXISTS announcements (
            id SERIAL PRIMARY KEY, message TEXT NOT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        );`,

        `CREATE TABLE IF NOT EXISTS attendance (
            attendance_id SERIAL PRIMARY KEY, user_id INTEGER, clock_in_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            clock_out_time TIMESTAMP, clock_in_latitude DOUBLE PRECISION, clock_in_longitude DOUBLE PRECISION,
            clock_out_latitude DOUBLE PRECISION, clock_out_longitude DOUBLE PRECISION, status VARCHAR(50), reason TEXT
        );`,
        
        `CREATE TABLE IF NOT EXISTS admin_users (
            id SERIAL PRIMARY KEY, username VARCHAR(50) UNIQUE, email VARCHAR(255), 
            password VARCHAR(255), reset_otp VARCHAR(10), otp_expiry TIMESTAMP
        );`
    ];
    
    for (let query of queries) {
        try { await db.query(query); } catch (e) { /* Ignore safely */ }
    }

    try {
        const geoCheck = await db.query('SELECT * FROM geofence');
        if (!geoCheck || (geoCheck.rows && geoCheck.rows.length === 0)) {
            await db.query('INSERT INTO geofence (geofence_id, latitude, longitude, radius_meters, support_phone, support_email) VALUES (1, 0, 0, 50000000, $1, $2)', ['+91 98765 43210', 'hr@geopoint.com']);
            console.log(`✅ Default Global Geofence & Settings created for testing!`);
        }

        const adminCheck = await db.query('SELECT * FROM admin_users');
        if (!adminCheck || (adminCheck.rows && adminCheck.rows.length === 0)) {
            const hashedAdminPass = await bcrypt.hash('admin123', 10);
            const adminEmail = process.env.EMAIL_USER || 'admin@geopoint.com'; 
            await db.query('INSERT INTO admin_users (username, email, password) VALUES ($1, $2, $3)', ['admin', adminEmail, hashedAdminPass]);
            console.log(`✅ Default Admin created! User: admin | Pass: admin123`);
        }
    } catch(e) { console.error("Autoheal data seeding failed:", e.message); }
    console.log("✅ Database schema is up to date!");
}
autoHealDatabase();

function getDistance(lat1, lon1, lat2, lon2) {
  const R = 6371e3; const φ1 = lat1 * Math.PI/180; const φ2 = lat2 * Math.PI/180;
  const Δφ = (lat2-lat1) * Math.PI/180; const Δλ = (lon2-lon1) * Math.PI/180;
  const a = Math.sin(Δφ/2) * Math.sin(Δφ/2) + Math.cos(φ1) * Math.cos(φ2) * Math.sin(Δλ/2) * Math.sin(Δλ/2);
  return R * (2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a))); 
}

function extractFirstRecord(rows) {
    if (!rows) return null;
    const flatArray = Array.isArray(rows) ? rows.flat(Infinity) : [rows];
    for (let item of flatArray) {
        if (item && typeof item === 'object') {
            const normalizedObj = {};
            for (let key in item) normalizedObj[key.toLowerCase()] = item[key];
            if (normalizedObj.email !== undefined || normalizedObj.user_id !== undefined || normalizedObj.id !== undefined ||
                normalizedObj.geofence_id !== undefined || normalizedObj.attendance_id !== undefined || normalizedObj.leave_id !== undefined) {
                return normalizedObj;
            }
        }
    }
    return null;
}

function generatePremiumEmailTemplate(name, otp, role) {
    return `
    <div style="font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #f1f5f9; padding: 40px 20px; margin: 0;">
        <div style="max-width: 560px; margin: 0 auto; background-color: #ffffff; border-radius: 16px; overflow: hidden; box-shadow: 0 10px 25px -5px rgba(0, 0, 0, 0.05); border: 1px solid #e2e8f0;">
            
            <div style="background: linear-gradient(135deg, #1e3a8a 0%, #3b82f6 100%); padding: 30px 20px; text-align: center;">
                <div style="margin: 0 auto 12px auto; width: 56px; height: 56px; background: #ffffff; border-radius: 14px; text-align: center; box-shadow: 0 4px 15px rgba(0,0,0,0.15);">
                    <table role="presentation" width="100%" height="100%" cellpadding="0" cellspacing="0" border="0" style="height: 56px; width: 56px;">
                        <tr>
                            <td align="center" valign="middle" style="font-family: 'Arial Black', Helvetica, Arial, sans-serif; font-size: 26px; font-weight: 900; color: #1d4ed8; padding-top: 2px;">
                                G<span style="color: #10b981;">.</span>
                            </td>
                        </tr>
                    </table>
                </div>
                <h1 style="color: #ffffff; margin: 0; font-size: 20px; font-weight: 800; letter-spacing: -0.5px;">GeoPoint Enterprise</h1>
                <p style="color: #bfdbfe; margin: 6px 0 0 0; font-size: 11px; font-weight: 600; text-transform: uppercase; letter-spacing: 1.5px;">Account Security Alert</p>
            </div>
            
            <div style="padding: 30px 25px;">
                <h2 style="font-size: 16px; color: #0f172a; font-weight: 700; margin: 0 0 12px 0;">Hello ${name},</h2>
                <p style="color: #475569; font-size: 13px; line-height: 1.6; margin-bottom: 20px;">
                    We received a request to verify your GeoPoint <b>${role}</b> identity. Please use the secure authentication code below to complete your process.
                </p>
                
                <div style="background-color: #f8fafc; border: 1px dashed #94a3b8; border-radius: 12px; padding: 16px; text-align: center; margin: 24px auto; max-width: 250px;">
                    <p style="margin: 0 0 6px 0; font-size: 10px; color: #64748b; font-weight: 700; text-transform: uppercase; letter-spacing: 1px;">Verification Code</p>
                    <span style="font-family: 'Courier New', Courier, monospace; font-size: 28px; font-weight: 900; letter-spacing: 8px; color: #1e40af; display: block; margin-left: 8px;">${otp}</span>
                </div>
                
                <div style="background-color: #fff1f2; border-left: 4px solid #e11d48; padding: 14px; border-radius: 0 8px 8px 0; margin-top: 24px;">
                    <h3 style="font-size: 12px; color: #be123c; margin: 0 0 6px 0; font-weight: 700; text-transform: uppercase;">Security Notice</h3>
                    <ul style="color: #881337; font-size: 12px; line-height: 1.5; padding-left: 18px; margin: 0;">
                        <li>This code is valid for exactly <b>10 minutes</b>.</li>
                        <li><b>Never share this code</b> with anyone, including GeoPoint staff.</li>
                        <li>If you didn't request this, please contact IT Support immediately.</li>
                    </ul>
                </div>
            </div>
            
            <div style="background-color: #f8fafc; padding: 20px; text-align: center; border-top: 1px solid #f1f5f9;">
                <p style="color: #94a3b8; font-size: 11px; margin: 0; line-height: 1.5;">
                    This is an automated security message generated by<br><b>GeoPoint Enterprise HR System</b>.<br>© ${new Date().getFullYear()} All rights reserved.
                </p>
            </div>
        </div>
    </div>
    `;
}

const transporter = nodemailer.createTransport({ service: 'gmail', auth: { user: process.env.EMAIL_USER, pass: process.env.EMAIL_PASS } });

// ==========================================
// --- EMPLOYEE APP API ROUTES ---
// ==========================================

app.post('/api/login', async (req, res) => {
  try {
    const { email, password, deviceId } = req.body;
    if (!email || !password || !deviceId) return res.status(400).json({ error: 'Email, password, and device signature are required.' });

    const userResult = await db.query('SELECT * FROM users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
    if (!userResult || !userResult.rows || userResult.rows.length === 0) return res.status(404).json({ error: 'User not found' });
    
    const user = extractFirstRecord(userResult.rows);
    let isMatch = false;
    if (user.password.startsWith('$2b$') || user.password.startsWith('$2a$')) isMatch = await bcrypt.compare(password, user.password);
    else isMatch = (user.password === password);

    if (!isMatch) return res.status(401).json({ error: 'Invalid credentials' });
    
    const dbDeviceId = user.device_id || user.deviceid;
    if (!dbDeviceId) {
        await db.query('UPDATE users SET device_id = $1 WHERE user_id = $2', [deviceId, user.user_id]);
    } else if (dbDeviceId !== deviceId) {
        return res.status(403).json({ error: 'Device Mismatch! Your account is locked to another mobile device. Please contact HR to unlock your device access.' });
    }

    if (user.is_first_login || user.is_first_login === null) {
        return res.status(200).json({ message: 'First login detected.', userId: user.user_id, email: user.email, profilePic: user.profile_pic, requirePasswordChange: true });
    }
    
    res.status(200).json({ message: 'Login successful', userId: user.user_id, fullName: user.full_name, email: user.email, profilePic: user.profile_pic, requirePasswordChange: false });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

app.post('/api/upload-profile/:userId', upload.single('profilePic'), async (req, res) => {
    try {
        if (!req.file) return res.status(400).json({ error: 'No file uploaded.' });
        const userId = req.params.userId;
        const profilePicUrl = '/uploads/' + req.file.filename; 
        await db.query('UPDATE users SET profile_pic = $1 WHERE user_id = $2', [profilePicUrl, userId]);
        res.status(200).json({ message: 'Profile updated successfully!', profilePicUrl: profilePicUrl });
    } catch (err) { res.status(500).json({ error: 'Server error: ' + err.message }); }
});

app.post('/api/change-password', async (req, res) => {
    try {
        const { userId, oldPassword, newPassword } = req.body;
        const userResult = await db.query('SELECT * FROM users WHERE user_id = $1', [userId]);
        const user = extractFirstRecord(userResult.rows);
        let isMatch = false;
        if (user.password.startsWith('$2b$') || user.password.startsWith('$2a$')) isMatch = await bcrypt.compare(oldPassword, user.password);
        else isMatch = (user.password === oldPassword);

        if (!isMatch) return res.status(401).json({ error: 'Current password is incorrect.' });
        const hashedNewPassword = await bcrypt.hash(newPassword, 10);
        await db.query('UPDATE users SET password = $1, is_first_login = FALSE WHERE user_id = $2', [hashedNewPassword, userId]);
        res.status(200).json({ message: 'Password changed successfully!' });
    } catch (error) { res.status(500).json({ error: error.message }); }
});

app.post('/api/forgot-password', async (req, res) => {
    const { email } = req.body;
    try {
        const userResult = await db.query('SELECT * FROM users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
        if (!userResult || !userResult.rows || userResult.rows.length === 0) return res.status(404).json({ error: 'No user registered with this email!' });

        const user = extractFirstRecord(userResult.rows);
        const otp = Math.floor(1000 + Math.random() * 9000).toString();
        const expiryTime = new Date(); expiryTime.setMinutes(expiryTime.getMinutes() + 10);

        await db.query('UPDATE users SET reset_otp = $1, otp_expiry = $2 WHERE email = $3', [otp, expiryTime, user.email]);
        
        await transporter.sendMail({ 
            from: '"GeoPoint Security (No-Reply)" <' + process.env.EMAIL_USER + '>', 
            to: email.trim(), 
            subject: 'GeoPoint - Password Reset', 
            html: generatePremiumEmailTemplate(user.full_name || 'Employee', otp, 'Employee') 
        });
        
        res.status(200).json({ message: 'OTP successfully sent.' });
    } catch (error) { res.status(500).json({ error: 'Error sending email: ' + error.message }); }
});

app.post('/api/reset-password', async (req, res) => {
    const { email, otp, newPassword } = req.body;
    try {
        const userResult = await db.query('SELECT * FROM users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
        const user = extractFirstRecord(userResult.rows);
        const dbOtp = user.reset_otp || user.resetotp;
        const dbExpiry = user.otp_expiry || user.otpexpiry;

        if (String(dbOtp).trim() !== String(otp).trim()) return res.status(400).json({ error: 'Invalid OTP!' });
        if (new Date() > new Date(dbExpiry)) return res.status(400).json({ error: 'OTP has expired.' });

        const hashedNewPassword = await bcrypt.hash(newPassword, 10);
        await db.query('UPDATE users SET password = $1, reset_otp = NULL, otp_expiry = NULL, is_first_login = FALSE WHERE email = $2', [hashedNewPassword, user.email]);
        res.status(200).json({ message: 'Password reset successful!' });
    } catch (error) { res.status(500).json({ error: error.message }); }
});

app.post('/api/clock-in', async (req, res) => {
  try {
    const { userId, latitude, longitude } = req.body;
    if (!userId || latitude == null || longitude == null) return res.status(400).json({ error: "Invalid location data received." });

    const geofenceResult = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
    const office = extractFirstRecord(geofenceResult.rows);
    if (!office || office.latitude == null || office.longitude == null) return res.status(500).json({ error: "Office location is not configured in the database." });

    const distance = getDistance(latitude, longitude, office.latitude, office.longitude);
    if (distance > office.radius_meters) {
        const distanceInKm = (distance / 1000).toFixed(2);
        return res.status(400).json({ error: `Access Denied: You are currently ${distanceInKm} km away from the workplace. Clock-in is only permitted within ${office.radius_meters} meters of the authorized office location.` });
    }

    const newAttendance = await db.query('INSERT INTO attendance (user_id, clock_in_latitude, clock_in_longitude, status) VALUES ($1, $2, $3, $4) RETURNING *', [userId, latitude, longitude, 'Checked In']);
    res.status(201).json({ message: `Clock-in successful!`, attendance: extractFirstRecord(newAttendance.rows) });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

app.post('/api/clock-out', async (req, res) => {
  try {
    const { userId, latitude, longitude } = req.body;
    const lastAttendanceResult = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [userId]);
    if (!lastAttendanceResult || !lastAttendanceResult.rows || lastAttendanceResult.rows.length === 0) return res.status(400).json({ error: "No active check-in found to clock out from." });

    const attendanceRecord = extractFirstRecord(lastAttendanceResult.rows);
    await db.query('UPDATE attendance SET clock_out_time = NOW(), clock_out_latitude = $1, clock_out_longitude = $2, status = $3 WHERE attendance_id = $4', [latitude, longitude, 'Checked Out', attendanceRecord.attendance_id]);
    res.status(200).json({ message: 'Clock-out successful!' });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

app.get('/api/status/:userId', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [req.params.userId]);
        if (result && result.rows && result.rows.length > 0) res.json({ status: extractFirstRecord(result.rows).status }); 
        else res.json({ status: 'Checked Out' });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.get('/api/attendance/:userId', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM attendance WHERE user_id = $1 ORDER BY clock_in_time DESC', [req.params.userId]);
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.post('/api/leaves', async (req, res) => {
    try {
        const { userId, startDate, endDate, reason } = req.body;
        const newLeave = await db.query('INSERT INTO leaves (user_id, start_date, end_date, reason) VALUES ($1, $2, $3, $4) RETURNING *', [userId, startDate, endDate, reason]);
        res.status(201).json(extractFirstRecord(newLeave.rows));
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.get('/api/leaves/:userId', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM leaves WHERE user_id = $1 ORDER BY start_date DESC', [req.params.userId]);
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: err.message }); }
});

// 🚀 Fetch Latest Broadcast for Employee App
app.get('/api/broadcast', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM announcements ORDER BY created_at DESC LIMIT 1');
        if (result.rows && result.rows.length > 0) {
            res.json(extractFirstRecord(result.rows));
        } else {
            res.json(null);
        }
    } catch (err) { res.status(500).json({ error: err.message }); }
});

// 🚀 NEW: ROUTE FOR MOBILE APP TO FETCH HR CONTACTS 🚀
app.get('/api/settings', async (req, res) => {
    try {
        // BUG FIX: Added this route inside Mobile APIs section, fetching all columns
        const result = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
        const settings = extractFirstRecord(result.rows);
        res.json({
            phone: settings?.support_phone || '+91 00000 00000',
            email: settings?.support_email || 'admin@company.com'
        });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

// ==========================================
// --- SECURE ADMIN ROUTES ---
// ==========================================

app.post('/api/admin/login', async (req, res) => {
    try {
        const { username, password } = req.body;
        const result = await db.query('SELECT * FROM admin_users WHERE username = $1 OR email = $1', [username.trim()]);
        const admin = extractFirstRecord(result.rows || result);
        if (!admin) return res.status(401).json({ error: 'Invalid admin credentials' });
        
        const isMatch = await bcrypt.compare(password, admin.password);
        if (isMatch) res.json({ message: 'Admin login successful', token: 'fake-admin-token' });
        else res.status(401).json({ error: 'Invalid admin credentials' });
    } catch(e) { res.status(500).json({ error: e.message }); }
});

app.post('/api/admin/forgot-password', async (req, res) => {
    const { email } = req.body;
    try {
        const result = await db.query('SELECT * FROM admin_users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
        const admin = extractFirstRecord(result.rows || result);
        if (!admin) return res.status(404).json({ error: 'No admin registered with this email!' });

        const otp = Math.floor(1000 + Math.random() * 9000).toString();
        const expiryTime = new Date(); expiryTime.setMinutes(expiryTime.getMinutes() + 10);
        await db.query('UPDATE admin_users SET reset_otp = $1, otp_expiry = $2 WHERE id = $3', [otp, expiryTime, admin.id]);
        
        const mailOptions = {
            from: '"GeoPoint Security (No-Reply)" <' + process.env.EMAIL_USER + '>', 
            to: email.trim(), 
            subject: 'GeoPoint Admin - Password Reset Verification Code',
            html: generatePremiumEmailTemplate('Administrator', otp, 'Administrator')
        };
        await transporter.sendMail(mailOptions);
        res.status(200).json({ message: 'OTP successfully sent to admin email.' });
    } catch (error) { res.status(500).json({ error: 'Server error while sending email: ' + error.message }); }
});

app.post('/api/admin/reset-password', async (req, res) => {
    const { email, otp, newPassword } = req.body;
    try {
        const result = await db.query('SELECT * FROM admin_users WHERE LOWER(email) = LOWER($1)', [email.trim()]);
        const admin = extractFirstRecord(result.rows || result);
        
        if (String(admin.reset_otp).trim() !== String(otp).trim()) return res.status(400).json({ error: 'Invalid OTP!' });

        const hashedNewPassword = await bcrypt.hash(newPassword, 10);
        await db.query('UPDATE admin_users SET password = $1, reset_otp = NULL, otp_expiry = NULL WHERE id = $2', [hashedNewPassword, admin.id]);
        res.status(200).json({ message: 'Admin password reset successful!' });
    } catch (error) { res.status(500).json({ error: 'Server error: ' + error.message }); }
});

app.get('/api/admin/users', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM users ORDER BY user_id DESC');
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.post('/api/admin/users', async (req, res) => {
    try {
        const { fullName, email, fatherName, phone, dob, address, gender, designation, department, emergencyName, emergencyPhone, aadhaar, pan } = req.body; 
        let safeName = "Employee";
        try {
            if (fullName) {
                let cleanedString = String(fullName).replace(/[^a-zA-Z]/g, '');
                if (cleanedString.length > 0) safeName = cleanedString.substring(0, 15);
            }
        } catch (e) {}

        const plainPassword = safeName + '@' + Math.floor(1000 + Math.random() * 9000);
        const hashedPassword = await bcrypt.hash(plainPassword, 10);

        const newUser = await db.query(
            `INSERT INTO users (full_name, email, password, father_name, phone, dob, address, gender, designation, department, emergency_name, emergency_phone, aadhaar, pan, is_first_login) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, TRUE) RETURNING *`,
            [fullName, email, hashedPassword, fatherName || null, phone || null, dob || null, address || null, gender || null, designation || null, department || null, emergencyName || null, emergencyPhone || null, aadhaar || null, pan || null] 
        );
        const newUserData = extractFirstRecord(newUser.rows);

        // 🚀 DYNAMIC APK URL WITH FALLBACK 🚀
        const apkUrl = process.env.APK_URL || "https://drive.google.com/uc?export=download&id=1XONiqZovZ90Q6dF5Cr7MKLHNtZP3-d7k"; 
        
        try {
            await transporter.sendMail({
                from: '"GeoPoint HR (No-Reply)" <' + process.env.EMAIL_USER + '>', 
                to: email.trim(), 
                subject: 'Welcome to GeoPoint! Your Account is Ready 🎉',
                html: `
                    <div style="font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #f1f5f9; padding: 40px 20px; margin: 0;">
                        <div style="max-width: 560px; margin: 0 auto; background-color: #ffffff; border-radius: 16px; overflow: hidden; box-shadow: 0 10px 25px -5px rgba(0, 0, 0, 0.05); border: 1px solid #e2e8f0;">
                            
                            <div style="background: linear-gradient(135deg, #1e3a8a 0%, #3b82f6 100%); padding: 30px 20px; text-align: center;">
                                <div style="margin: 0 auto 16px auto; width: 56px; height: 56px; background: #ffffff; border-radius: 14px; text-align: center; box-shadow: 0 4px 15px rgba(0,0,0,0.15);">
                                    <table role="presentation" width="100%" height="100%" cellpadding="0" cellspacing="0" border="0" style="height: 56px; width: 56px;">
                                        <tr>
                                            <td align="center" valign="middle" style="font-family: 'Arial Black', Helvetica, Arial, sans-serif; font-size: 26px; font-weight: 900; color: #1d4ed8; padding-top: 2px;">
                                                G<span style="color: #10b981;">.</span>
                                            </td>
                                        </tr>
                                    </table>
                                </div>
                                <h1 style="color: #ffffff; margin: 0; font-size: 24px; font-weight: 800; letter-spacing: -0.5px;">Welcome Aboard!</h1>
                                <p style="color: #bfdbfe; margin: 6px 0 0 0; font-size: 12px; font-weight: 500;">GeoPoint Enterprise HR System</p>
                            </div>
                            
                            <div style="padding: 32px 24px;">
                                <h2 style="font-size: 18px; color: #0f172a; font-weight: 800; margin: 0 0 12px 0;">Hello ${fullName},</h2>
                                <p style="color: #475569; font-size: 13px; line-height: 1.6; margin-bottom: 24px;">
                                    We are thrilled to have you join the team! Your official employee profile has been successfully configured in our system. Below are your secure login credentials to access the portal.
                                </p>
                                
                                <div style="background-color: #f8fafc; border: 1px solid #e2e8f0; border-radius: 12px; padding: 16px; margin: 0 auto 24px auto; max-width: 320px;">
                                    <h3 style="margin: 0 0 12px 0; font-size: 10px; color: #64748b; font-weight: 700; text-transform: uppercase; letter-spacing: 1px; border-bottom: 1px dashed #cbd5e1; padding-bottom: 8px; text-align: center;">Access Credentials</h3>
                                    
                                    <table style="width: 100%; border-collapse: collapse; table-layout: fixed;">
                                        <tr>
                                            <td style="padding: 6px 0; color: #64748b; font-size: 11px; font-weight: 600; width: 35%; text-align: right; padding-right: 12px;">User ID</td>
                                            <td style="padding: 6px 0; color: #0f172a; font-size: 12px; font-weight: 800; width: 65%;">EMP-${String(newUserData.user_id).padStart(4, '0')}</td>
                                        </tr>
                                        <tr>
                                            <td style="padding: 6px 0; color: #64748b; font-size: 11px; font-weight: 600; text-align: right; padding-right: 12px;">Email</td>
                                            <td style="padding: 6px 0; color: #2563eb; font-size: 12px; font-weight: 700; word-break: break-all;">${email}</td>
                                        </tr>
                                        <tr>
                                            <td style="padding: 6px 0; color: #64748b; font-size: 11px; font-weight: 600; text-align: right; padding-right: 12px;">Password</td>
                                            <td style="padding: 6px 0;">
                                                <span style="font-family: 'Courier New', monospace; font-size: 12px; font-weight: 800; color: #0f172a; background: #e2e8f0; padding: 3px 6px; border-radius: 4px; display: inline-block;">${plainPassword}</span>
                                            </td>
                                        </tr>
                                    </table>
                                    <p style="margin: 12px 0 0 0; font-size: 10px; color: #ef4444; font-style: italic; text-align: center;">* Change this upon first login.</p>
                                </div>
                                
                                <div style="text-align: center; margin-top: 24px;">
                                    <p style="color: #475569; font-size: 12px; margin-bottom: 12px; font-weight: 500;">Ready to get started? Download your mobile app below:</p>
                                    <a href="${apkUrl}" style="display: inline-block; background: linear-gradient(135deg, #2563eb, #4f46e5); color: #ffffff; text-decoration: none; padding: 12px 28px; border-radius: 8px; font-weight: 700; font-size: 13px; box-shadow: 0 4px 12px 0 rgba(37, 99, 235, 0.3); border: 1px solid #1d4ed8;">
                                        Download App (Android)
                                    </a>
                                </div>
                            </div>
                            
                            <div style="background-color: #f8fafc; padding: 20px; text-align: center; border-top: 1px solid #f1f5f9;">
                                <p style="color: #94a3b8; font-size: 11px; margin: 0; line-height: 1.5;">
                                    For any technical assistance, please contact the HR or IT administration.<br>© ${new Date().getFullYear()} GeoPoint Systems.
                                </p>
                            </div>
                        </div>
                    </div>
                `
            });
        } catch (e) { console.error('Failed to send email:', e.message); }

        res.status(201).json(newUserData);
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.put('/api/admin/users/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const { fullName, email, fatherName, phone, dob, address, gender, designation, department, emergencyName, emergencyPhone, aadhaar, pan } = req.body;
        const updatedUser = await db.query(
            `UPDATE users SET full_name = $1, email = $2, father_name = $3, phone = $4, dob = $5, address = $6, gender = $7, designation = $8, department = $9, emergency_name = $10, emergency_phone = $11, aadhaar = $12, pan = $13 WHERE user_id = $14 RETURNING *`,
            [fullName, email, fatherName || null, phone || null, dob || null, address || null, gender || null, designation || null, department || null, emergencyName || null, emergencyPhone || null, aadhaar || null, pan || null, userId]
        );
        res.json(extractFirstRecord(updatedUser.rows));
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.delete('/api/admin/users/:userId', async (req, res) => {
    try {
        await db.query('DELETE FROM users WHERE user_id = $1', [req.params.userId]);
        res.status(204).send(); 
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.post('/api/admin/reset-device/:userId', async (req, res) => {
    try {
        await db.query('UPDATE users SET device_id = NULL WHERE user_id = $1', [req.params.userId]);
        res.status(200).json({ message: "Device lock removed successfully! Employee can now log in from a new device." });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

// 🚀 NEW: COMBINED SETTINGS ROUTES (Geofence + HR Contacts) 🚀
app.get('/api/admin/settings', async (req, res) => {
    try {
        const result = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
        res.json(extractFirstRecord(result.rows) || { latitude: 0, longitude: 0, radius_meters: 50, support_phone: '', support_email: '' });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.put('/api/admin/settings', async (req, res) => {
    try {
        const { latitude, longitude, radius, supportPhone, supportEmail } = req.body;
        await db.query(
            'UPDATE geofence SET latitude = $1, longitude = $2, radius_meters = $3, support_phone = $4, support_email = $5 WHERE geofence_id = 1', 
            [latitude, longitude, radius, supportPhone, supportEmail]
        );
        res.json({ message: 'System settings updated successfully!' });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.get('/api/admin/attendance', async (req, res) => {
    try {
        const result = await db.query(`SELECT a.attendance_id, u.full_name, a.clock_in_time, a.clock_out_time, a.status FROM attendance a JOIN users u ON a.user_id = u.user_id ORDER BY a.clock_in_time DESC`);
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.post('/api/admin/manual-attendance', async (req, res) => {
    const { employeeEmail, date, time, type, reason } = req.body;
    const clockEventTime = new Date(`${date}T${time}`);
    try {
        const userResult = await db.query('SELECT user_id FROM users WHERE email = $1', [employeeEmail]);
        if (!userResult || userResult.rowCount === 0) return res.status(404).json({ error: 'Employee not found.' });
        
        const userId = extractFirstRecord(userResult.rows).user_id;
        const lastAtt = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [userId]);

        if (type === 'Check-in') {
            await db.query(`INSERT INTO attendance (user_id, clock_in_time, status, reason) VALUES ($1, $2, $3, $4)`, [userId, clockEventTime, 'Checked In', `Manual Entry: ${reason}`]);
        } else { 
            await db.query('UPDATE attendance SET clock_out_time = $1, status = $2, reason = $3 WHERE attendance_id = $4', [clockEventTime, 'Checked Out', `Manual Entry: ${reason}`, extractFirstRecord(lastAtt.rows).attendance_id]);
        }
        res.status(201).json({ message: 'Manual attendance recorded successfully!' });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.get('/api/admin/leaves', async (req, res) => {
    try {
        const result = await db.query('SELECT l.leave_id, u.full_name, l.start_date, l.end_date, l.reason, l.status FROM leaves l JOIN users u ON l.user_id = u.user_id ORDER BY l.start_date DESC');
        res.json(result.rows || []);
    } catch (err) { res.status(500).json({ error: err.message }); }
});

// 🚀 UPDATED LEAVE APPROVAL/REJECTION WITH PREMIUM EMAIL NOTIFICATION 🚀
app.put('/api/admin/leaves/:leaveId', async (req, res) => {
    try {
        const { status } = req.body;
        const leaveId = req.params.leaveId;

        // 1. Leave status update karo DB mein
        const updatedLeave = await db.query('UPDATE leaves SET status = $1 WHERE leave_id = $2 RETURNING *', [status, leaveId]);
        const leaveRecord = extractFirstRecord(updatedLeave.rows);
        
        if (!leaveRecord) return res.status(404).json({ error: "Leave record not found" });

        // 2. Email bhejne ke liye employee ki details fetch karo
        const userResult = await db.query('SELECT full_name, email FROM users WHERE user_id = $1', [leaveRecord.user_id]);
        const user = extractFirstRecord(userResult.rows);

        // 3. Agar user mil gaya aur email hai, toh premium HTML email send karo
        if (user && user.email) {
            const isApproved = status === 'Approved';
            
            // Premium design colors and emojis
            const headerGradient = isApproved ? 'linear-gradient(135deg, #059669 0%, #10b981 100%)' : 'linear-gradient(135deg, #475569 0%, #64748b 100%)';
            const logoColor = isApproved ? '#059669' : '#475569';
            const logoDotColor = isApproved ? '#10b981' : '#94a3b8';
            const badgeBg = isApproved ? '#d1fae5' : '#f1f5f9';
            const badgeText = isApproved ? '#065f46' : '#334155';
            const titleText = isApproved ? 'Leave Request Approved' : 'Leave Request Update';
            
            // Beautiful tailored messages
            const introMsg = isApproved 
                ? `Great news! Your time off has been officially approved. We hope you have a fantastic and relaxing time during your break. Pack your bags and enjoy your well-deserved leave! 🌴✨`
                : `Thank you for submitting your leave request. After careful review of current operational needs and team schedules, we are unable to approve this request at this time. Please connect with your manager to discuss alternative dates. We appreciate your understanding! 🤝`;

            const emailHtml = `
            <div style="font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #f1f5f9; padding: 40px 20px; margin: 0;">
                <div style="max-width: 560px; margin: 0 auto; background-color: #ffffff; border-radius: 16px; overflow: hidden; box-shadow: 0 10px 25px -5px rgba(0, 0, 0, 0.05); border: 1px solid #e2e8f0;">
                    
                    <div style="background: ${headerGradient}; padding: 35px 20px; text-align: center;">
                        <div style="margin: 0 auto 16px auto; width: 56px; height: 56px; background: #ffffff; border-radius: 14px; text-align: center; box-shadow: 0 4px 15px rgba(0,0,0,0.15);">
                            <table role="presentation" width="100%" height="100%" cellpadding="0" cellspacing="0" border="0" style="height: 56px; width: 56px;">
                                <tr>
                                    <td align="center" valign="middle" style="font-family: 'Arial Black', Helvetica, Arial, sans-serif; font-size: 26px; font-weight: 900; color: ${logoColor}; padding-top: 2px;">
                                        G<span style="color: ${logoDotColor};">.</span>
                                    </td>
                                </tr>
                            </table>
                        </div>
                        <h1 style="color: #ffffff; margin: 0; font-size: 22px; font-weight: 800; letter-spacing: -0.5px;">
                            ${titleText}
                        </h1>
                    </div>
                    
                    <div style="padding: 32px 24px;">
                        <h2 style="font-size: 18px; color: #0f172a; font-weight: 700; margin: 0 0 12px 0;">Hi ${user.full_name},</h2>
                        <p style="color: #475569; font-size: 14px; line-height: 1.6; margin-bottom: 24px;">
                            ${introMsg}
                        </p>
                        
                        <div style="background-color: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 20px; margin: 0 auto 20px auto; max-width: 320px;">
                            <div style="text-align: center; border-bottom: 1px dashed #cbd5e1; padding-bottom: 10px; margin-bottom: 10px;">
                                <h3 style="margin: 0 0 6px 0; font-size: 10px; color: #64748b; font-weight: 700; text-transform: uppercase; letter-spacing: 1px;">Leave Summary</h3>
                                <span style="background-color: ${badgeBg}; color: ${badgeText}; padding: 3px 10px; border-radius: 20px; font-size: 10px; font-weight: 800; text-transform: uppercase; display: inline-block;">${status}</span>
                            </div>
                            
                            <table style="width: 100%; border-collapse: collapse; table-layout: fixed;">
                                <tr>
                                    <td style="padding: 5px 0; color: #64748b; font-size: 11px; font-weight: 600; width: 30%; text-align: right; padding-right: 12px;">From</td>
                                    <td style="padding: 5px 0; color: #0f172a; font-size: 12px; font-weight: 700; width: 70%; word-break: break-word;">${new Date(leaveRecord.start_date).toLocaleDateString('en-GB', { day: 'numeric', month: 'long', year: 'numeric' })}</td>
                                </tr>
                                <tr>
                                    <td style="padding: 5px 0; color: #64748b; font-size: 11px; font-weight: 600; text-align: right; padding-right: 12px;">To</td>
                                    <td style="padding: 5px 0; color: #0f172a; font-size: 12px; font-weight: 700; word-break: break-word;">${new Date(leaveRecord.end_date).toLocaleDateString('en-GB', { day: 'numeric', month: 'long', year: 'numeric' })}</td>
                                </tr>
                                <tr>
                                    <td style="padding: 5px 0; color: #64748b; font-size: 11px; font-weight: 600; vertical-align: top; text-align: right; padding-right: 12px;">Reason</td>
                                    <td style="padding: 5px 0; color: #475569; font-size: 12px; font-style: italic; word-break: break-word;">"${leaveRecord.reason || 'Not specified'}"</td>
                                </tr>
                            </table>
                        </div>
                    </div>
                    
                    <div style="background-color: #f8fafc; padding: 20px; text-align: center; border-top: 1px solid #f1f5f9;">
                        <p style="color: #94a3b8; font-size: 11px; margin: 0; line-height: 1.5;">
                            This is an automated notification from your GeoPoint HR System.<br>Please do not reply directly to this email.
                        </p>
                    </div>
                </div>
            </div>
            `;

            // Background mein email bhej do
            transporter.sendMail({
                from: '"GeoPoint HR (No-Reply)" <' + process.env.EMAIL_USER + '>', 
                to: user.email.trim(),
                subject: `GeoPoint: Leave Request ${status}`,
                html: emailHtml
            }).catch(e => console.error("Failed to send leave status email:", e.message));
        }

        res.json(leaveRecord);
    } catch (err) { 
        res.status(500).json({ error: err.message }); 
    }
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

// 🚀 Admin Creates a Broadcast
app.post('/api/admin/broadcast', async (req, res) => {
    try {
        const { message } = req.body;
        if (!message) return res.status(400).json({ error: 'Message cannot be empty' });
        await db.query('INSERT INTO announcements (message) VALUES ($1)', [message]);
        res.status(201).json({ message: 'Broadcast sent successfully!' });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

// --- FRONTEND ROUTES ---
app.get('/dashboard', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'employees.html')); });
app.get('/attendance', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'attendance.html')); });
app.get('/leaves', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'leaves.html')); });
app.get('/employees', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'employees.html')); });
app.get('/admin_login.html', (req, res) => { res.sendFile(path.join(__dirname, 'public', 'admin_login.html')); });
app.get('/', (req, res) => { res.redirect('/admin_login.html'); });

process.on('uncaughtException', (err) => { console.error('🔥 CRITICAL UNCAUGHT ERROR:', err); });

app.listen(port, '0.0.0.0', () => {
  console.log(`✅ Server is successfully running! Accessible on http://0.0.0.0:${port}`);
});