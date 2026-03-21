const express = require('express');
const cors = require('cors');
const path = require('path');
const db = require('./db');
const app = express();
const port = 3000;

// --- MIDDLEWARE ---
app.use(cors());
app.use(express.json());
// Serve static files (css, js, images) from the public folder
app.use(express.static(path.join(__dirname, 'public')));


// --- HELPER FUNCTIONS ---
function getDistance(lat1, lon1, lat2, lon2) {
  const R = 6371e3; // Earth's radius in metres
  const φ1 = lat1 * Math.PI/180;
  const φ2 = lat2 * Math.PI/180;
  const Δφ = (lat2-lat1) * Math.PI/180;
  const Δλ = (lon2-lon1) * Math.PI/180;

  const a = Math.sin(Δφ/2) * Math.sin(Δφ/2) +
            Math.cos(φ1) * Math.cos(φ2) *
            Math.sin(Δλ/2) * Math.sin(Δλ/2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
  return R * c; // in metres
}

function formatDistance(distanceInMeters) {
    if (distanceInMeters > 999) {
        const distanceInKm = (distanceInMeters / 1000).toFixed(2);
        return `${distanceInKm} km`;
    }
    return `${Math.round(distanceInMeters)} meters`;
}

// --- API ROUTES ---

app.post('/api/login', async (req, res) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) {
        return res.status(400).json({ error: 'Email and password are required.' });
    }
    const userResult = await db.query('SELECT * FROM users WHERE email = $1', [email]);
    if (userResult.rows.length === 0) {
        return res.status(404).json({ error: 'User not found' });
    }
    const user = userResult.rows[0];
    if (user.password !== password) {
        return res.status(401).json({ error: 'Invalid credentials' });
    }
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

app.post('/api/clock-in', async (req, res) => {
  try {
    const { userId, latitude, longitude } = req.body;
    const geofenceResult = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
    if (geofenceResult.rows.length === 0) return res.status(500).json({ error: 'Office location not configured.' });
    
    const office = geofenceResult.rows[0];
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

    if (lastAttendanceResult.rows.length > 0) {
        return res.status(409).json({ error: 'You are already clocked in.' });
    }

    const newAttendance = await db.query(
      'INSERT INTO attendance (user_id, clock_in_latitude, clock_in_longitude, status) VALUES ($1, $2, $3, $4) RETURNING *',
      [userId, latitude, longitude, 'Checked In']
    );

    res.status(201).json({
      message: 'Clock-in successful!',
      attendance: newAttendance.rows[0],
    });
  } catch (err) {
    console.error('ERROR IN /api/clock-in:', err);
    res.status(500).send('Server error');
  }
});

app.post('/api/clock-out', async (req, res) => {
  try {
    const { userId, latitude, longitude } = req.body;
    const geofenceResult = await db.query('SELECT * FROM geofence WHERE geofence_id = 1');
    if (geofenceResult.rows.length === 0) return res.status(500).json({ error: 'Office location not configured.' });
    
    const office = geofenceResult.rows[0];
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

    if (lastAttendanceResult.rows.length === 0) return res.status(404).json({ error: 'No active clock-in found.' });
    
    const attendanceRecord = lastAttendanceResult.rows[0];
    const updatedAttendance = await db.query(
      'UPDATE attendance SET clock_out_time = NOW(), clock_out_latitude = $1, clock_out_longitude = $2, status = $3 WHERE attendance_id = $4 RETURNING *',
      [latitude, longitude, 'Checked Out', attendanceRecord.attendance_id]
    );

    res.status(200).json({
      message: 'Clock-out successful!',
      attendance: updatedAttendance.rows[0],
    });
  } catch (err) {
    console.error('ERROR IN /api/clock-out:', err);
    res.status(500).send('Server error');
  }
});

app.get('/api/status/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const result = await db.query('SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1', [userId]);
        res.json({ status: result.rows.length > 0 ? 'Checked In' : 'Checked Out' });
    } catch (err) {
        console.error('ERROR IN /api/status:', err);
        res.status(500).send('Server error');
    }
});

