📍 GeoPoint: Employee Attendance Management System

GeoPoint is a comprehensive, location-aware employee attendance tracking system. It enforces geofencing rules using the Haversine formula to ensure employees can only mark their attendance when physically present at the designated workplace.

The system consists of a Flutter-based mobile application for employees, a vanilla JavaScript web dashboard for administrators, and a robust Node.js/PostgreSQL backend API.

🏗️ System Architecture & Technology Stack

1. Mobile Application (Employee Side)

Framework: Flutter (v3.x)

Language: Dart

Location Services: geolocator package (GPS tracking & Geofencing)

Networking: http package (REST API communication)

Authentication: Firebase Auth (Email/Password & Identity management)

Permissions: permission_handler

2. Web Dashboard (Admin Side)

Architecture: Single Page Application (SPA) logic

Languages: HTML5, JavaScript (Vanilla ES6+)

Styling: Tailwind CSS (Utility-first framework)

Icons: Lucide-React / SVG

API Integration: Fetch API

3. Backend (The API)

Runtime: Node.js

Framework: Express.js

Database Driver: pg (node-postgres)

Middleware: cors (Security), body-parser (JSON handling), dotenv (Config)

Identity Verification: Firebase Admin SDK

4. Database (Storage)

Engine: PostgreSQL

Model: Relational Database

Key Concepts: Primary/Foreign Keys, Haversine Formula (for Geofencing logic), ACID Compliance

5. Tools & Dev-Ops

IDE: Visual Studio Code

Database GUI: pgAdmin 4

Testing: Postman

Deployment: Local Area Network (LAN) IP Hosting

Debugging: ADB (Android Debug Bridge)

✨ Core Features

Geofenced Punch-In/Out: Utilizes GPS coordinates and the Haversine formula to verify employee proximity to the office location before allowing attendance marking.

Secure Authentication: Firebase integration ensures secure login and identity verification across both mobile and web platforms.

Real-Time Admin Dashboard: A fast, SPA-based dashboard for HR/Admins to monitor employee presence, view location logs, and manage organizational data.

Relational Integrity: Highly structured PostgreSQL database ensuring ACID compliance for critical attendance and payroll-related data.

🚀 Getting Started (Local Development)

To run GeoPoint locally on your LAN, follow these steps:

Prerequisites

Flutter SDK (v3.x)

Node.js

PostgreSQL & pgAdmin 4

A Firebase Project (with Auth enabled and Admin SDK credentials)

Android Device or Emulator (with ADB configured)

1. Database Setup

Open pgAdmin 4 and create a new database named geopoint_db.

Execute your SQL schema scripts to create the necessary tables (Employees, AttendanceLogs, etc.) and establish Primary/Foreign key relationships.

2. Backend Setup

Navigate to the backend directory:

cd backend


Install dependencies:

npm install


Create a .env file and configure your variables (use your machine's LAN IP instead of localhost for mobile app access):

PORT=3000
DB_HOST=localhost
DB_USER=your_postgres_user
DB_PASS=your_postgres_password
DB_NAME=geopoint_db
FIREBASE_SERVICE_ACCOUNT=path/to/your/firebase-adminsdk.json


Start the Node.js API:

npm run dev


3. Admin Dashboard Setup

Navigate to the admin web directory:

cd admin-dashboard


Since it uses Vanilla JS and HTML5, you can serve it using any simple HTTP server. For example, using VS Code's "Live Server" extension, or via Node:

npx serve .


4. Mobile App Setup

Navigate to the Flutter app directory:

cd geopoint-mobile


Install Dart packages:

flutter pub get


Update the API base URL in your Dart code (e.g., in a constants.dart file) to point to your backend's LAN IP address (e.g., http://192.168.1.x:3000/api).

Connect your Android device (ensure ADB is running) and build the app:

flutter run


Developed as a modern, location-verified solution for employee attendance management.