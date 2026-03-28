<div align="center">

📍 GeoPoint

Enterprise-Grade Geofencing Attendance & HR Management System

<p align="center">
<img src="https://www.google.com/search?q=https://img.shields.io/badge/Node.js-339933%3Fstyle%3Dfor-the-badge%26logo%3Dnodedotjs%26logoColor%3Dwhite" alt="Node.js" />
<img src="https://www.google.com/search?q=https://img.shields.io/badge/Express.js-000000%3Fstyle%3Dfor-the-badge%26logo%3Dexpress%26logoColor%3Dwhite" alt="Express.js" />
<img src="https://www.google.com/search?q=https://img.shields.io/badge/PostgreSQL-316192%3Fstyle%3Dfor-the-badge%26logo%3Dpostgresql%26logoColor%3Dwhite" alt="PostgreSQL" />
<img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
<img src="https://www.google.com/search?q=https://img.shields.io/badge/Tailwind_CSS-38B2AC%3Fstyle%3Dfor-the-badge%26logo%3Dtailwind-css%26logoColor%3Dwhite" alt="Tailwind" />
</p>

<p align="center">
A highly secure, robust, and location-based attendance tracking ecosystem designed to eliminate buddy-punching, streamline HR operations, and enforce strict workplace compliance through cutting-edge anti-proxy device binding and geofencing technology.
</p>

</div>

📖 About The Project

GeoPoint is a comprehensive two-part system (Web Admin Dashboard + Employee Mobile App) that solves traditional attendance tracking problems. By utilizing Hardware Fingerprinting and GPS Geofencing, it ensures that employees can only mark their attendance when they are physically present at the office location, using their officially registered smartphone.

✨ Deep Dive into Key Features

🛡️ Enterprise Security & Anti-Proxy Mechanisms

Device Binding (Anti-Proxy Lock): Upon the first successful login, the system permanently binds the employee's account to their unique smartphone hardware ID (device_id). Attempting to log in from a colleague's phone triggers an immediate security block, entirely eliminating proxy attendance.

Geofenced Check-ins: Utilizes the geolocator package in Flutter and the mathematical Haversine formula on the backend. Employees can only clock in if their GPS coordinates fall within the strictly permitted office radius.

Strict Operating Hours Lock: The mobile app automatically restricts check-ins outside of designated office hours (e.g., 9:00 AM - 6:00 PM), displaying a beautiful, customized lock-screen UI.

Smart Database Auto-Healing: The backend executes self-repairing SQL queries on boot, ensuring all necessary tables and columns exist without needing complex ORM migration setups.

💻 Powerful Admin Portal (Web Dashboard)

Real-Time Analytics: Interactive UI with 7-day attendance trends and live leave request status visualization using Chart.js.

Employee Lifecycle Management: Complete CRUD operations for employee profiles, including secure storage of KYC details (Aadhaar/PAN).

Remote Device Unlocking: If an employee loses their phone or upgrades to a new one, Admins can remotely reset and unlock their bound device with a single click.

Manual Attendance Overrides: Ability for HR to inject manual check-in/check-out logs for exceptions.

1-Click CSV Export: Instantly generate and download comprehensive attendance reports.

📧 Automated Premium Communications

Smart Welcome Emails: The system automatically dispatches highly styled, responsive HTML emails to new employees. It contains temporary credentials and a Direct 1-Click Download Link for the Android APK.

Secure OTP Password Reset: Forgot password workflows feature 4-digit OTP-based secure recovery with automated server-side expiry handling.

🛠️ Tech Stack Architecture

Backend (RESTful API)

Runtime: Node.js

Framework: Express.js

Database: PostgreSQL (Raw parameterized SQL queries for maximum efficiency)

Mail Service: Nodemailer (with custom HTML templating)

Security: bcrypt (Smart-fallback enabled for password hashing)

Web Frontend (Admin Panel)

Architecture: Server-served static HTML/JS (Vanilla JavaScript)

Styling: Tailwind CSS (via CDN for rapid deployment, fully Dark Mode responsive)

Charts: Chart.js

Mobile Application (Employee App)

Framework: Flutter & Dart

Location Services: geolocator & permission_handler

Hardware Identification: device_info_plus

UI Components: table_calendar, fl_chart, shimmer

🚀 Getting Started

Follow these steps to set up the GeoPoint environment locally.

Prerequisites

Node.js (v16+)

PostgreSQL (Local instance or Cloud DB like Supabase/Neon)

Flutter SDK (To build the mobile application)

A Google Account with an App Password generated (for sending emails)

1. Database Setup

Create a new PostgreSQL database named geopoint.

Connect the backend, and the Auto-Healer will automatically generate the required tables (users, attendance, leaves, geofence, admin_users) on the first run.

2. Backend Setup

# Clone the repository
git clone [https://github.com/yourusername/GeoPoint.git](https://github.com/yourusername/GeoPoint.git)

# Navigate to the backend directory
cd GeoPoint/backend

# Install dependencies
npm install express cors pg nodemailer dotenv bcrypt

# Create a .env file
echo "EMAIL_USER=your_email@gmail.com" > .env
echo "EMAIL_PASS=your_google_app_password" >> .env
echo "APK_URL=[https://drive.google.com/uc?export=download&id=YOUR_FILE_ID](https://drive.google.com/uc?export=download&id=YOUR_FILE_ID)" >> .env

# Start the server
node server.js


You will see terminal logs confirming the Database schema auto-healing and the default admin creation (admin / admin123).

3. Mobile App Setup

# Navigate to the flutter app directory
cd GeoPoint/mobile_app

# Install flutter dependencies
flutter pub get

# Change the serverBaseUrl in lib/main.dart to your local IP or Ngrok URL
# Example: String serverBaseUrl = "[http://192.168.1.100:3000](http://192.168.1.100:3000)";

# Run the app on an emulator or physical device
flutter run


🔑 Environment Variables

To run this project, you will need to add the following environment variables to your .env file in the backend directory:

Variable Name

Description

Example

EMAIL_USER

Gmail address used for sending system emails.

hr@yourcompany.com

EMAIL_PASS

16-character Google App Password.

abcd efgh ijkl mnop

APK_URL

Direct download link for the compiled Android App.

https://drive.google.com/...

📸 System Screenshots

(Replace these with actual links to your screenshots once hosted)

Admin Dashboard Overview

Anti-Proxy Device Lock Alert

Premium HTML Email Delivery

<img src="path/to/dashboard.png" width="300" />

<img src="path/to/device-lock.png" width="300" />

<img src="path/to/email.png" width="300" />

🔒 Legal & Security Notice

This project enforces hardware-level identification and precise GPS location tracking. Ensure that your organization has the necessary legal consent and employee privacy policies in place before deploying GeoPoint in a production environment.

<div align="center">
<b>Built with ❤️ by [Your Name/Handle]</b>
</div>