app.get('/api/attendance/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const result = await db.query('SELECT * FROM attendance WHERE user_id = $1 ORDER BY clock_in_time DESC', [userId]);
        res.json(result.rows);
    } catch (err) {
        console.error('ERROR IN /api/attendance/:userId:', err);
        res.status(500).send('Server error');
    }
});

app.post('/api/leaves', async (req, res) => {
    try {
        const { userId, startDate, endDate, reason } = req.body;
        if (!userId || !startDate || !endDate || !reason) return res.status(400).json({ error: 'All fields are required.' });
        
        const newLeave = await db.query(
            'INSERT INTO leaves (user_id, start_date, end_date, reason) VALUES ($1, $2, $3, $4) RETURNING *',
            [userId, startDate, endDate, reason]
        );
        res.status(201).json(newLeave.rows[0]);
    } catch (err) {
        console.error('ERROR IN POST /api/leaves:', err);
        res.status(500).send('Server error');
    }
});

app.get('/api/leaves/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const result = await db.query('SELECT * FROM leaves WHERE user_id = $1 ORDER BY start_date DESC', [userId]);
        res.json(result.rows);
    } catch (err) {
        console.error('ERROR IN GET /api/leaves/:userId:', err);
        res.status(500).send('Server error');
    }
});

// --- ADMIN ROUTES ---
app.post('/api/admin/login', (req, res) => {
    const { username, password } = req.body;
    if (username === 'admin' && password === 'admin123') {
        res.json({ message: 'Admin login successful', token: 'fake-admin-token' });
    } else {
        res.status(401).json({ error: 'Invalid admin credentials' });
    }
});

app.get('/api/admin/users', async (req, res) => {
    try {
        const result = await db.query('SELECT user_id, full_name, email, created_at FROM users ORDER BY user_id ASC');
        res.json(result.rows);
    } catch (err) {
        console.error('ERROR IN /api/admin/users:', err);
        res.status(500).send('Server error');
    }
});

app.post('/api/admin/users', async (req, res) => {
    try {
        const { fullName, email, password } = req.body; 
        if (!fullName || !email || !password) {
            return res.status(400).json({ error: 'Full name, email, and password are required.' });
        }

        if (password.length < 6) {
           return res.status(400).json({ error: 'Password must be at least 6 characters.' });
        }

        const newUser = await db.query(
            'INSERT INTO users (full_name, email, password) VALUES ($1, $2, $3) RETURNING user_id, full_name, email',
            [fullName, email, password] 
        );
        
        res.status(201).json(newUser.rows[0]);
    } catch (err) {
        if (err.code === '23505') { 
            return res.status(409).json({ error: 'An employee with this email already exists in the database.' });
        }
        console.error('ERROR IN POST /api/admin/users:', err);
        res.status(500).send('Server error');
    }
});

app.put('/api/admin/users/:userId', async (req, res) => {
    try {
        const { userId } = req.params;
        const { fullName, email } = req.body;
        if (!fullName || !email) return res.status(400).json({ error: 'Full name and email are required.' });
        
        const updatedUser = await db.query(
            'UPDATE users SET full_name = $1, email = $2 WHERE user_id = $3 RETURNING user_id, full_name, email',
            [fullName, email, userId]
        );

        if (updatedUser.rows.length === 0) return res.status(404).json({ error: 'User not found.' });
        res.json(updatedUser.rows[0]);
    } catch (err) {
        if (err.code === '23505') {
            return res.status(409).json({ error: 'An employee with this email already exists.' });
        }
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
            SELECT 
                a.attendance_id, 
                u.full_name, 
                a.clock_in_time, 
                a.clock_out_time,
                a.status
            FROM attendance a 
            JOIN users u ON a.user_id = u.user_id 
            ORDER BY a.clock_in_time DESC
        `);
        res.json(result.rows);
    } catch (err) {
        console.error('ERROR IN /api/admin/attendance:', err);
        res.status(500).send('Server error');
    }
});

app.post('/api/admin/manual-attendance', async (req, res) => {
    const { 
        employeeName, 
        employeeEmail, 
        date, 
        time, 
        type, 
        reason 
    } = req.body;

    if (!employeeName || !employeeEmail || !date || !time || !type || !reason) {
        return res.status(400).json({ error: 'All fields are required.' });
    }

    const clockEventTime = new Date(`${date}T${time}`);

    try {
        const userResult = await db.query('SELECT user_id, full_name FROM users WHERE email = $1', [employeeEmail]);
        
        if (userResult.rows.length === 0) {
            return res.status(404).json({ error: 'Employee with that email not found.' });
        }
        
        const user = userResult.rows[0];
        const userId = user.user_id;
        const dbEmployeeName = user.full_name;

        if (dbEmployeeName.toLowerCase() !== employeeName.trim().toLowerCase()) {
            return res.status(400).json({ error: `The name '${employeeName}' does not match the email provided. The correct name is '${dbEmployeeName}'.` });
        }

        const lastAttendanceResult = await db.query(
          'SELECT * FROM attendance WHERE user_id = $1 AND clock_out_time IS NULL ORDER BY clock_in_time DESC LIMIT 1',
          [userId]
        );

        let newAttendanceRecord;
        
        if (type === 'Check-in') {
            if (lastAttendanceResult.rows.length > 0) {
                return res.status(409).json({ error: `${employeeName} is already clocked in.` });
            }
            const insertQuery = `
                INSERT INTO attendance (user_id, clock_in_time, status, reason) 
                VALUES ($1, $2, $3, $4)
                RETURNING *; 
            `;
            const result = await db.query(insertQuery, [
                userId,
                clockEventTime,
                'Checked In',
                `Manual Entry: ${reason}`
            ]);
            newAttendanceRecord = result.rows[0];
        } else { 
            if (lastAttendanceResult.rows.length === 0) {
                return res.status(404).json({ error: `No active clock-in found for ${employeeName} to clock-out.` });
            }
            
            const attendanceRecord = lastAttendanceResult.rows[0];
            const result = await db.query(
              'UPDATE attendance SET clock_out_time = $1, status = $2, reason = $3 WHERE attendance_id = $4 RETURNING *',
              [clockEventTime, 'Checked Out', `Manual Entry: ${reason}`, attendanceRecord.attendance_id]
            );
            newAttendanceRecord = result.rows[0];
        }

        console.log('Successfully added manual attendance for:', employeeName);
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
        res.json(result.rows);
    } catch (err) {
        console.error('ERROR IN GET /api/admin/leaves:', err);
        res.status(500).send('Server error');
    }
});

app.put('/api/admin/leaves/:leaveId', async (req, res) => {
    try {
        const { leaveId } = req.params;
        const { status } = req.body;
        if (!status || !['Approved', 'Rejected'].includes(status)) return res.status(400).json({ error: 'Invalid status provided.' });
        
        const updatedLeave = await db.query(
            'UPDATE leaves SET status = $1 WHERE leave_id = $2 RETURNING *',
            [status, leaveId]
        );
        if (updatedLeave.rows.length === 0) return res.status(404).json({ error: 'Leave request not found.' });
        res.json(updatedLeave.rows[0]);
    } catch (err) {
        console.error('ERROR IN PUT /api/admin/leaves/:leaveId:', err);
        res.status(500).send('Server error');
    }
});

// --- ★★★ FRONTEND PAGE ROUTES ★★★ ---

app.get('/dashboard', (req, res) => {
    res.sendFile(path.join(__dirname, 'public', 'employees.html'));
});

app.get('/attendance', (req, res) => {
    res.sendFile(path.join(__dirname, 'public', 'attendance.html'));
});

app.get('/leaves', (req, res) => {
    res.sendFile(path.join(__dirname, 'public', 'leaves.html'));
});

app.get('/', (req, res) => {
    res.redirect('/dashboard');
});


// --- START SERVER ---
app.listen(port, '0.0.0.0', () => {
  console.log(`✅ Server is successfully running!`);
  console.log(`🌐 Accessible on local network at: http://0.0.0.0:${port}`);
  console.log(`📱 App should connect to this API on Port ${port}`);
});