<?php
// KVM Workforce Tracker - Hostinger Native PHP REST API
// Zero Node.js required - runs on Apache / LiteSpeed natively
date_default_timezone_set('Asia/Kolkata');

header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, POST, OPTIONS, PUT, DELETE");
header("Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With, X-Hrms-Role");
header("Content-Type: application/json; charset=UTF-8");

// Handle CORS Preflight OPTIONS
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit();
}

require_once __DIR__ . '/config.php';

function setMysqlIstTimezone($pdoConn)
{
    try {
        $pdoConn->exec("SET time_zone = '+05:30'");
    } catch (Exception $e) {
        // Ignore if database user restricts session timezone
    }
}

$pdo = getDbConnection();
setMysqlIstTimezone($pdo);

// Auto-migrate schema columns on the fly so manual SQL imports are never required
function autoMigrateColumns($pdo)
{
    try {
        $cols = [
            'stations' => [
                'checkin_latitude' => 'DECIMAL(10, 8) DEFAULT NULL',
                'checkin_longitude' => 'DECIMAL(11, 8) DEFAULT NULL',
                'checkin_address' => 'TEXT DEFAULT NULL',
                'address' => 'TEXT DEFAULT NULL',
                'bin_capacity' => 'INT DEFAULT 500',
                'zone' => "VARCHAR(30) DEFAULT 'North'",
                'today_bottles_damaged' => 'INT DEFAULT 0',
                'today_bottles_dispatched' => 'INT DEFAULT 0',
                'today_crates_dispatched' => 'INT DEFAULT 0',
                'missed_checkout' => 'BOOLEAN DEFAULT FALSE',
                'last_checkin_at' => 'VARCHAR(60) DEFAULT NULL',
                'last_gps_at' => 'VARCHAR(60) DEFAULT NULL',
            ],
            'employees' => [
                'assigned_zone' => "VARCHAR(30) DEFAULT 'North'",
                'missed_checkout_warning' => 'BOOLEAN DEFAULT FALSE',
                'last_missed_checkout_at' => 'VARCHAR(60) DEFAULT NULL',
            ],
            'login_attendance' => [
                'station_name' => "VARCHAR(150) DEFAULT ''",
            ],
            'stations' => [
                'state_name' => "VARCHAR(80) DEFAULT 'Tamil Nadu'",
                'district_name' => "VARCHAR(80) DEFAULT 'Tiruvannamalai'",
                'geofence_radius_m' => 'INT DEFAULT 500',
                'station_latitude' => 'DECIMAL(10, 7) DEFAULT NULL',
                'station_longitude' => 'DECIMAL(11, 7) DEFAULT NULL',
            ],
            'duty_logs' => [
                'selfie_data' => 'LONGTEXT DEFAULT NULL',
                'geofence_distance_m' => 'INT DEFAULT NULL',
            ],
        ];
        foreach ($cols as $tbl => $colList) {
            $existing = [];
            $q = $pdo->query("SHOW COLUMNS FROM `$tbl`");
            if ($q) {
                while ($row = $q->fetch()) {
                    $existing[] = strtolower($row['Field']);
                }
            }
            foreach ($colList as $col => $def) {
                if (!in_array(strtolower($col), $existing)) {
                    $pdo->exec("ALTER TABLE `$tbl` ADD COLUMN `$col` $def");
                }
            }
        }
        $pdo->exec("CREATE TABLE IF NOT EXISTS login_attendance (
            id INT AUTO_INCREMENT PRIMARY KEY,
            employee_id VARCHAR(50) NOT NULL,
            full_name VARCHAR(150) NOT NULL,
            role VARCHAR(50) NOT NULL,
            zone VARCHAR(30) DEFAULT 'ALL',
            login_time VARCHAR(60) NOT NULL,
            login_date DATE NOT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $pdo->exec("CREATE TABLE IF NOT EXISTS leave_requests (
            id INT AUTO_INCREMENT PRIMARY KEY,
            leave_id VARCHAR(50) UNIQUE NOT NULL,
            employee_id VARCHAR(50) NOT NULL,
            employee_name VARCHAR(150) NOT NULL,
            role VARCHAR(30) DEFAULT 'employee',
            zone VARCHAR(30) DEFAULT 'North',
            station_id VARCHAR(50) DEFAULT '',
            station_name VARCHAR(150) DEFAULT '',
            leave_type VARCHAR(50) NOT NULL,
            start_date DATE NOT NULL,
            end_date DATE NOT NULL,
            total_days DECIMAL(4, 1) DEFAULT 1.0,
            reason TEXT,
            status VARCHAR(20) DEFAULT 'PENDING',
            reviewed_by_id VARCHAR(50) DEFAULT '',
            reviewed_by_name VARCHAR(150) DEFAULT '',
            review_note TEXT,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $pdo->exec("CREATE TABLE IF NOT EXISTS activity_notifications (
            id INT AUTO_INCREMENT PRIMARY KEY,
            notif_id VARCHAR(60) UNIQUE NOT NULL,
            actor_id VARCHAR(50) NOT NULL,
            actor_name VARCHAR(150) NOT NULL,
            actor_role VARCHAR(30) DEFAULT 'employee',
            zone VARCHAR(30) DEFAULT 'ALL',
            station_id VARCHAR(50) DEFAULT '',
            station_name VARCHAR(150) DEFAULT '',
            category VARCHAR(40) NOT NULL,
            title VARCHAR(180) NOT NULL,
            message TEXT NOT NULL,
            severity VARCHAR(20) DEFAULT 'INFO',
            latitude DECIMAL(10, 7) DEFAULT NULL,
            longitude DECIMAL(11, 7) DEFAULT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $pdo->exec("CREATE TABLE IF NOT EXISTS operator_location_logs (
            id INT AUTO_INCREMENT PRIMARY KEY,
            employee_id VARCHAR(50) NOT NULL,
            employee_name VARCHAR(150) NOT NULL,
            station_id VARCHAR(50) NOT NULL,
            zone VARCHAR(30) DEFAULT 'North',
            latitude DECIMAL(10, 7) NOT NULL,
            longitude DECIMAL(11, 7) NOT NULL,
            event_type VARCHAR(40) DEFAULT 'PING',
            logged_time VARCHAR(60) NOT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $pdo->exec("CREATE TABLE IF NOT EXISTS customer_feedbacks (
            id INT AUTO_INCREMENT PRIMARY KEY,
            feedback_id VARCHAR(60) UNIQUE NOT NULL,
            station_id VARCHAR(50) NOT NULL,
            station_name VARCHAR(150) DEFAULT '',
            machine_code VARCHAR(50) DEFAULT '',
            zone VARCHAR(30) DEFAULT 'North',
            employee_id VARCHAR(50) NOT NULL,
            employee_name VARCHAR(150) NOT NULL,
            feedback_type VARCHAR(30) DEFAULT 'COMPLAINT',
            category VARCHAR(80) NOT NULL,
            severity VARCHAR(20) DEFAULT 'MEDIUM',
            customer_name VARCHAR(120) DEFAULT '',
            customer_mobile VARCHAR(30) DEFAULT '',
            notes TEXT NOT NULL,
            status VARCHAR(20) DEFAULT 'OPEN',
            resolved_by VARCHAR(150) DEFAULT '',
            resolution_note TEXT,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $pdo->exec("CREATE TABLE IF NOT EXISTS hubs (
            id INT AUTO_INCREMENT PRIMARY KEY,
            hub_id VARCHAR(50) UNIQUE NOT NULL,
            hub_name VARCHAR(80) UNIQUE NOT NULL,
            state_name VARCHAR(80) DEFAULT 'Tamil Nadu',
            district_name VARCHAR(80) DEFAULT 'Tiruvannamalai',
            description VARCHAR(255) DEFAULT '',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $pdo->exec("CREATE TABLE IF NOT EXISTS holidays (
            id INT AUTO_INCREMENT PRIMARY KEY,
            holiday_date DATE UNIQUE NOT NULL,
            title VARCHAR(150) NOT NULL,
            state_name VARCHAR(80) DEFAULT 'ALL',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $pdo->exec("CREATE TABLE IF NOT EXISTS attendance_corrections (
            id INT AUTO_INCREMENT PRIMARY KEY,
            correction_id VARCHAR(60) UNIQUE NOT NULL,
            shift_date DATE NOT NULL,
            employee_id VARCHAR(50) NOT NULL,
            employee_name VARCHAR(150) DEFAULT '',
            station_id VARCHAR(50) DEFAULT '',
            original_status VARCHAR(40) DEFAULT '',
            new_status VARCHAR(40) NOT NULL,
            corrected_checkin VARCHAR(40) DEFAULT NULL,
            corrected_checkout VARCHAR(40) DEFAULT NULL,
            reason TEXT NOT NULL,
            corrected_by_id VARCHAR(50) DEFAULT '',
            corrected_by_name VARCHAR(150) DEFAULT '',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $hubCnt = (int) $pdo->query("SELECT COUNT(*) FROM hubs")->fetchColumn();
        if ($hubCnt === 0) {
            $seedHubs = [];
            try {
                foreach ($pdo->query("SELECT DISTINCT zone FROM stations WHERE zone IS NOT NULL AND zone != ''") as $zr) {
                    $seedHubs[$zr['zone']] = true;
                }
                foreach ($pdo->query("SELECT DISTINCT assigned_zone FROM employees WHERE role = 'supervisor' AND assigned_zone IS NOT NULL AND assigned_zone != '' AND UPPER(assigned_zone) != 'ALL'") as $er) {
                    $seedHubs[$er['assigned_zone']] = true;
                }
            } catch (Exception $e) {}
            if (empty($seedHubs)) {
                foreach (['North', 'South', 'East', 'West'] as $d) {
                    $seedHubs[$d] = true;
                }
            }
            $hIdx = 1;
            $insHub = $pdo->prepare("INSERT IGNORE INTO hubs (hub_id, hub_name, description) VALUES (?, ?, ?)");
            foreach (array_keys($seedHubs) as $hName) {
                $insHub->execute(["HUB-" . str_pad($hIdx++, 3, "0", STR_PAD_LEFT), $hName, "Operational Hub"]);
            }
        }
        try {
            $pdo->exec("ALTER TABLE stations MODIFY COLUMN zone VARCHAR(80) DEFAULT 'North'");
            $pdo->exec("ALTER TABLE employees MODIFY COLUMN assigned_zone VARCHAR(255) DEFAULT 'North'");
            $pdo->exec("ALTER TABLE employees MODIFY COLUMN assigned_station_name VARCHAR(255) DEFAULT 'Unassigned'");
        } catch (Exception $e) {}
    } catch (Exception $e) {
        // Table may not exist yet before setup
    }
}
autoMigrateColumns($pdo);

function parseHubList($raw)
{
    $parts = array_filter(array_map('trim', explode(',', (string) $raw)), function ($v) {
        return $v !== '' && strtoupper($v) !== 'ALL';
    });
    return array_values(array_unique($parts));
}

function logActivityNotification($pdoConn, $actorId, $actorName, $actorRole, $zone, $stationId, $stationName, $category, $title, $message, $severity = 'INFO', $lat = null, $lng = null)
{
    try {
        $notifId = "NTF-" . time() . "-" . rand(100, 999);
        $stmt = $pdoConn->prepare("INSERT INTO activity_notifications (notif_id, actor_id, actor_name, actor_role, zone, station_id, station_name, category, title, message, severity, latitude, longitude) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)");
        $stmt->execute([$notifId, $actorId, $actorName, $actorRole, $zone ?: 'ALL', $stationId ?: '', $stationName ?: '', $category, $title, $message, $severity, $lat, $lng]);
    } catch (Exception $e) {
        // Non-blocking notification insert
    }
}

// Parse requested route
$uri = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
// Normalize trailing slash and remove script name if present
$scriptName = dirname($_SERVER['SCRIPT_NAME']);
if ($scriptName !== '/' && strpos($uri, $scriptName) === 0) {
    $uri = substr($uri, strlen($scriptName));
}
$uri = '/' . trim($uri, '/');
$method = $_SERVER['REQUEST_METHOD'];

// Helper to read JSON request body
function getJsonBody()
{
    $input = file_get_contents('php://input');
    return json_decode($input, true) ?: [];
}

function getCallerHrmsRole()
{
    return strtolower(trim($_SERVER['HTTP_X_HRMS_ROLE'] ?? 'admin'));
}

function generateSessionToken($empId, $role)
{
    $secret = defined('DB_PASS') ? DB_PASS : 'kvm_wfm_secret';
    $payload = base64_encode(json_encode(['sub' => $empId, 'role' => $role, 'iat' => time()]));
    $sig = hash_hmac('sha256', $payload, $secret);
    return "$payload.$sig";
}

// -------------------------------------------------------------
// ROUTES
// -------------------------------------------------------------

// 1. Root & Health Check
if ($uri === '' || $uri === '/' || $uri === '/api' || $uri === '/api/health') {
    echo json_encode([
        'status' => 'ONLINE',
        'service' => 'KVM Workforce Tracker API (Hostinger PHP)',
        'subdomain' => 'wfm-api.e2s2.in',
        'database' => DB_NAME,
        'timestamp' => date('c')
    ]);
    exit();
}

// 1B. One-Click Database Table Auto-Setup & Seeding
// GET /setup or /api/setup
if ($uri === '/setup' || $uri === '/api/setup') {
    try {
        $schemaSql = file_exists(__DIR__ . '/schema.sql') ? file_get_contents(__DIR__ . '/schema.sql') : '';
        if (empty($schemaSql)) {
            // Built-in SQL fallback if schema.sql was not uploaded
            $schemaSql = "
            CREATE TABLE IF NOT EXISTS employees (
                id INT AUTO_INCREMENT PRIMARY KEY,
                employee_id VARCHAR(50) UNIQUE NOT NULL,
                full_name VARCHAR(150) NOT NULL,
                mobile_number VARCHAR(30) NOT NULL,
                email VARCHAR(150),
                password VARCHAR(255) NOT NULL,
                is_temporary_password BOOLEAN DEFAULT TRUE,
                role VARCHAR(50) DEFAULT 'employee',
                assigned_station_id VARCHAR(50),
                assigned_station_name VARCHAR(150),
                onboarding_status VARCHAR(50) DEFAULT 'VERIFIED',
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            );
            CREATE TABLE IF NOT EXISTS stations (
                id INT AUTO_INCREMENT PRIMARY KEY,
                station_id VARCHAR(50) UNIQUE NOT NULL,
                station_name VARCHAR(150) NOT NULL,
                machine_code VARCHAR(50) UNIQUE NOT NULL,
                employee_name VARCHAR(150) DEFAULT 'Unassigned',
                employee_id VARCHAR(50) DEFAULT '',
                is_present BOOLEAN DEFAULT FALSE,
                check_in_time VARCHAR(100) NULL,
                today_bottles_received INT DEFAULT 0,
                today_bottles_packed INT DEFAULT 0,
                today_crates_packed INT DEFAULT 0,
                last_updated_time VARCHAR(100) DEFAULT 'Ready for Shift',
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            );
            CREATE TABLE IF NOT EXISTS duty_logs (
                id INT AUTO_INCREMENT PRIMARY KEY,
                log_id VARCHAR(50) UNIQUE NOT NULL,
                station_id VARCHAR(50) NOT NULL,
                machine_code VARCHAR(50) NOT NULL,
                employee_id VARCHAR(50),
                employee_name VARCHAR(150),
                entry_type VARCHAR(50) NOT NULL,
                bottle_count INT DEFAULT 0,
                crate_count INT DEFAULT 0,
                vendor_name VARCHAR(150) NULL,
                vehicle_or_driver VARCHAR(150) NULL,
                timestamp VARCHAR(100) NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            );
            CREATE TABLE IF NOT EXISTS cash_exchanges (
                id INT AUTO_INCREMENT PRIMARY KEY,
                exchange_id VARCHAR(50) UNIQUE NOT NULL,
                station_id VARCHAR(50) NOT NULL,
                machine_code VARCHAR(50) NOT NULL,
                employee_id VARCHAR(50),
                employee_name VARCHAR(150),
                cash_paid_to_customer DECIMAL(10, 2) NOT NULL,
                bottles_collected INT NOT NULL,
                is_deposited_into_machine BOOLEAN DEFAULT TRUE,
                is_digitally_reimbursed BOOLEAN DEFAULT FALSE,
                timestamp VARCHAR(100) NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            );
            CREATE TABLE IF NOT EXISTS truck_dispatches (
                id INT AUTO_INCREMENT PRIMARY KEY,
                loading_id VARCHAR(50) UNIQUE NOT NULL,
                station_id VARCHAR(50) NOT NULL,
                machine_code VARCHAR(50) NOT NULL,
                employee_id VARCHAR(50),
                employee_name VARCHAR(150),
                vendor_name VARCHAR(150) NOT NULL,
                packages_count INT NOT NULL,
                total_bottles_loaded INT NOT NULL,
                truck_vehicle_number VARCHAR(50) NOT NULL,
                driver_name VARCHAR(150) NOT NULL,
                driver_mobile VARCHAR(30) NOT NULL,
                status VARCHAR(50) DEFAULT 'GATE_EXIT_AUTHORIZED',
                timestamp VARCHAR(100) NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            );
            INSERT INTO employees (employee_id, full_name, mobile_number, email, password, is_temporary_password, role)
            VALUES ('ADMIN-01', 'System Administrator', '9999999999', 'admin@kvm.com', 'Password123', FALSE, 'admin')
            ON DUPLICATE KEY UPDATE full_name=VALUES(full_name);
            INSERT INTO stations (station_id, station_name, machine_code, employee_name, employee_id, is_present, today_bottles_received, today_bottles_packed, today_crates_packed, last_updated_time)
            VALUES
            ('STN-001', 'Arani Station Hub', 'MCH-ARN-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-002', 'Chengam Town Station', 'MCH-CGM-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-003', 'Chetpet Main Bus Stand', 'MCH-CPT-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-004', 'Cheyyar SIPCOT Point', 'MCH-CYR-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-005', 'Vannamkulam Junction Kiosk', 'MCH-VKL-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-006', 'Devikapuram Temple Road', 'MCH-DVK-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-007', 'Jamunamarathur Hills Depot', 'MCH-JMM-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-008', 'Kalambur Market Yard', 'MCH-KLM-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-009', 'Kalasapakkam Block Station', 'MCH-KLS-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-010', 'Kannamangalam Bazaar Center', 'MCH-KMG-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-011', 'Polur Town Bus Stand', 'MCH-PLR-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift'),
            ('STN-012', 'Santhavasal Forest Gate', 'MCH-STV-01', 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift')
            ON DUPLICATE KEY UPDATE station_name=VALUES(station_name), machine_code=VALUES(machine_code);
            ";
        }

        $pdo->exec($schemaSql);
        echo json_encode([
            'success' => true,
            'message' => 'All MySQL tables and initial 12 regional stations created successfully in ' . DB_NAME . '!',
            'tables' => ['employees', 'stations', 'duty_logs', 'cash_exchanges', 'truck_dispatches'],
            'initialStationsCount' => 12
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => 'Database setup failed: ' . $e->getMessage()]);
    }
    exit();
}

// 1C. Reset Stations to Default 12 Regional Locations
// GET /api/fleet/reset-default-stations
if ($uri === '/api/fleet/reset-default-stations' || $uri === '/fleet/reset-default-stations') {
    try {
        $regional = [
            ['STN-001', 'Arani Station Hub', 'MCH-ARN-01'],
            ['STN-002', 'Chengam Town Station', 'MCH-CGM-01'],
            ['STN-003', 'Chetpet Main Bus Stand', 'MCH-CPT-01'],
            ['STN-004', 'Cheyyar SIPCOT Point', 'MCH-CYR-01'],
            ['STN-005', 'Vannamkulam Junction Kiosk', 'MCH-VKL-01'],
            ['STN-006', 'Devikapuram Temple Road', 'MCH-DVK-01'],
            ['STN-007', 'Jamunamarathur Hills Depot', 'MCH-JMM-01'],
            ['STN-008', 'Kalambur Market Yard', 'MCH-KLM-01'],
            ['STN-009', 'Kalasapakkam Block Station', 'MCH-KLS-01'],
            ['STN-010', 'Kannamangalam Bazaar Center', 'MCH-KMG-01'],
            ['STN-011', 'Polur Town Bus Stand', 'MCH-PLR-01'],
            ['STN-012', 'Santhavasal Forest Gate', 'MCH-STV-01'],
        ];

        // Ensure table exists
        $pdo->exec("CREATE TABLE IF NOT EXISTS stations (
            id INT AUTO_INCREMENT PRIMARY KEY,
            station_id VARCHAR(50) UNIQUE NOT NULL,
            station_name VARCHAR(150) NOT NULL,
            machine_code VARCHAR(50) UNIQUE NOT NULL,
            employee_name VARCHAR(150) DEFAULT 'Unassigned',
            employee_id VARCHAR(50) DEFAULT '',
            is_present BOOLEAN DEFAULT FALSE,
            check_in_time VARCHAR(100) NULL,
            today_bottles_received INT DEFAULT 0,
            today_bottles_packed INT DEFAULT 0,
            today_crates_packed INT DEFAULT 0,
            last_updated_time VARCHAR(100) DEFAULT 'Ready for Shift',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");

        $pdo->exec("TRUNCATE TABLE stations");

        $insertStmt = $pdo->prepare("INSERT INTO stations (station_id, station_name, machine_code, employee_name, employee_id, is_present, today_bottles_received, today_bottles_packed, today_crates_packed, last_updated_time) VALUES (?, ?, ?, 'Unassigned', '', FALSE, 0, 0, 0, 'Ready for Shift')");

        foreach ($regional as $stn) {
            $insertStmt->execute([$stn[0], $stn[1], $stn[2]]);
        }

        echo json_encode([
            'success' => true,
            'message' => 'All 12 regional operational stations reset successfully in ' . DB_NAME . '!',
            'stations' => $regional
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => 'Reset failed: ' . $e->getMessage()]);
    }
    exit();
}

// 2. Multi-Location Fleet Overview
// GET /api/fleet/overview
if (($uri === '/api/fleet/overview' || $uri === '/fleet/overview') && $method === 'GET') {
    try {
        // Safe check for coordinate and address columns
        try {
            $pdo->exec("ALTER TABLE stations ADD COLUMN IF NOT EXISTS checkin_latitude DECIMAL(10, 7) NULL");
            $pdo->exec("ALTER TABLE stations ADD COLUMN IF NOT EXISTS checkin_longitude DECIMAL(10, 7) NULL");
            $pdo->exec("ALTER TABLE stations ADD COLUMN IF NOT EXISTS checkin_address VARCHAR(255) NULL");
            $pdo->exec("ALTER TABLE stations ADD COLUMN IF NOT EXISTS address VARCHAR(255) NULL");
            $pdo->exec("ALTER TABLE stations ADD COLUMN IF NOT EXISTS bin_capacity INT DEFAULT 500");
        } catch (Exception $e) { /* Ignore if exists */
        }

        $stmt = $pdo->query("SELECT station_id AS machineId, station_name AS locationName, machine_code AS machineCode, COALESCE(state_name, 'Tamil Nadu') AS stateName, COALESCE(district_name, 'Tiruvannamalai') AS districtName, COALESCE(zone, 'North') AS zone, COALESCE(geofence_radius_m, 500) AS geofenceRadiusM, station_latitude AS stationLatitude, station_longitude AS stationLongitude, is_present AS isStaffPresent, employee_name AS assignedOperator, employee_id AS employeeId, check_in_time AS checkInTime, checkin_latitude AS checkinLatitude, checkin_longitude AS checkinLongitude, checkin_address AS checkinAddress, last_gps_at AS lastGpsAt, address, bin_capacity AS binCapacity, today_bottles_received AS todayTotalDeposited, today_bottles_packed AS todayTotalDispatchedToVendor, today_crates_packed AS currentBinHoldings, COALESCE(today_bottles_damaged, 0) AS todayBottlesDamaged, COALESCE(today_bottles_dispatched, 0) AS todayBottlesDispatched, COALESCE(today_crates_dispatched, 0) AS todayCratesDispatched, COALESCE(missed_checkout, FALSE) AS missedCheckout, last_checkin_at AS lastCheckinAt, last_updated_time AS lastReadingTime FROM stations ORDER BY id ASC");
        $stations = $stmt->fetchAll();

        // Convert boolean/integer/float fields for Flutter JSON parity
        foreach ($stations as &$stn) {
            $stn['isStaffPresent'] = (bool) $stn['isStaffPresent'];
            $stn['missedCheckout'] = (bool) ($stn['missedCheckout'] ?? false);
            $stn['stateName'] = $stn['stateName'] ?: 'Tamil Nadu';
            $stn['districtName'] = $stn['districtName'] ?: 'Tiruvannamalai';
            $stn['zone'] = $stn['zone'] ?: 'North';
            $stn['geofenceRadiusM'] = (int) ($stn['geofenceRadiusM'] ?? 500);
            $stn['stationLatitude'] = !empty($stn['stationLatitude']) ? (float) $stn['stationLatitude'] : null;
            $stn['stationLongitude'] = !empty($stn['stationLongitude']) ? (float) $stn['stationLongitude'] : null;
            $stn['todayTotalDeposited'] = (int) $stn['todayTotalDeposited'];
            $stn['todayTotalDispatchedToVendor'] = (int) $stn['todayTotalDispatchedToVendor'];
            $stn['currentBinHoldings'] = (int) $stn['currentBinHoldings'];
            $stn['todayBottlesDamaged'] = (int) ($stn['todayBottlesDamaged'] ?? 0);
            $stn['todayBottlesDispatched'] = (int) ($stn['todayBottlesDispatched'] ?? 0);
            $stn['todayCratesDispatched'] = (int) ($stn['todayCratesDispatched'] ?? 0);
            $stn['binCapacity'] = (int) ($stn['binCapacity'] ?? 500);
            $stn['checkinLatitude'] = !empty($stn['checkinLatitude']) ? (float) $stn['checkinLatitude'] : null;
            $stn['checkinLongitude'] = !empty($stn['checkinLongitude']) ? (float) $stn['checkinLongitude'] : null;
        }

        echo json_encode([
            'totalLocations' => count($stations),
            'locations' => $stations
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 2B. Update Machine & Station Details
// POST /api/fleet/station/update
if (($uri === '/api/fleet/station/update' || $uri === '/fleet/station/update') && ($method === 'POST' || $method === 'PUT')) {
    $data = getJsonBody();
    $stationId = trim($data['stationId'] ?? '');
    $stationName = trim($data['stationName'] ?? '');
    $machineCode = trim($data['machineCode'] ?? '');
    $address = trim($data['address'] ?? '');
    $zone = trim($data['zone'] ?? '');
    $employeeId = trim($data['employeeId'] ?? '');
    $employeeName = trim($data['employeeName'] ?? '');

    if (empty($stationId) || empty($stationName)) {
        http_response_code(400);
        echo json_encode(['error' => 'Station ID and Station Name are required']);
        exit();
    }
    if (!preg_match('/[a-zA-Z\x{0B80}-\x{0BFF}]/u', $stationName)) {
        http_response_code(400);
        echo json_encode(['error' => 'Station name must contain letters (cannot be numbers only)']);
        exit();
    }

    try {
        try {
            $pdo->exec("ALTER TABLE stations ADD COLUMN IF NOT EXISTS address VARCHAR(255) NULL");
            $pdo->exec("ALTER TABLE stations ADD COLUMN IF NOT EXISTS bin_capacity INT DEFAULT 500");
        } catch (Exception $e) {
        }

        $stnFind = $pdo->prepare("SELECT station_id FROM stations WHERE station_id = ? OR machine_code = ? LIMIT 1");
        $stnFind->execute([$stationId, $stationId]);
        $foundStn = $stnFind->fetch();
        $realStationId = $foundStn['station_id'] ?? $stationId;

        $empNameVal = (!empty($employeeName) && $employeeName !== 'Unassigned') ? $employeeName : 'Unassigned';
        $empIdVal = (!empty($employeeId) && $employeeId !== 'Unassigned') ? $employeeId : '';
        $codeParam = ($machineCode !== '') ? $machineCode : null;
        $addrParam = ($address !== '') ? $address : null;
        $zoneParam = ($zone !== '') ? $zone : null;

        $stmt = $pdo->prepare("UPDATE stations SET station_name = ?, machine_code = COALESCE(?, machine_code), address = COALESCE(?, address), zone = COALESCE(?, zone), employee_name = ?, employee_id = ? WHERE station_id = ?");
        $stmt->execute([$stationName, $codeParam, $addrParam, $zoneParam, $empNameVal, $empIdVal, $realStationId]);

        // Sync employee assignment in employees table and clear previous station/employee assignments (1-to-1)
        if (!empty($empIdVal)) {
            $clearOldStn = $pdo->prepare("UPDATE stations SET employee_name = 'Unassigned', employee_id = '', is_present = FALSE WHERE employee_id = ? AND station_id != ?");
            $clearOldStn->execute([$empIdVal, $realStationId]);

            $clearDisplacedEmp = $pdo->prepare("UPDATE employees SET assigned_station_id = NULL, assigned_station_name = 'Unassigned' WHERE assigned_station_id = ? AND employee_id != ?");
            $clearDisplacedEmp->execute([$realStationId, $empIdVal]);

            $empStmt = $pdo->prepare("UPDATE employees SET assigned_station_id = ?, assigned_station_name = ? WHERE employee_id = ?");
            $empStmt->execute([$realStationId, $stationName, $empIdVal]);
        } else {
            $clearStmt = $pdo->prepare("UPDATE employees SET assigned_station_id = NULL, assigned_station_name = 'Unassigned' WHERE assigned_station_id = ?");
            $clearStmt->execute([$realStationId]);
        }

        echo json_encode([
            'success' => true,
            'message' => "Station $stationId details updated successfully",
            'station' => [
                'stationId' => $stationId,
                'stationName' => $stationName,
                'machineCode' => $machineCode,
                'address' => $address,
                'employeeId' => $employeeId,
                'employeeName' => $employeeName
            ]
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 2C. Delete Station Location from Fleet (Manager / Admin Only)
// POST /api/fleet/station/delete
if (($uri === '/api/fleet/station/delete' || $uri === '/fleet/station/delete') && ($method === 'POST' || $method === 'DELETE')) {
    if (getCallerHrmsRole() === 'supervisor') {
        http_response_code(403);
        echo json_encode(['error' => 'Supervisors are not permitted to delete station locations']);
        exit();
    }
    $data = getJsonBody();
    $stationId = trim($data['stationId'] ?? '');

    if (empty($stationId)) {
        http_response_code(400);
        echo json_encode(['error' => 'Station ID is required']);
        exit();
    }

    try {
        $stmt = $pdo->prepare("DELETE FROM stations WHERE station_id = ?");
        $stmt->execute([$stationId]);

        // Unassign any employee assigned to this deleted station
        $empStmt = $pdo->prepare("UPDATE employees SET assigned_station_id = NULL, assigned_station_name = 'Unassigned' WHERE assigned_station_id = ?");
        $empStmt->execute([$stationId]);

        echo json_encode([
            'success' => true,
            'message' => "Station $stationId has been successfully removed from fleet.",
            'deletedStationId' => $stationId
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 3. Admin Provisions New Employee
// POST /api/employee/admin-add
if (($uri === '/api/employee/admin-add' || $uri === '/employee/admin-add') && $method === 'POST') {
    $data = getJsonBody();
    $fullName = trim($data['fullName'] ?? '');
    $mobileNumber = trim($data['mobileNumber'] ?? '');
    $email = trim($data['email'] ?? '');
    $assignedStationId = trim($data['assignedStationId'] ?? 'STN-001');
    $assignedStationName = trim($data['assignedStationName'] ?? 'Arani Station Hub');
    $customMachineCode = trim($data['machineCode'] ?? '');
    $address = trim($data['address'] ?? '');
    $role = strtolower(trim($data['role'] ?? 'employee'));
    if (!in_array($role, ['employee', 'supervisor', 'manager', 'hr', 'accounts'])) {
        $role = 'employee';
    }
    $assignedZone = trim($data['assignedZone'] ?? '');
    if (empty($assignedZone) || strtoupper($assignedZone) === 'ALL') {
        $assignedZone = in_array($role, ['manager', 'hr', 'accounts']) ? 'ALL' : 'North';
    }
    if ($role === 'supervisor') {
        $assignedStationId = '';
        $assignedStationName = "$assignedZone Hub";
    } elseif (in_array($role, ['manager', 'hr', 'accounts'])) {
        $assignedZone = 'ALL';
        $assignedStationId = '';
        $assignedStationName = 'All Hubs (' . strtoupper($role) . ')';
    }

    if (empty($fullName) || empty($mobileNumber)) {
        http_response_code(400);
        echo json_encode(['error' => 'Full name and mobile number are required']);
        exit();
    }

    try {
        // Guard against duplicate employee mobile numbers and emails (prevents duplicate entries with different IDs)
        $normMobile = preg_replace('/\D+/', '', $mobileNumber);
        if (strlen($normMobile) > 10 && strpos($normMobile, '91') === 0) {
            $normMobile = substr($normMobile, 2);
        }
        $normEmail = strtolower(trim($email));
        $dupStmt = $pdo->query("SELECT employee_id, full_name, mobile_number, email FROM employees WHERE role != 'admin'");
        foreach ($dupStmt->fetchAll() as $existingEmp) {
            $exNorm = preg_replace('/\D+/', '', $existingEmp['mobile_number'] ?? '');
            if (strlen($exNorm) > 10 && strpos($exNorm, '91') === 0) {
                $exNorm = substr($exNorm, 2);
            }
            if (!empty($normMobile) && $exNorm === $normMobile) {
                http_response_code(409);
                echo json_encode([
                    'success' => false,
                    'duplicate' => true,
                    'error' => "Mobile number already registered to {$existingEmp['full_name']} ({$existingEmp['employee_id']})",
                    'existingEmployeeId' => $existingEmp['employee_id']
                ]);
                exit();
            }
            $exEmail = strtolower(trim($existingEmp['email'] ?? ''));
            if (!empty($normEmail) && $exEmail === $normEmail) {
                http_response_code(409);
                echo json_encode([
                    'success' => false,
                    'duplicate' => true,
                    'error' => "Email already registered to {$existingEmp['full_name']} ({$existingEmp['employee_id']})",
                    'existingEmployeeId' => $existingEmp['employee_id']
                ]);
                exit();
            }
        }

        // Generate next sequential non-colliding ID based on existing max numeric suffix
        $prefix = ($role === 'manager') ? 'MGR-' : (($role === 'supervisor') ? 'SUP-' : 'EMP-');
        $idStmt = $pdo->prepare("SELECT employee_id FROM employees WHERE employee_id LIKE ?");
        $idStmt->execute([$prefix . '%']);
        $maxNum = 100;
        foreach ($idStmt->fetchAll() as $idRow) {
            $numPart = (int) preg_replace('/\D+/', '', substr($idRow['employee_id'], strlen($prefix)));
            if ($numPart > $maxNum) {
                $maxNum = $numPart;
            }
        }
        $empId = $prefix . ($maxNum + 1);
        $tempPassword = "Kvm@" . date('Y');
        $emailVal = !empty($email) ? $email : strtolower($empId) . "@kvm.com";

        $insertStmt = $pdo->prepare("INSERT INTO employees (employee_id, full_name, mobile_number, email, password, is_temporary_password, role, assigned_station_id, assigned_station_name, assigned_zone, onboarding_status) VALUES (?, ?, ?, ?, ?, TRUE, ?, ?, ?, ?, 'VERIFIED') ON DUPLICATE KEY UPDATE full_name=VALUES(full_name), role=VALUES(role), assigned_station_id=VALUES(assigned_station_id), assigned_station_name=VALUES(assigned_station_name), assigned_zone=VALUES(assigned_zone)");
        $insertStmt->execute([$empId, $fullName, $mobileNumber, $emailVal, $tempPassword, $role, $assignedStationId, $assignedStationName, $assignedZone]);

        if ($role === 'employee' && !empty($assignedStationId)) {
            // Unassign any previous employee at this station
            $clearDisplacedEmp = $pdo->prepare("UPDATE employees SET assigned_station_id = NULL, assigned_station_name = 'Unassigned' WHERE assigned_station_id = ? AND employee_id != ?");
            $clearDisplacedEmp->execute([$assignedStationId, $empId]);

            // Also update stations table linking the employee and updating machine code if specified
            if (!empty($customMachineCode)) {
                $stnUpdate = $pdo->prepare("UPDATE stations SET station_name = ?, machine_code = ?, employee_name = ?, employee_id = ? WHERE station_id = ?");
                $stnUpdate->execute([$assignedStationName, $customMachineCode, $fullName, $empId, $assignedStationId]);
            } else {
                $stnUpdate = $pdo->prepare("UPDATE stations SET station_name = ?, employee_name = ?, employee_id = ? WHERE station_id = ?");
                $stnUpdate->execute([$assignedStationName, $fullName, $empId, $assignedStationId]);
            }
        }

        $emailSent = false;
        if (!empty($emailVal) && filter_var($emailVal, FILTER_VALIDATE_EMAIL)) {
            $subject = "Welcome to KVM Workforce Tracker - Your Login Credentials ($empId)";
            $body = "Hello $fullName,\n\n"
                  . "Your KVM Workforce Tracker account has been created.\n\n"
                  . "Employee ID: $empId\n"
                  . "Temporary Password: $tempPassword\n"
                  . "Assigned Station: $assignedStationName\n\n"
                  . "Please sign in using the KVM WFM mobile app or web portal.\n";
            $headers = "From: KVM Workforce <noreply@e2s2.in>\r\nReply-To: noreply@e2s2.in\r\nX-Mailer: PHP/" . phpversion();
            $emailSent = @mail($emailVal, $subject, $body, $headers);
        }

        http_response_code(201);
        echo json_encode([
            'success' => true,
            'emailSent' => $emailSent,
            'message' => "Employee $fullName successfully provisioned and assigned to $assignedStationName",
            'employee' => [
                'employeeId' => $empId,
                'fullName' => $fullName,
                'mobileNumber' => $mobileNumber,
                'email' => $emailVal,
                'assignedStationId' => $assignedStationId,
                'assignedStationName' => $assignedStationName,
                'assignedZone' => $assignedZone,
                'role' => $role,
                'machineCode' => $customMachineCode,
                'temporaryPassword' => $tempPassword,
                'onboardingStatus' => 'VERIFIED'
            ]
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 4. Fetch All Employees
// GET /api/employee/onboarding-list
if (($uri === '/api/employee/onboarding-list' || $uri === '/employee/onboarding-list') && $method === 'GET') {
    try {
        $stmt = $pdo->query("SELECT employee_id AS employeeId, full_name AS fullName, mobile_number AS mobileNumber, email, role, password, is_temporary_password AS isTemporaryPassword, assigned_station_id AS assignedStationId, assigned_station_name AS assignedStationName, COALESCE(assigned_zone, 'North') AS assignedZone, COALESCE(missed_checkout_warning, FALSE) AS missedCheckoutWarning, last_missed_checkout_at AS lastMissedCheckoutAt, onboarding_status AS onboardingStatus, created_at AS submittedAt FROM employees WHERE role != 'admin' ORDER BY id DESC");
        $employees = $stmt->fetchAll();
        echo json_encode([
            'success' => true,
            'applications' => $employees
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 4B. Update Employee Password (Permanent Password Set)
// POST /api/employee/update-password
if (($uri === '/api/employee/update-password' || $uri === '/employee/update-password') && $method === 'POST') {
    $data = getJsonBody();
    $empId = trim($data['employeeId'] ?? '');
    $newPassword = trim($data['password'] ?? '');

    if (empty($empId) || empty($newPassword)) {
        http_response_code(400);
        echo json_encode(['error' => 'Employee ID and new password are required']);
        exit();
    }

    try {
        $stmt = $pdo->prepare("UPDATE employees SET password = ?, is_temporary_password = FALSE WHERE employee_id = ?");
        $stmt->execute([$newPassword, $empId]);
        echo json_encode([
            'success' => true,
            'message' => "Permanent password updated successfully for employee $empId"
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 5. Verify Employee
// POST /api/employee/verify
if (($uri === '/api/employee/verify' || $uri === '/employee/verify') && $method === 'POST') {
    $data = getJsonBody();
    $employeeId = $data['employeeId'] ?? '';
    try {
        $stmt = $pdo->prepare("UPDATE employees SET onboarding_status = 'VERIFIED' WHERE employee_id = ?");
        $stmt->execute([$employeeId]);
        echo json_encode(['success' => true, 'message' => "Employee $employeeId verified"]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 5B. Admin / Manager Updates Staff Member (Full Employee & Multi-Hub Supervisor CRUD)
// POST /api/employee/update
if (($uri === '/api/employee/update' || $uri === '/employee/update') && $method === 'POST') {
    if (getCallerHrmsRole() === 'supervisor') {
        http_response_code(403);
        echo json_encode(['error' => 'Supervisors are not permitted to edit staff roles or profiles']);
        exit();
    }
    $data = getJsonBody();
    $empId = trim($data['employeeId'] ?? '');
    $fullName = trim($data['fullName'] ?? '');
    $mobileNumber = trim($data['mobileNumber'] ?? '');
    $email = trim($data['email'] ?? '');
    $role = strtolower(trim($data['role'] ?? 'employee'));
    if (!in_array($role, ['employee', 'supervisor', 'manager', 'hr', 'accounts'])) {
        $role = 'employee';
    }
    $assignedStationId = trim($data['assignedStationId'] ?? '');
    $assignedStationName = trim($data['assignedStationName'] ?? 'Unassigned');
    $assignedZone = trim($data['assignedZone'] ?? 'North');

    if (empty($empId) || empty($fullName) || empty($mobileNumber)) {
        http_response_code(400);
        echo json_encode(['error' => 'Employee ID, full name, and mobile number are required']);
        exit();
    }
    if ($empId === 'ADMIN-01') {
        http_response_code(403);
        echo json_encode(['error' => 'System Administrator cannot be edited here']);
        exit();
    }

    try {
        // Duplicate mobile / email check excluding self
        $normMobile = preg_replace('/\D+/', '', $mobileNumber);
        if (strlen($normMobile) > 10 && strpos($normMobile, '91') === 0) {
            $normMobile = substr($normMobile, 2);
        }
        $normEmail = strtolower(trim($email));
        $dupStmt = $pdo->prepare("SELECT employee_id, full_name, mobile_number, email FROM employees WHERE role != 'admin' AND employee_id != ?");
        $dupStmt->execute([$empId]);
        foreach ($dupStmt->fetchAll() as $ex) {
            $exNorm = preg_replace('/\D+/', '', $ex['mobile_number'] ?? '');
            if (strlen($exNorm) > 10 && strpos($exNorm, '91') === 0) {
                $exNorm = substr($exNorm, 2);
            }
            if (!empty($normMobile) && $exNorm === $normMobile) {
                http_response_code(409);
                echo json_encode(['success' => false, 'error' => "Mobile number already registered to {$ex['full_name']} ({$ex['employee_id']})"]);
                exit();
            }
            $exEmail = strtolower(trim($ex['email'] ?? ''));
            if (!empty($normEmail) && $exEmail === $normEmail) {
                http_response_code(409);
                echo json_encode(['success' => false, 'error' => "Email already registered to {$ex['full_name']} ({$ex['employee_id']})"]);
                exit();
            }
        }

        if ($role === 'supervisor') {
            $hubsList = parseHubList($assignedZone);
            if (empty($hubsList)) {
                $hubsList = ['North'];
            }
            $assignedZone = implode(', ', $hubsList);
            $assignedStationId = '';
            $assignedStationName = "Hubs: $assignedZone";
        } elseif ($role === 'manager') {
            $assignedZone = 'ALL';
            $assignedStationId = '';
            $assignedStationName = 'All Hubs (Manager)';
        } else {
            if (!empty($assignedStationId)) {
                $stnFind = $pdo->prepare("SELECT station_name, COALESCE(zone, 'North') AS zone FROM stations WHERE station_id = ? LIMIT 1");
                $stnFind->execute([$assignedStationId]);
                if ($sRow = $stnFind->fetch()) {
                    $assignedStationName = $sRow['station_name'];
                    $assignedZone = $sRow['zone'] ?: 'North';
                }
            } else {
                $assignedStationName = 'Unassigned';
            }
        }

        $pdo->beginTransaction();
        $upd = $pdo->prepare("UPDATE employees SET full_name = ?, mobile_number = ?, email = ?, role = ?, assigned_station_id = ?, assigned_station_name = ?, assigned_zone = ? WHERE employee_id = ?");
        $upd->execute([$fullName, $mobileNumber, $email, $role, $assignedStationId ?: null, $assignedStationName, $assignedZone, $empId]);

        // Clear any station previously held by this user
        $pdo->prepare("UPDATE stations SET employee_name = 'Unassigned', employee_id = '', is_present = FALSE WHERE employee_id = ? AND station_id != ?")->execute([$empId, $role === 'employee' ? $assignedStationId : '']);

        if ($role === 'employee' && !empty($assignedStationId)) {
            $pdo->prepare("UPDATE employees SET assigned_station_id = NULL, assigned_station_name = 'Unassigned' WHERE assigned_station_id = ? AND employee_id != ?")->execute([$assignedStationId, $empId]);
            $pdo->prepare("UPDATE stations SET employee_name = ?, employee_id = ? WHERE station_id = ?")->execute([$fullName, $empId, $assignedStationId]);
        }
        $pdo->commit();

        echo json_encode([
            'success' => true,
            'message' => "Staff profile for $fullName ($empId) updated successfully",
            'employee' => [
                'employeeId' => $empId,
                'fullName' => $fullName,
                'mobileNumber' => $mobileNumber,
                'email' => $email,
                'role' => $role,
                'assignedZone' => $assignedZone,
                'assignedStationId' => $assignedStationId,
                'assignedStationName' => $assignedStationName,
            ]
        ]);
    } catch (PDOException $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 5B. Delete / Remove Employee from System (Manager / Admin Only)
// POST /api/employee/delete
if (($uri === '/api/employee/delete' || $uri === '/employee/delete') && ($method === 'POST' || $method === 'DELETE')) {
    if (getCallerHrmsRole() === 'supervisor') {
        http_response_code(403);
        echo json_encode(['error' => 'Supervisors are not permitted to delete staff accounts']);
        exit();
    }
    $data = getJsonBody();
    $employeeId = trim($data['employeeId'] ?? '');

    if (empty($employeeId)) {
        http_response_code(400);
        echo json_encode(['error' => 'Employee ID is required']);
        exit();
    }

    if ($employeeId === 'ADMIN-01') {
        http_response_code(403);
        echo json_encode(['error' => 'System Administrator cannot be deleted']);
        exit();
    }

    try {
        // 1. Delete from employees table
        $delStmt = $pdo->prepare("DELETE FROM employees WHERE employee_id = ?");
        $delStmt->execute([$employeeId]);

        // 2. Unassign from any linked station in stations table
        $unassignStmt = $pdo->prepare("UPDATE stations SET employee_name = 'Unassigned', employee_id = '', is_present = FALSE, checkin_latitude = NULL, checkin_longitude = NULL WHERE employee_id = ?");
        $unassignStmt->execute([$employeeId]);

        echo json_encode([
            'success' => true,
            'message' => "Employee $employeeId has been successfully removed and unassigned from stations.",
            'deletedEmployeeId' => $employeeId
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 6. Shift Check-In & Check-Out (Attendance Time + 12h Auto-Checkout)
// POST /api/attendance/shift-checkin
if (($uri === '/api/attendance/shift-checkin' || $uri === '/attendance/shift-checkin') && $method === 'POST') {
    $data = getJsonBody();
    $employeeId = trim($data['employeeId'] ?? '');
    $employeeName = trim($data['employeeName'] ?? '');
    $machineId = trim($data['machineId'] ?? '');
    $status = strtoupper(trim($data['status'] ?? 'ON_DUTY'));
    $latitude = isset($data['latitude']) && $data['latitude'] !== null ? (float) $data['latitude'] : null;
    $longitude = isset($data['longitude']) && $data['longitude'] !== null ? (float) $data['longitude'] : null;
    $locationName = trim($data['locationName'] ?? '');
    $selfieBase64 = trim($data['selfieBase64'] ?? '');
    $bypassGeofence = !empty($data['bypassGeofence']);
    $now = date('c');
    $istPretty = date('d M Y, h:i A') . ' IST';

    try {
        $stnStmt = $pdo->prepare("SELECT station_id, station_name, machine_code, COALESCE(zone, 'North') AS zone, COALESCE(geofence_radius_m, 500) AS geofence_radius_m, station_latitude, station_longitude FROM stations WHERE station_id = ? OR machine_code = ? LIMIT 1");
        $stnStmt->execute([$machineId, $machineId]);
        $stnRow = $stnStmt->fetch();
        $realStnId = $stnRow['station_id'] ?? $machineId;
        $realMchCode = $stnRow['machine_code'] ?? $machineId;
        $stnZone = $stnRow['zone'] ?? 'North';
        $stnDisplay = !empty($locationName) ? $locationName : ($stnRow['station_name'] ?? $realStnId);
        $allowedRadiusM = (int) ($stnRow['geofence_radius_m'] ?? 500);
        $geofenceDistM = null;
        if ($stnRow && $stnRow['station_latitude'] !== null && $stnRow['station_longitude'] !== null && $latitude !== null && $longitude !== null) {
            $lat1 = deg2rad((float) $stnRow['station_latitude']);
            $lon1 = deg2rad((float) $stnRow['station_longitude']);
            $lat2 = deg2rad($latitude);
            $lon2 = deg2rad($longitude);
            $dLat = $lat2 - $lat1;
            $dLon = $lon2 - $lon1;
            $a = sin($dLat / 2) * sin($dLat / 2) + cos($lat1) * cos($lat2) * sin($dLon / 2) * sin($dLon / 2);
            $geofenceDistM = (int) round(6371000 * 2 * atan2(sqrt($a), sqrt(1 - $a)));
        }

        if ($status === 'OFF_DUTY' || $status === 'AUTO_CHECKOUT_12H' || $status === 'AUTO_GEOFENCE_1KM') {
            $isAuto12h = ($status === 'AUTO_CHECKOUT_12H');
            $isAutoGeo = ($status === 'AUTO_GEOFENCE_1KM');
            $entryType = $isAuto12h ? 'AUTO_CHECKOUT_12H' : ($isAutoGeo ? 'AUTO_GEOFENCE_1KM' : 'SHIFT_CHECKOUT');
            $lastUpdated = $isAuto12h
                ? "Auto Check-Out (12h) • $istPretty"
                : ($isAutoGeo ? "Auto Shift End (>1 km) • $istPretty" : "Checked Out • $istPretty");

            $stmt = $pdo->prepare("UPDATE stations SET is_present = FALSE, last_updated_time = ?, missed_checkout = ?, checkin_latitude = COALESCE(?, checkin_latitude), checkin_longitude = COALESCE(?, checkin_longitude), last_gps_at = CASE WHEN ? IS NOT NULL THEN ? ELSE last_gps_at END WHERE station_id = ? OR machine_code = ?");
            $stmt->execute([$lastUpdated, $isAuto12h ? 1 : 0, $latitude, $longitude, $latitude, $istPretty, $realStnId, $realMchCode]);

            if ($latitude !== null && $longitude !== null) {
                $locStmt = $pdo->prepare("INSERT INTO operator_location_logs (employee_id, employee_name, station_id, zone, latitude, longitude, event_type, logged_time) VALUES (?, ?, ?, ?, ?, ?, ?, ?)");
                $locStmt->execute([$employeeId, $employeeName, $realStnId, $stnZone, $latitude, $longitude, $entryType, $istPretty]);
            }

            if ($isAuto12h && !empty($employeeId)) {
                $empFlag = $pdo->prepare("UPDATE employees SET missed_checkout_warning = TRUE, last_missed_checkout_at = ? WHERE employee_id = ?");
                $empFlag->execute([$istPretty, $employeeId]);
            }

            $logId = "OUT-" . time() . "-" . rand(100, 999);
            $summary = $isAuto12h
                ? "Auto Checkout (12h limit): $stnDisplay ($istPretty)"
                : ($isAutoGeo
                    ? "Auto Shift End (>1 km after 10 PM): $stnDisplay ($istPretty)"
                    : "Checkout: $stnDisplay ($istPretty)");
            $logStmt = $pdo->prepare("INSERT INTO duty_logs (log_id, station_id, machine_code, employee_id, employee_name, entry_type, bottle_count, crate_count, vehicle_or_driver, timestamp) VALUES (?, ?, ?, ?, ?, ?, 0, 0, ?, ?)");
            $logStmt->execute([$logId, $realStnId, $realMchCode, $employeeId, $employeeName, $entryType, $summary, $now]);

            logActivityNotification(
                $pdo,
                $employeeId,
                $employeeName,
                'employee',
                $stnZone,
                $realStnId,
                $stnDisplay,
                'ATTENDANCE',
                $isAuto12h
                    ? "Missed Check-Out (12h Auto-Closed)"
                    : ($isAutoGeo ? "Auto Shift End (>1 km after 10 PM)" : "Shift Check-Out"),
                "$employeeName checked out at $stnDisplay ($istPretty)",
                $isAuto12h ? 'ALERT' : 'INFO',
                $latitude,
                $longitude
            );

            http_response_code(200);
            echo json_encode([
                'success' => true,
                'message' => $isAuto ? '12-hour auto check-out recorded' : 'Shift check-out recorded',
                'record' => [
                    'employeeId' => $employeeId,
                    'employeeName' => $employeeName,
                    'machineId' => $realStnId,
                    'checkOutTime' => $now,
                    'status' => $status
                ]
            ]);
            exit();
        }

        if ($status === 'ON_DUTY' && !$bypassGeofence && $geofenceDistM !== null && $allowedRadiusM > 0 && $geofenceDistM > $allowedRadiusM) {
            http_response_code(403);
            echo json_encode([
                'success' => false,
                'geofenceBlocked' => true,
                'distanceMeters' => $geofenceDistM,
                'allowedRadiusMeters' => $allowedRadiusM,
                'error' => "Outside station geofence ({$geofenceDistM}m away, allowed {$allowedRadiusM}m).",
            ]);
            exit();
        }

        $stmt = $pdo->prepare("UPDATE stations SET is_present = TRUE, employee_name = ?, employee_id = ?, check_in_time = ?, last_checkin_at = ?, last_updated_time = ?, missed_checkout = FALSE, checkin_latitude = COALESCE(?, checkin_latitude), checkin_longitude = COALESCE(?, checkin_longitude), checkin_address = ?, last_gps_at = CASE WHEN ? IS NOT NULL THEN ? ELSE last_gps_at END WHERE station_id = ? OR machine_code = ?");
        $stmt->execute([$employeeName, $employeeId, $now, $istPretty, "Checked In • $istPretty", $latitude, $longitude, $stnDisplay, $latitude, $istPretty, $realStnId, $realMchCode]);

        if ($latitude !== null && $longitude !== null) {
            $locStmt = $pdo->prepare("INSERT INTO operator_location_logs (employee_id, employee_name, station_id, zone, latitude, longitude, event_type, logged_time) VALUES (?, ?, ?, ?, ?, ?, 'CHECKIN', ?)");
            $locStmt->execute([$employeeId, $employeeName, $realStnId, $stnZone, $latitude, $longitude, $istPretty]);
        }

        $logId = "ATT-" . time() . "-" . rand(100, 999);
        $coordsSummary = ($latitude !== null && $longitude !== null) ? "Checkin: $stnDisplay ($istPretty) • GPS: $latitude, $longitude" : "Checkin: $stnDisplay ($istPretty)";
        $logStmt = $pdo->prepare("INSERT INTO duty_logs (log_id, station_id, machine_code, employee_id, employee_name, entry_type, bottle_count, crate_count, vehicle_or_driver, selfie_data, geofence_distance_m, timestamp) VALUES (?, ?, ?, ?, ?, 'SHIFT_CHECKIN', 0, 0, ?, ?, ?, ?)");
        $logStmt->execute([$logId, $realStnId, $realMchCode, $employeeId, $employeeName, $coordsSummary, !empty($selfieBase64) ? $selfieBase64 : null, $geofenceDistM, $now]);

        logActivityNotification(
            $pdo,
            $employeeId,
            $employeeName,
            'employee',
            $stnZone,
            $realStnId,
            $stnDisplay,
            'ATTENDANCE',
            "Shift Check-In",
            "$employeeName checked in at $stnDisplay ($istPretty)",
            'INFO',
            $latitude,
            $longitude
        );

        http_response_code(201);
        echo json_encode([
            'success' => true,
            'message' => 'Shift attendance verified',
            'record' => [
                'employeeId' => $employeeId,
                'employeeName' => $employeeName,
                'machineId' => $realStnId,
                'checkInTime' => $now,
                'checkInPretty' => $istPretty,
                'status' => 'ON_DUTY'
            ]
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 6B. Acknowledge Next-Day Missed Check-Out Warning
// POST /api/attendance/ack-missed-warning
if (($uri === '/api/attendance/ack-missed-warning' || $uri === '/attendance/ack-missed-warning') && $method === 'POST') {
    $data = getJsonBody();
    $empId = trim($data['employeeId'] ?? '');
    if (!empty($empId)) {
        $stmt = $pdo->prepare("UPDATE employees SET missed_checkout_warning = FALSE WHERE employee_id = ?");
        $stmt->execute([$empId]);
    }
    echo json_encode(['success' => true]);
    exit();
}

// 6C. Staff Login Tracking (Employees, Supervisors, Managers, Admin)
// POST /api/attendance/login-track
if (($uri === '/api/attendance/login-track' || $uri === '/attendance/login-track') && $method === 'POST') {
    $data = getJsonBody();
    $empId = trim($data['employeeId'] ?? '');
    $fullName = trim($data['fullName'] ?? '');
    $role = strtolower(trim($data['role'] ?? 'employee'));
    $zone = trim($data['zone'] ?? 'ALL');
    $stationName = trim($data['stationName'] ?? '');
    $istPretty = date('d M Y, h:i A') . ' IST';
    $loginDate = date('Y-m-d');
    try {
        $stmt = $pdo->prepare("INSERT INTO login_attendance (employee_id, full_name, role, zone, station_name, login_time, login_date) VALUES (?, ?, ?, ?, ?, ?, ?)");
        $stmt->execute([$empId, $fullName, $role, $zone, $stationName, $istPretty, $loginDate]);
        $locSummary = !empty($stationName) ? "$stationName ($zone)" : "$zone Zone";
        logActivityNotification(
            $pdo,
            $empId,
            $fullName,
            $role,
            $zone,
            '',
            $locSummary,
            $role === 'employee' ? 'ATTENDANCE' : 'SUPERVISOR_ACTION',
            ucfirst($role) . " Signed In",
            "$fullName ($empId) logged in for $locSummary at $istPretty",
            'INFO'
        );
        echo json_encode(['success' => true, 'loginTime' => $istPretty]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET /api/attendance/login-logs
if (($uri === '/api/attendance/login-logs' || $uri === '/attendance/login-logs') && $method === 'GET') {
    $roleFilter = strtolower(trim($_GET['role'] ?? ''));
    $zoneFilter = trim($_GET['zone'] ?? '');
    $dateFilter = trim($_GET['date'] ?? '');
    try {
        $sql = "SELECT id, employee_id AS employeeId, full_name AS fullName, role, zone, COALESCE(station_name, '') AS stationName, login_time AS loginTime, login_date AS loginDate FROM login_attendance WHERE 1=1";
        $params = [];
        if (!empty($roleFilter) && $roleFilter !== 'all') {
            if ($roleFilter === 'leadership') {
                $sql .= " AND LOWER(role) IN ('admin', 'manager', 'supervisor')";
            } else {
                $sql .= " AND LOWER(role) = ?";
                $params[] = $roleFilter;
            }
        }
        if (!empty($zoneFilter) && strtoupper($zoneFilter) !== 'ALL') {
            $zones = parseHubList($zoneFilter);
            if (!empty($zones)) {
                $placeholders = implode(',', array_fill(0, count($zones), '?'));
                $sql .= " AND zone IN ($placeholders)";
                foreach ($zones as $zItem) {
                    $params[] = $zItem;
                }
            }
        }
        if (!empty($dateFilter)) {
            $sql .= " AND login_date = ?";
            $params[] = $dateFilter;
        }
        $sql .= " ORDER BY id DESC LIMIT 300";
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        echo json_encode(['success' => true, 'logs' => $stmt->fetchAll()]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 6D. Dedicated Employee Shift Attendance Logs (12:00 PM - 10:00 PM IST Standard)
// GET /api/attendance/shift-logs
if (($uri === '/api/attendance/shift-logs' || $uri === '/attendance/shift-logs') && $method === 'GET') {
    $empId = trim($_GET['employeeId'] ?? '');
    $zoneFilter = trim($_GET['zone'] ?? '');
    $startDate = trim($_GET['startDate'] ?? date('Y-m-d', strtotime('-30 days')));
    $endDate = trim($_GET['endDate'] ?? date('Y-m-d'));

    try {
        $sql = "SELECT d.log_id AS logId, d.station_id AS stationId, COALESCE(s.station_name, d.station_id) AS stationName, COALESCE(s.state_name, 'Tamil Nadu') AS stateName, COALESCE(s.district_name, 'Tiruvannamalai') AS districtName, COALESCE(s.zone, 'North') AS zone, COALESCE(s.is_present, 0) AS stationIsPresent, COALESCE(s.employee_id, '') AS stationEmpId, d.employee_id AS employeeId, d.employee_name AS employeeName, d.entry_type AS entryType, d.vehicle_or_driver AS summary, d.selfie_data AS selfieData, d.geofence_distance_m AS geofenceDistanceM, d.timestamp AS rawTimestamp, DATE(d.created_at) AS shiftDate, d.created_at AS createdAt FROM duty_logs d LEFT JOIN stations s ON d.station_id = s.station_id WHERE d.entry_type IN ('SHIFT_CHECKIN', 'SHIFT_CHECKOUT', 'AUTO_CHECKOUT_12H', 'AUTO_GEOFENCE_1KM') AND DATE(d.created_at) BETWEEN ? AND ?";
        $params = [$startDate, $endDate];
        if (!empty($empId)) {
            $sql .= " AND d.employee_id = ?";
            $params[] = $empId;
        }
        if (!empty($zoneFilter) && strtoupper($zoneFilter) !== 'ALL') {
            $zones = parseHubList($zoneFilter);
            if (!empty($zones)) {
                $placeholders = implode(',', array_fill(0, count($zones), '?'));
                $sql .= " AND COALESCE(s.zone, 'North') IN ($placeholders)";
                foreach ($zones as $zItem) {
                    $params[] = $zItem;
                }
            }
        }
        $sql .= " ORDER BY d.created_at ASC, d.id ASC";
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $rows = $stmt->fetchAll();

        $grouped = [];
        foreach ($rows as $r) {
            $key = $r['shiftDate'] . '|' . $r['employeeId'];
            if (!isset($grouped[$key])) {
                $grouped[$key] = [
                    'shiftDate' => $r['shiftDate'],
                    'employeeId' => $r['employeeId'],
                    'employeeName' => $r['employeeName'],
                    'stationId' => $r['stationId'],
                    'stationName' => $r['stationName'],
                    'stateName' => $r['stateName'],
                    'districtName' => $r['districtName'],
                    'zone' => $r['zone'],
                    'plannedShift' => '12:00 PM – 10:00 PM IST',
                    'checkInIso' => null,
                    'checkInPretty' => null,
                    'checkOutIso' => null,
                    'checkOutPretty' => null,
                    'checkOutType' => null,
                    'hasSelfie' => false,
                    'geofenceDistanceM' => null,
                    'lateMinutes' => 0,
                    'isLate' => false,
                    'earlyOutMinutes' => 0,
                    'isEarlyOut' => false,
                    'isHalfDay' => false,
                    'isHoliday' => false,
                    'holidayTitle' => null,
                    'correctionReason' => null,
                    'correctedBy' => null,
                    'durationMinutes' => 0,
                    'status' => 'ON_DUTY',
                ];
            }
            if (!empty($r['selfieData'])) {
                $grouped[$key]['hasSelfie'] = true;
            }
            if ($r['geofenceDistanceM'] !== null) {
                $grouped[$key]['geofenceDistanceM'] = (int) $r['geofenceDistanceM'];
            }
            $tsStr = !empty($r['rawTimestamp']) ? $r['rawTimestamp'] : $r['createdAt'];
            $ts = strtotime($tsStr);
            if ($ts === false) {
                $ts = strtotime($r['createdAt']);
            }
            $prettyTime = date('h:i A', $ts) . ' IST';

            if ($r['entryType'] === 'SHIFT_CHECKIN') {
                if ($grouped[$key]['checkInIso'] === null) {
                    $grouped[$key]['checkInIso'] = date('c', $ts);
                    $grouped[$key]['checkInPretty'] = $prettyTime;
                    $plannedStart = strtotime($r['shiftDate'] . ' 12:00:00');
                    if ($ts > $plannedStart) {
                        $lateMins = (int) round(($ts - $plannedStart) / 60);
                        $grouped[$key]['lateMinutes'] = $lateMins;
                        $grouped[$key]['isLate'] = ($lateMins > 15);
                    }
                }
            } else {
                $grouped[$key]['checkOutIso'] = date('c', $ts);
                $grouped[$key]['checkOutPretty'] = $prettyTime;
                $grouped[$key]['checkOutType'] = $r['entryType'];
                $plannedEnd = strtotime($r['shiftDate'] . ' 22:00:00');
                if ($ts < $plannedEnd) {
                    $earlyMins = (int) round(($plannedEnd - $ts) / 60);
                    $grouped[$key]['earlyOutMinutes'] = $earlyMins;
                    $grouped[$key]['isEarlyOut'] = ($earlyMins > 0);
                }
                if ($r['entryType'] === 'AUTO_CHECKOUT_12H') {
                    $grouped[$key]['status'] = 'MISSED_CHECKOUT';
                } elseif ($r['entryType'] === 'AUTO_GEOFENCE_1KM') {
                    $grouped[$key]['status'] = 'AUTO_GEOFENCE';
                } else {
                    $grouped[$key]['status'] = 'COMPLETED';
                }
            }
        }

        $holidayMap = [];
        try {
            $hStmt = $pdo->prepare("SELECT holiday_date, title FROM holidays WHERE holiday_date BETWEEN ? AND ?");
            $hStmt->execute([$startDate, $endDate]);
            foreach ($hStmt->fetchAll() as $hr) {
                $holidayMap[$hr['holiday_date']] = $hr['title'];
            }
        } catch (Exception $e) {}

        $corrMap = [];
        try {
            $cStmt = $pdo->prepare("SELECT shift_date, employee_id, new_status, corrected_checkin, corrected_checkout, reason, corrected_by_name FROM attendance_corrections WHERE shift_date BETWEEN ? AND ? ORDER BY id ASC");
            $cStmt->execute([$startDate, $endDate]);
            foreach ($cStmt->fetchAll() as $cr) {
                $corrMap[$cr['shift_date'] . '|' . $cr['employee_id']] = $cr;
            }
        } catch (Exception $e) {}

        $shifts = [];
        foreach ($grouped as $key => $item) {
            if ($item['checkInIso'] !== null) {
                $inTs = strtotime($item['checkInIso']);
                $outTs = $item['checkOutIso'] !== null ? strtotime($item['checkOutIso']) : time();
                if ($outTs >= $inTs) {
                    $item['durationMinutes'] = (int) round(($outTs - $inTs) / 60);
                }
            }
            if ($item['checkOutIso'] === null && $item['shiftDate'] < date('Y-m-d')) {
                $item['status'] = 'MISSED_CHECKOUT';
            } elseif ($item['checkOutIso'] !== null && $item['durationMinutes'] > 0 && $item['durationMinutes'] < 240) {
                $item['isHalfDay'] = true;
                $item['status'] = 'HALF_DAY';
            }
            if (isset($holidayMap[$item['shiftDate']])) {
                $item['isHoliday'] = true;
                $item['holidayTitle'] = $holidayMap[$item['shiftDate']];
            }
            if (isset($corrMap[$key])) {
                $corr = $corrMap[$key];
                $item['status'] = $corr['new_status'];
                $item['correctionReason'] = $corr['reason'];
                $item['correctedBy'] = $corr['corrected_by_name'];
                if (!empty($corr['corrected_checkin'])) {
                    $item['checkInPretty'] = $corr['corrected_checkin'];
                }
                if (!empty($corr['corrected_checkout'])) {
                    $item['checkOutPretty'] = $corr['corrected_checkout'];
                }
            }
            $shifts[] = $item;
        }
        usort($shifts, function ($a, $b) {
            return strcmp($b['shiftDate'] . ($b['checkInIso'] ?? ''), $a['shiftDate'] . ($a['checkInIso'] ?? ''));
        });

        echo json_encode(['success' => true, 'shifts' => array_values($shifts)]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET /api/hierarchy (State -> District -> Hub)
if (($uri === '/api/hierarchy' || $uri === '/hierarchy') && $method === 'GET') {
    try {
        $rows = $pdo->query("SELECT COALESCE(state_name, 'Tamil Nadu') AS stateName, COALESCE(district_name, 'Tiruvannamalai') AS districtName, COALESCE(zone, 'North') AS hubName FROM stations GROUP BY stateName, districtName, hubName ORDER BY stateName, districtName, hubName")->fetchAll();
        $states = [];
        $districtsByState = [];
        $hubsByDistrict = [];
        foreach ($rows as $r) {
            $st = $r['stateName'] ?: 'Tamil Nadu';
            $dt = $r['districtName'] ?: 'Tiruvannamalai';
            $hb = $r['hubName'] ?: 'North';
            $states[$st] = true;
            $districtsByState[$st][$dt] = true;
            $hubsByDistrict[$dt][$hb] = true;
        }
        echo json_encode([
            'success' => true,
            'states' => array_keys($states),
            'districtsByState' => array_map('array_keys', $districtsByState),
            'hubsByDistrict' => array_map('array_keys', $hubsByDistrict),
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET / POST /api/attendance/holidays
if (($uri === '/api/attendance/holidays' || $uri === '/attendance/holidays') && $method === 'GET') {
    try {
        $rows = $pdo->query("SELECT holiday_date AS holidayDate, title, state_name AS stateName FROM holidays ORDER BY holiday_date DESC")->fetchAll();
        echo json_encode(['success' => true, 'holidays' => $rows]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

if (($uri === '/api/attendance/holidays' || $uri === '/attendance/holidays') && $method === 'POST') {
    $data = getJsonBody();
    $hDate = trim($data['holidayDate'] ?? '');
    $title = trim($data['title'] ?? '');
    $state = trim($data['stateName'] ?? 'ALL');
    if (empty($hDate) || empty($title)) {
        http_response_code(400);
        echo json_encode(['error' => 'holidayDate and title are required']);
        exit();
    }
    try {
        $stmt = $pdo->prepare("INSERT INTO holidays (holiday_date, title, state_name) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE title = VALUES(title), state_name = VALUES(state_name)");
        $stmt->execute([$hDate, $title, $state]);
        echo json_encode(['success' => true, 'message' => 'Holiday saved']);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/attendance/correct (Supervisor/Admin/HR manual attendance correction with audit trail)
if (($uri === '/api/attendance/correct' || $uri === '/attendance/correct') && $method === 'POST') {
    $data = getJsonBody();
    $shiftDate = trim($data['shiftDate'] ?? '');
    $empId = trim($data['employeeId'] ?? '');
    $empName = trim($data['employeeName'] ?? '');
    $stationId = trim($data['stationId'] ?? '');
    $origStatus = trim($data['originalStatus'] ?? '');
    $newStatus = strtoupper(trim($data['newStatus'] ?? 'PRESENT'));
    $corrIn = trim($data['correctedCheckIn'] ?? '');
    $corrOut = trim($data['correctedCheckOut'] ?? '');
    $reason = trim($data['reason'] ?? '');
    $byId = trim($data['correctedById'] ?? 'ADMIN');
    $byName = trim($data['correctedByName'] ?? 'Supervisor');

    if (empty($shiftDate) || empty($empId) || empty($reason)) {
        http_response_code(400);
        echo json_encode(['error' => 'shiftDate, employeeId, and reason are required']);
        exit();
    }
    try {
        $corrId = 'CORR-' . time() . '-' . rand(100, 999);
        $stmt = $pdo->prepare("INSERT INTO attendance_corrections (correction_id, shift_date, employee_id, employee_name, station_id, original_status, new_status, corrected_checkin, corrected_checkout, reason, corrected_by_id, corrected_by_name) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)");
        $stmt->execute([$corrId, $shiftDate, $empId, $empName, $stationId, $origStatus, $newStatus, $corrIn ?: null, $corrOut ?: null, $reason, $byId, $byName]);

        logActivityNotification(
            $pdo,
            $byId,
            $byName,
            getCallerHrmsRole(),
            'ALL',
            $stationId,
            $stationId,
            'ATTENDANCE_CORRECTION',
            'Attendance Corrected',
            "$byName corrected $empName ($shiftDate) to $newStatus: $reason",
            'INFO'
        );

        echo json_encode(['success' => true, 'correctionId' => $corrId]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 7. Hourly Deposit Readings Feed (Bottles Received / Packed)
// POST /api/fleet/readings
if (($uri === '/api/fleet/readings' || $uri === '/fleet/readings') && $method === 'POST') {
    $data = getJsonBody();
    $machineId = $data['machineId'] ?? '';
    $employeeId = $data['employeeId'] ?? '';
    $entryType = $data['entryType'] ?? '';
    $cumulativeBilled = (int) ($data['cumulativeBilledCount'] ?? 0);
    $bottlesCollected = (int) ($data['bottlesCollected'] ?? 0);
    $cratesCount = (int) ($data['cratesCount'] ?? 0);
    $vendorName = $data['vendorName'] ?? '';
    $driverOrVehicle = $data['driverOrVehicle'] ?? '';
    $now = date('H:i');

    try {
        $stnStmt = $pdo->prepare("SELECT station_id, machine_code, employee_name FROM stations WHERE station_id = ? OR machine_code = ? LIMIT 1");
        $stnStmt->execute([$machineId, $machineId]);
        $stnRow = $stnStmt->fetch();
        $realStnId = $stnRow['station_id'] ?? $machineId;
        $realMchCode = $stnRow['machine_code'] ?? $machineId;
        $empName = $stnRow['employee_name'] ?? '';
        $clientLogId = trim($data['logId'] ?? '');
        $logId = !empty($clientLogId) ? $clientLogId : ("LOG-" . time() . "-" . rand(100, 999));

        if ($entryType === 'RECEIVED') {
            $stmt = $pdo->prepare("UPDATE stations SET today_bottles_received = today_bottles_received + ? WHERE station_id = ? OR machine_code = ?");
            $stmt->execute([$cumulativeBilled, $machineId, $machineId]);

            $logStmt = $pdo->prepare("INSERT INTO duty_logs (log_id, station_id, machine_code, employee_id, employee_name, entry_type, bottle_count, crate_count, vendor_name, vehicle_or_driver, timestamp) VALUES (?, ?, ?, ?, ?, 'RECEIVED', ?, 0, 'Customer Deposit', 'Machine counter update', ?)");
            $logStmt->execute([$logId, $realStnId, $realMchCode, $employeeId, $empName, $cumulativeBilled, $now]);
        } elseif ($entryType === 'DAMAGED') {
            $reason = trim($data['vendorName'] ?? 'Damaged / Rejected');
            $notes = trim($data['driverOrVehicle'] ?? '');
            $stmt = $pdo->prepare("UPDATE stations SET today_bottles_damaged = today_bottles_damaged + ? WHERE station_id = ? OR machine_code = ?");
            $stmt->execute([$bottlesCollected, $machineId, $machineId]);

            $logStmt = $pdo->prepare("INSERT INTO duty_logs (log_id, station_id, machine_code, employee_id, employee_name, entry_type, bottle_count, crate_count, vendor_name, vehicle_or_driver, timestamp) VALUES (?, ?, ?, ?, ?, 'DAMAGED', ?, 0, ?, ?, ?)");
            $logStmt->execute([$logId, $realStnId, $realMchCode, $employeeId, $empName, $bottlesCollected, $reason, $notes, $now]);
        } else {
            $stmt = $pdo->prepare("UPDATE stations SET today_bottles_packed = today_bottles_packed + ?, today_crates_packed = today_crates_packed + ? WHERE station_id = ? OR machine_code = ?");
            $stmt->execute([$bottlesCollected, $cratesCount, $machineId, $machineId]);

            $logStmt = $pdo->prepare("INSERT INTO duty_logs (log_id, station_id, machine_code, employee_id, employee_name, entry_type, bottle_count, crate_count, vendor_name, vehicle_or_driver, timestamp) VALUES (?, ?, ?, ?, ?, 'PACKED', ?, ?, ?, ?, ?)");
            $logStmt->execute([$logId, $realStnId, $realMchCode, $employeeId, $empName, $bottlesCollected, $cratesCount, $vendorName, $driverOrVehicle, $now]);
        }
        http_response_code(201);
        echo json_encode(['success' => true, 'logId' => $logId, 'message' => 'Deposit reading updated in database']);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 8. Admin Adds Station Location
// POST /api/fleet/station/add
if (($uri === '/api/fleet/station/add' || $uri === '/fleet/station/add') && $method === 'POST') {
    $data = getJsonBody();
    $name = trim($data['name'] ?? '');
    $code = trim($data['code'] ?? '');
    $zone = trim($data['zone'] ?? '');
    if (empty($zone)) {
        $zone = 'North';
    }

    if (empty($name)) {
        http_response_code(400);
        echo json_encode(['error' => 'Station name is required']);
        exit();
    }
    if (!preg_match('/[a-zA-Z\x{0B80}-\x{0BFF}]/u', $name)) {
        http_response_code(400);
        echo json_encode(['error' => 'Station name must include letters (cannot be numbers only)']);
        exit();
    }

    try {
        $countStmt = $pdo->query("SELECT COUNT(*) AS total FROM stations");
        $nextNum = (int) $countStmt->fetch()['total'] + 1;
        $stnId = "STN-" . str_pad($nextNum, 3, "0", STR_PAD_LEFT);
        $stnCode = !empty($code) ? $code : "MCH-NEW-" . str_pad($nextNum, 2, "0", STR_PAD_LEFT);

        $stmt = $pdo->prepare("INSERT INTO stations (station_id, station_name, machine_code, zone, employee_name, is_present, today_bottles_received, today_bottles_packed, today_crates_packed, last_updated_time) VALUES (?, ?, ?, ?, 'Unassigned', FALSE, 0, 0, 0, 'Ready for Shift') ON DUPLICATE KEY UPDATE station_name=VALUES(station_name), zone=VALUES(zone)");
        $stmt->execute([$stnId, $name, $stnCode, $zone]);

        http_response_code(201);
        echo json_encode([
            'success' => true,
            'message' => "Station $name successfully added to $zone Zone",
            'station' => [
                'id' => $stnId,
                'name' => $name,
                'code' => $stnCode,
                'zone' => $zone
            ]
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 8B. Machine Fault Reporting & History
// POST /api/fleet/report-fault
if (($uri === '/api/fleet/report-fault' || $uri === '/fleet/report-fault') && $method === 'POST') {
    $data = getJsonBody();
    $stationId = $data['stationId'] ?? '';
    $stationName = $data['stationName'] ?? '';
    $machineCode = $data['machineCode'] ?? '';
    $reportedByName = $data['reportedByName'] ?? 'Field Worker';
    $reportedById = $data['reportedById'] ?? 'N/A';
    $faultType = $data['faultType'] ?? 'Other';
    $notes = $data['notes'] ?? '';
    $timestamp = $data['timestamp'] ?? date('H:i');

    try {
        $pdo = getDbConnection();
        $pdo->exec("CREATE TABLE IF NOT EXISTS fault_reports (
            id INT AUTO_INCREMENT PRIMARY KEY,
            station_id VARCHAR(50) NOT NULL,
            station_name VARCHAR(150),
            machine_code VARCHAR(50),
            reported_by_name VARCHAR(150),
            reported_by_id VARCHAR(50),
            fault_type VARCHAR(100),
            notes TEXT,
            reported_time VARCHAR(50),
            status VARCHAR(20) DEFAULT 'OPEN',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $stmt = $pdo->prepare("INSERT INTO fault_reports (station_id, station_name, machine_code, reported_by_name, reported_by_id, fault_type, notes, reported_time, status) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'OPEN')");
        $stmt->execute([$stationId, $stationName, $machineCode, $reportedByName, $reportedById, $faultType, $notes, $timestamp]);
        logActivityNotification($pdo, $reportedById, $reportedByName, 'employee', 'ALL', $stationId, $stationName, 'FAULT', "Machine Fault: $faultType", "$stationName ($machineCode) reported by $reportedByName: $notes", 'ALERT');
        echo json_encode(['success' => true, 'message' => 'Fault reported to cloud']);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/fleet/resolve-fault
if (($uri === '/api/fleet/resolve-fault' || $uri === '/fleet/resolve-fault') && $method === 'POST') {
    $data = getJsonBody();
    $stationId = $data['stationId'] ?? '';
    try {
        $pdo = getDbConnection();
        $stmt = $pdo->prepare("UPDATE fault_reports SET status = 'RESOLVED' WHERE station_id = ? AND status = 'OPEN'");
        $stmt->execute([$stationId]);
        echo json_encode(['success' => true, 'message' => 'Fault resolved']);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET /api/fleet/faults
if (($uri === '/api/fleet/faults' || $uri === '/fleet/faults') && $method === 'GET') {
    try {
        $pdo = getDbConnection();
        $pdo->exec("CREATE TABLE IF NOT EXISTS fault_reports (
            id INT AUTO_INCREMENT PRIMARY KEY,
            station_id VARCHAR(50) NOT NULL,
            station_name VARCHAR(150),
            machine_code VARCHAR(50),
            reported_by_name VARCHAR(150),
            reported_by_id VARCHAR(50),
            fault_type VARCHAR(100),
            notes TEXT,
            reported_time VARCHAR(50),
            status VARCHAR(20) DEFAULT 'OPEN',
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )");
        $stmt = $pdo->query("SELECT id, station_id AS stationId, station_name AS stationName, machine_code AS machineCode, reported_by_name AS reportedByName, reported_by_id AS reportedById, fault_type AS faultType, notes, reported_time AS timestamp, status FROM fault_reports ORDER BY id DESC LIMIT 50");
        echo json_encode(['success' => true, 'faults' => $stmt->fetchAll()]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 8C. Employee Daily & Periodic Work Tracks (Today, Weekly, Monthly, Quarterly, Half-Yearly, Yearly, Custom)
// GET /api/employee/daily-work?employeeId=EMP-102&period=today|weekly|monthly|quarterly|half_yearly|yearly|custom
if ((strpos($uri, '/api/employee/daily-work') === 0 || strpos($uri, '/employee/daily-work') === 0) && $method === 'GET') {
    $empId = trim($_GET['employeeId'] ?? '');
    $period = strtolower(trim($_GET['period'] ?? 'today'));
    $startDate = trim($_GET['startDate'] ?? '');
    $endDate = trim($_GET['endDate'] ?? '');
    $daysMap = ['today' => 1, 'weekly' => 7, 'monthly' => 30, '1m' => 30, '2m' => 60, 'quarterly' => 90, '3m' => 90, 'half_yearly' => 180, 'yearly' => 365];
    $days = $daysMap[$period] ?? 1;
    try {
        $pdo = getDbConnection();
        setMysqlIstTimezone($pdo);
        if ($period === 'custom' && !empty($startDate) && !empty($endDate)) {
            $sql = "SELECT id, station_id AS stationId, machine_code AS machineCode, employee_id AS employeeId, entry_type AS entryType, bottle_count AS bottleCount, crate_count AS crateCount, vendor_name AS vendorName, vehicle_or_driver AS details, DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s+05:30') AS createdAt FROM duty_logs WHERE DATE(created_at) BETWEEN ? AND ?";
            $params = [$startDate, $endDate];
        } else {
            $sql = "SELECT id, station_id AS stationId, machine_code AS machineCode, employee_id AS employeeId, entry_type AS entryType, bottle_count AS bottleCount, crate_count AS crateCount, vendor_name AS vendorName, vehicle_or_driver AS details, DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s+05:30') AS createdAt FROM duty_logs WHERE created_at >= DATE_SUB(CURDATE(), INTERVAL ? DAY)";
            $params = [$days - 1];
        }
        if (!empty($empId)) {
            $sql .= " AND employee_id = ?";
            $params[] = $empId;
        }
        $sql .= " ORDER BY id DESC LIMIT 200";
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $logs = $stmt->fetchAll();
        echo json_encode(['success' => true, 'period' => $period, 'logs' => $logs]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 9. Truck Gate Pass Loading
// POST /api/logistics/truck-loading
if (($uri === '/api/logistics/truck-loading' || $uri === '/logistics/truck-loading') && $method === 'POST') {
    $data = getJsonBody();
    $loadingId = "TRK-PASS-" . substr((string) time(), 4);
    $stationId = $data['stationId'] ?? '';
    $machineCode = $data['machineCode'] ?? '';
    $employeeId = $data['employeeId'] ?? '';
    $employeeName = $data['employeeName'] ?? '';
    $vendorName = $data['vendorName'] ?? '';
    $packagesCount = (int) ($data['packagesCount'] ?? 1);
    $totalBottlesLoaded = (int) ($data['totalBottlesLoaded'] ?? 0);
    $truckVehicleNumber = $data['truckVehicleNumber'] ?? '';
    $driverName = $data['driverName'] ?? '';
    $driverMobile = $data['driverMobile'] ?? '';
    $timestamp = date('c');

    try {
        $stmt = $pdo->prepare("INSERT INTO truck_dispatches (loading_id, station_id, machine_code, employee_id, employee_name, vendor_name, packages_count, total_bottles_loaded, truck_vehicle_number, driver_name, driver_mobile, status, timestamp) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'GATE_EXIT_AUTHORIZED', ?)");
        $stmt->execute([$loadingId, $stationId, $machineCode, $employeeId, $employeeName, $vendorName, $packagesCount, $totalBottlesLoaded, $truckVehicleNumber, $driverName, $driverMobile, $timestamp]);

        $dispUpd = $pdo->prepare("UPDATE stations SET today_bottles_dispatched = today_bottles_dispatched + ?, today_crates_dispatched = today_crates_dispatched + ? WHERE station_id = ? OR machine_code = ?");
        $dispUpd->execute([$totalBottlesLoaded, $packagesCount, $stationId, $machineCode]);

        $logId = "LOG-TRK-" . time() . "-" . rand(100, 999);
        $driverSummary = "Driver: $driverName ($truckVehicleNumber)" . (!empty($driverMobile) ? " • $driverMobile" : "");
        $logStmt = $pdo->prepare("INSERT INTO duty_logs (log_id, station_id, machine_code, employee_id, employee_name, entry_type, bottle_count, crate_count, vendor_name, vehicle_or_driver, timestamp) VALUES (?, ?, ?, ?, ?, 'TRUCK_LOADED', ?, ?, ?, ?, ?)");
        $logStmt->execute([$logId, $stationId, $machineCode, $employeeId, $employeeName, $totalBottlesLoaded, $packagesCount, $vendorName, $driverSummary, date('H:i')]);

        http_response_code(201);
        echo json_encode([
            'success' => true,
            'message' => 'Truck package loading verified and Gate Pass created',
            'gatePass' => [
                'loadingId' => $loadingId,
                'truckVehicleNumber' => $truckVehicleNumber,
                'vendorName' => $vendorName,
                'status' => 'GATE_EXIT_AUTHORIZED'
            ]
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 10. Manual Cash Exchange Reconciliation
// POST /api/cash/exchange
if (($uri === '/api/cash/exchange' || $uri === '/cash/exchange') && $method === 'POST') {
    $data = getJsonBody();
    $exchangeId = "EXCH-" . time();
    $stationId = $data['stationId'] ?? '';
    $machineCode = $data['machineCode'] ?? '';
    $employeeId = $data['employeeId'] ?? '';
    $employeeName = $data['employeeName'] ?? '';
    $cashPaid = (float) ($data['cashPaidToCustomer'] ?? 0);
    $bottles = (int) ($data['bottlesCollected'] ?? 0);
    $timestamp = date('c');

    try {
        $stmt = $pdo->prepare("INSERT INTO cash_exchanges (exchange_id, station_id, machine_code, employee_id, employee_name, cash_paid_to_customer, bottles_collected, is_deposited_into_machine, is_digitally_reimbursed, timestamp) VALUES (?, ?, ?, ?, ?, ?, ?, TRUE, FALSE, ?)");
        $stmt->execute([$exchangeId, $stationId, $machineCode, $employeeId, $employeeName, $cashPaid, $bottles, $timestamp]);
        // Cash-paid bottles are already counted in the machine counter (stations.today_bottles_received).

        $logId = "LOG-CSH-" . time() . "-" . rand(100, 999);
        $cashLabel = "Manual Cash: ₹" . number_format($cashPaid, 0, '.', '');
        $cashDetails = "Cash given to customer: ₹" . number_format($cashPaid, 0, '.', '') . " ($bottles btls)";
        $logStmt = $pdo->prepare("INSERT INTO duty_logs (log_id, station_id, machine_code, employee_id, employee_name, entry_type, bottle_count, crate_count, vendor_name, vehicle_or_driver, timestamp) VALUES (?, ?, ?, ?, ?, 'CASH_EXCHANGE', ?, 0, ?, ?, ?)");
        $logStmt->execute([$logId, $stationId, $machineCode, $employeeId, $employeeName, $bottles, $cashLabel, $cashDetails, date('H:i')]);

        http_response_code(201);
        echo json_encode([
            'success' => true,
            'exchangeId' => $exchangeId
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 10B. Fetch Cash Exchanges for Audit Float Reconciliation
// GET /api/cash/list
if (($uri === '/api/cash/list' || $uri === '/cash/list') && $method === 'GET') {
    try {
        $stmt = $pdo->query("SELECT exchange_id AS id, station_id AS stationId, machine_code AS machineCode, employee_id AS employeeId, employee_name AS employeeName, cash_paid_to_customer AS cashPaidToCustomer, bottles_collected AS bottlesCollected, is_deposited_into_machine AS isDepositedIntoMachine, is_digitally_reimbursed AS isDigitallyReimbursed, timestamp FROM cash_exchanges ORDER BY id DESC LIMIT 100");
        echo json_encode(['success' => true, 'exchanges' => $stmt->fetchAll()]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 10B-2. Mark Cash Exchange as Settled / Reimbursed (Manager / Admin)
// POST /api/cash/settle
if (($uri === '/api/cash/settle' || $uri === '/cash/settle') && $method === 'POST') {
    $data = getJsonBody();
    $exchangeId = trim($data['exchangeId'] ?? '');
    if (empty($exchangeId)) {
        http_response_code(400);
        echo json_encode(['error' => 'exchangeId is required']);
        exit();
    }
    try {
        $stmt = $pdo->prepare("UPDATE cash_exchanges SET is_digitally_reimbursed = TRUE WHERE exchange_id = ?");
        $stmt->execute([$exchangeId]);
        echo json_encode(['success' => true, 'exchangeId' => $exchangeId]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 10C. End-of-Day Reset Today's Station Counters (Manager / Admin Only)
// POST /api/fleet/reset-daily-counters
if (($uri === '/api/fleet/reset-daily-counters' || $uri === '/fleet/reset-daily-counters') && $method === 'POST') {
    if (getCallerHrmsRole() === 'supervisor') {
        http_response_code(403);
        echo json_encode(['error' => 'Only Managers or Admins can reset daily counters']);
        exit();
    }
    try {
        $pdo->exec("UPDATE stations SET today_bottles_received = 0, today_bottles_packed = 0, today_crates_packed = 0, today_bottles_damaged = 0, today_bottles_dispatched = 0, today_crates_dispatched = 0, missed_checkout = FALSE, last_updated_time = 'Ready for Shift'");
        echo json_encode(['success' => true, 'message' => 'Daily station counters reset cleanly. Historical logs preserved.']);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 10D. Authenticated Login Token Check
// POST /api/auth/login
if (($uri === '/api/auth/login' || $uri === '/auth/login') && $method === 'POST') {
    $data = getJsonBody();
    $identifier = trim($data['identifier'] ?? '');
    $password = trim($data['password'] ?? '');
    try {
        $stmt = $pdo->prepare("SELECT employee_id, full_name, mobile_number, email, password, role, is_temporary_password, assigned_station_id, assigned_station_name FROM employees WHERE employee_id = ? OR mobile_number = ? OR email = ? LIMIT 1");
        $stmt->execute([$identifier, $identifier, $identifier]);
        $user = $stmt->fetch();
        if ($user && ($user['password'] === $password || password_verify($password, $user['password']))) {
            $token = generateSessionToken($user['employee_id'], $user['role']);
            unset($user['password']);
            echo json_encode(['success' => true, 'token' => $token, 'user' => $user]);
        } else {
            http_response_code(401);
            echo json_encode(['success' => false, 'error' => 'Invalid credentials']);
        }
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 11. Field Operator GPS Location Ping
// POST /api/attendance/location-ping
if (($uri === '/api/attendance/location-ping' || $uri === '/attendance/location-ping') && $method === 'POST') {
    $data = getJsonBody();
    $employeeId = trim($data['employeeId'] ?? '');
    $employeeName = trim($data['employeeName'] ?? '');
    $stationId = trim($data['stationId'] ?? '');
    $latitude = isset($data['latitude']) ? (float) $data['latitude'] : null;
    $longitude = isset($data['longitude']) ? (float) $data['longitude'] : null;
    $eventType = trim($data['eventType'] ?? 'PING');
    $istPretty = date('d M Y, h:i A') . ' IST';

    if (empty($employeeId) || $latitude === null || $longitude === null) {
        http_response_code(400);
        echo json_encode(['error' => 'employeeId, latitude, and longitude are required']);
        exit();
    }

    try {
        $stnStmt = $pdo->prepare("SELECT station_id, COALESCE(zone, 'North') AS zone FROM stations WHERE station_id = ? LIMIT 1");
        $stnStmt->execute([$stationId]);
        $stnRow = $stnStmt->fetch();
        $zone = $stnRow['zone'] ?? 'North';

        $upd = $pdo->prepare("UPDATE stations SET checkin_latitude = ?, checkin_longitude = ?, last_gps_at = ? WHERE station_id = ?");
        $upd->execute([$latitude, $longitude, $istPretty, $stationId]);

        $ins = $pdo->prepare("INSERT INTO operator_location_logs (employee_id, employee_name, station_id, zone, latitude, longitude, event_type, logged_time) VALUES (?, ?, ?, ?, ?, ?, ?, ?)");
        $ins->execute([$employeeId, $employeeName, $stationId, $zone, $latitude, $longitude, $eventType, $istPretty]);

        echo json_encode(['success' => true, 'loggedTime' => $istPretty]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET /api/attendance/location-logs
if ((strpos($uri, '/api/attendance/location-logs') === 0 || strpos($uri, '/attendance/location-logs') === 0) && $method === 'GET') {
    $empId = trim($_GET['employeeId'] ?? '');
    $zoneFilter = trim($_GET['zone'] ?? '');
    $dateFilter = trim($_GET['date'] ?? '');
    try {
        $sql = "SELECT id, employee_id AS employeeId, employee_name AS employeeName, station_id AS stationId, zone, latitude, longitude, event_type AS eventType, logged_time AS loggedTime, DATE(created_at) AS logDate FROM operator_location_logs WHERE 1=1";
        $params = [];
        if (!empty($empId)) {
            $sql .= " AND employee_id = ?";
            $params[] = $empId;
        }
        if (!empty($zoneFilter) && strtoupper($zoneFilter) !== 'ALL') {
            $sql .= " AND zone = ?";
            $params[] = $zoneFilter;
        }
        if (!empty($dateFilter)) {
            $sql .= " AND DATE(created_at) = ?";
            $params[] = $dateFilter;
        }
        $sql .= " ORDER BY id ASC LIMIT 500";
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $logsAsc = $stmt->fetchAll();

        $distanceByEmp = [];
        $prevByEmp = [];
        foreach ($logsAsc as $row) {
            $eid = $row['employeeId'];
            $lat = (float) $row['latitude'];
            $lon = (float) $row['longitude'];
            if (!isset($distanceByEmp[$eid])) {
                $distanceByEmp[$eid] = 0.0;
            }
            if (isset($prevByEmp[$eid])) {
                $pLat = deg2rad($prevByEmp[$eid]['lat']);
                $pLon = deg2rad($prevByEmp[$eid]['lon']);
                $cLat = deg2rad($lat);
                $cLon = deg2rad($lon);
                $dLat = $cLat - $pLat;
                $dLon = $cLon - $pLon;
                $a = sin($dLat / 2) * sin($dLat / 2) + cos($pLat) * cos($cLat) * sin($dLon / 2) * sin($dLon / 2);
                $distKm = 6371.0 * 2 * atan2(sqrt($a), sqrt(1 - $a));
                if ($distKm >= 0.01 && $distKm < 200) {
                    $distanceByEmp[$eid] += $distKm;
                }
            }
            $prevByEmp[$eid] = ['lat' => $lat, 'lon' => $lon];
        }
        foreach ($distanceByEmp as $k => $v) {
            $distanceByEmp[$k] = round($v, 2);
        }

        $logsDesc = array_reverse($logsAsc);
        echo json_encode([
            'success' => true,
            'logs' => array_slice($logsDesc, 0, 150),
            'distanceKmByEmployee' => $distanceByEmp,
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/attendance/gps-alert (GPS off or out-of-area alert)
if (($uri === '/api/attendance/gps-alert' || $uri === '/attendance/gps-alert') && $method === 'POST') {
    $data = getJsonBody();
    $empId = trim($data['employeeId'] ?? '');
    $empName = trim($data['employeeName'] ?? '');
    $stationId = trim($data['stationId'] ?? '');
    $zone = trim($data['zone'] ?? 'North');
    $alertType = strtoupper(trim($data['alertType'] ?? 'GPS_OFF'));
    $details = trim($data['details'] ?? 'Location services disabled during active shift.');
    try {
        logActivityNotification(
            $pdo,
            $empId,
            $empName,
            'employee',
            $zone,
            $stationId,
            $stationId,
            'GPS_ALERT',
            $alertType === 'OUT_OF_AREA' ? 'Out of Assigned Area' : 'GPS Switched Off',
            "$empName ($stationId): $details",
            'ALERT'
        );
        echo json_encode(['success' => true]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/notifications/fcm-register
if (($uri === '/api/notifications/fcm-register' || $uri === '/notifications/fcm-register') && $method === 'POST') {
    $data = getJsonBody();
    $empId = trim($data['employeeId'] ?? '');
    $token = trim($data['fcmToken'] ?? '');
    $platform = trim($data['platform'] ?? 'android');
    if (empty($empId) || empty($token)) {
        http_response_code(400);
        echo json_encode(['error' => 'employeeId and fcmToken are required']);
        exit();
    }
    try {
        $pdo->exec("CREATE TABLE IF NOT EXISTS fcm_tokens (
            id INT AUTO_INCREMENT PRIMARY KEY,
            employee_id VARCHAR(50) UNIQUE NOT NULL,
            fcm_token TEXT NOT NULL,
            platform VARCHAR(30) DEFAULT 'android',
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        )");
        $stmt = $pdo->prepare("INSERT INTO fcm_tokens (employee_id, fcm_token, platform) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE fcm_token = VALUES(fcm_token), platform = VALUES(platform)");
        $stmt->execute([$empId, $token, $platform]);
        echo json_encode(['success' => true]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET /api/reports/export (Excel-compatible CSV download)
if ((strpos($uri, '/api/reports/export') === 0 || strpos($uri, '/reports/export') === 0) && $method === 'GET') {
    $type = strtolower(trim($_GET['type'] ?? 'fleet'));
    try {
        header('Content-Type: text/csv; charset=utf-8');
        header('Content-Disposition: attachment; filename="kvm_wfm_' . $type . '_' . date('Ymd') . '.csv"');
        $out = fopen('php://output', 'w');
        if ($type === 'fleet') {
            fputcsv($out, ['Station ID', 'Station Name', 'Machine Code', 'State', 'District', 'Hub', 'Operator', 'Present', 'Bottles Received', 'Bottles Packed', 'Crates Packed', 'Last Updated']);
            $rows = $pdo->query("SELECT station_id, station_name, machine_code, COALESCE(state_name,'Tamil Nadu'), COALESCE(district_name,'Tiruvannamalai'), COALESCE(zone,'North'), employee_name, is_present, today_bottles_received, today_bottles_packed, today_crates_packed, last_updated_time FROM stations ORDER BY id ASC")->fetchAll(PDO::FETCH_NUM);
            foreach ($rows as $r) {
                fputcsv($out, $r);
            }
        } else {
            fputcsv($out, ['Log ID', 'Station ID', 'Employee ID', 'Employee Name', 'Entry Type', 'Bottles', 'Crates', 'Details', 'Timestamp']);
            $rows = $pdo->query("SELECT log_id, station_id, employee_id, employee_name, entry_type, bottle_count, crate_count, vehicle_or_driver, timestamp FROM duty_logs ORDER BY id DESC LIMIT 500")->fetchAll(PDO::FETCH_NUM);
            foreach ($rows as $r) {
                fputcsv($out, $r);
            }
        }
        fclose($out);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 12. Leave Management (Employee & Supervisor Apply, Zonal/Manager Review)
// POST /api/leave/apply
if (($uri === '/api/leave/apply' || $uri === '/leave/apply') && $method === 'POST') {
    $data = getJsonBody();
    $employeeId = trim($data['employeeId'] ?? '');
    $employeeName = trim($data['employeeName'] ?? '');
    $role = strtolower(trim($data['role'] ?? 'employee'));
    $zone = trim($data['zone'] ?? 'North');
    $stationId = trim($data['stationId'] ?? '');
    $stationName = trim($data['stationName'] ?? '');
    $leaveType = trim($data['leaveType'] ?? 'Casual Leave');
    $startDate = trim($data['startDate'] ?? '');
    $endDate = trim($data['endDate'] ?? '');
    $totalDays = (float) ($data['totalDays'] ?? 1.0);
    $reason = trim($data['reason'] ?? '');

    if (empty($employeeId) || empty($startDate) || empty($endDate) || empty($reason)) {
        http_response_code(400);
        echo json_encode(['error' => 'Employee, start date, end date, and reason are required']);
        exit();
    }
    if ($endDate < $startDate) {
        http_response_code(400);
        echo json_encode(['error' => 'End date cannot be before start date']);
        exit();
    }

    try {
        // Prevent overlapping PENDING or APPROVED leave for the same employee
        $ovStmt = $pdo->prepare("SELECT leave_id FROM leave_requests WHERE employee_id = ? AND status IN ('PENDING', 'APPROVED') AND NOT (end_date < ? OR start_date > ?) LIMIT 1");
        $ovStmt->execute([$employeeId, $startDate, $endDate]);
        if ($ovStmt->fetch()) {
            http_response_code(409);
            echo json_encode(['success' => false, 'error' => 'You already have an active/pending leave request overlapping these dates']);
            exit();
        }

        $leaveId = "LVE-" . time() . "-" . rand(10, 99);
        $stmt = $pdo->prepare("INSERT INTO leave_requests (leave_id, employee_id, employee_name, role, zone, station_id, station_name, leave_type, start_date, end_date, total_days, reason, status) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'PENDING')");
        $stmt->execute([$leaveId, $employeeId, $employeeName, $role, $zone, $stationId, $stationName, $leaveType, $startDate, $endDate, $totalDays, $reason]);

        logActivityNotification(
            $pdo,
            $employeeId,
            $employeeName,
            $role,
            $zone,
            $stationId,
            $stationName ?: "$zone Zone",
            'LEAVE',
            "Leave Requested ($leaveType)",
            "$employeeName ($role) applied for $totalDays day(s): $startDate to $endDate — $reason",
            'WARNING'
        );

        http_response_code(201);
        echo json_encode(['success' => true, 'leaveId' => $leaveId]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET /api/leave/list
if ((strpos($uri, '/api/leave/list') === 0 || strpos($uri, '/leave/list') === 0) && $method === 'GET') {
    $empId = trim($_GET['employeeId'] ?? '');
    $zone = trim($_GET['zone'] ?? '');
    $status = strtoupper(trim($_GET['status'] ?? ''));

    try {
        $sql = "SELECT leave_id AS leaveId, employee_id AS employeeId, employee_name AS employeeName, role, zone, station_id AS stationId, station_name AS stationName, leave_type AS leaveType, start_date AS startDate, end_date AS endDate, total_days AS totalDays, reason, status, reviewed_by_id AS reviewedById, reviewed_by_name AS reviewedByName, review_note AS reviewNote, DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s+05:30') AS createdAt FROM leave_requests WHERE 1=1";
        $params = [];
        if (!empty($empId)) {
            $sql .= " AND employee_id = ?";
            $params[] = $empId;
        }
        if (!empty($zone) && strtoupper($zone) !== 'ALL') {
            $zones = parseHubList($zone);
            if (!empty($zones)) {
                $placeholders = implode(',', array_fill(0, count($zones), '?'));
                $sql .= " AND zone IN ($placeholders)";
                foreach ($zones as $zItem) {
                    $params[] = $zItem;
                }
            }
        }
        if (!empty($status) && $status !== 'ALL') {
            $sql .= " AND status = ?";
            $params[] = $status;
        }
        $sql .= " ORDER BY id DESC LIMIT 150";
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        echo json_encode(['success' => true, 'leaves' => $stmt->fetchAll()]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET /api/leaves/monthly-summary
if (($uri === '/api/leaves/monthly-summary' || $uri === '/leaves/monthly-summary') && $method === 'GET') {
    $month = trim($_GET['month'] ?? date('Y-m'));
    if (!preg_match('/^\d{4}-\d{2}$/', $month)) {
        $month = date('Y-m');
    }
    $empId = trim($_GET['employeeId'] ?? '');
    $zoneFilter = trim($_GET['zone'] ?? '');
    $monthlyQuota = max(1, (int) ($_GET['quota'] ?? 2));

    $monthStart = $month . '-01';
    $monthEnd = date('Y-m-t', strtotime($monthStart));
    $daysInMonth = (int) date('t', strtotime($monthStart));

    try {
        $empSql = "SELECT e.employee_id AS employeeId, e.full_name AS fullName, e.role, COALESCE(e.assigned_zone, 'North') AS zone, COALESCE(s.station_name, '') AS stationName FROM employees e LEFT JOIN stations s ON e.employee_id = s.employee_id WHERE e.employee_id != 'ADMIN-01'";
        $empParams = [];
        if (!empty($empId)) {
            $empSql .= " AND e.employee_id = ?";
            $empParams[] = $empId;
        }
        if (!empty($zoneFilter) && strtoupper($zoneFilter) !== 'ALL') {
            $zones = parseHubList($zoneFilter);
            if (!empty($zones)) {
                $placeholders = implode(',', array_fill(0, count($zones), '?'));
                $empSql .= " AND COALESCE(e.assigned_zone, 'North') IN ($placeholders)";
                foreach ($zones as $zItem) {
                    $empParams[] = $zItem;
                }
            }
        }
        $empSql .= " ORDER BY e.full_name ASC";
        $eStmt = $pdo->prepare($empSql);
        $eStmt->execute($empParams);
        $empRows = $eStmt->fetchAll();

        $lStmt = $pdo->prepare("SELECT employee_id, leave_type, start_date, end_date, status FROM leave_requests WHERE NOT (end_date < ? OR start_date > ?)");
        $lStmt->execute([$monthStart, $monthEnd]);
        $leaveRows = $lStmt->fetchAll();

        $pStmt = $pdo->prepare("SELECT DISTINCT employee_id, DATE(created_at) AS shift_date FROM duty_logs WHERE entry_type = 'SHIFT_CHECKIN' AND DATE(created_at) BETWEEN ? AND ?");
        $pStmt->execute([$monthStart, $monthEnd]);
        $presentMap = [];
        foreach ($pStmt->fetchAll() as $pr) {
            $presentMap[$pr['employee_id']][$pr['shift_date']] = true;
        }

        $summary = [];
        foreach ($empRows as $emp) {
            $eId = $emp['employeeId'];
            $calendar = [];
            $approvedDays = 0;
            $pendingDays = 0;
            $casualDays = 0;
            $sickDays = 0;
            $emergencyDays = 0;
            $earnedDays = 0;

            if (isset($presentMap[$eId])) {
                foreach (array_keys($presentMap[$eId]) as $pDate) {
                    $calendar[$pDate] = 'PRESENT';
                }
            }

            foreach ($leaveRows as $lr) {
                if ($lr['employee_id'] !== $eId) continue;
                $st = strtoupper($lr['status']);
                if ($st !== 'APPROVED' && $st !== 'PENDING') continue;

                $curTs = max(strtotime($monthStart), strtotime($lr['start_date']));
                $endTs = min(strtotime($monthEnd), strtotime($lr['end_date']));
                while ($curTs <= $endTs) {
                    $dStr = date('Y-m-d', $curTs);
                    if ($st === 'APPROVED') {
                        $calendar[$dStr] = 'APPROVED_LEAVE';
                        $approvedDays++;
                        $lType = strtolower($lr['leave_type']);
                        if (strpos($lType, 'casual') !== false) $casualDays++;
                        elseif (strpos($lType, 'sick') !== false) $sickDays++;
                        elseif (strpos($lType, 'emergency') !== false) $emergencyDays++;
                        else $earnedDays++;
                    } elseif (!isset($calendar[$dStr])) {
                        $calendar[$dStr] = 'PENDING_LEAVE';
                        $pendingDays++;
                    }
                    $curTs = strtotime('+1 day', $curTs);
                }
            }

            $presentDays = isset($presentMap[$eId]) ? count($presentMap[$eId]) : 0;
            $remaining = max(0, $monthlyQuota - $approvedDays);
            $excessLop = max(0, $approvedDays - $monthlyQuota);

            $summary[] = [
                'employeeId' => $eId,
                'fullName' => $emp['fullName'],
                'role' => $emp['role'],
                'zone' => $emp['zone'],
                'stationName' => $emp['stationName'],
                'presentDays' => $presentDays,
                'approvedLeaveDays' => $approvedDays,
                'pendingLeaveDays' => $pendingDays,
                'casualDays' => $casualDays,
                'sickDays' => $sickDays,
                'emergencyDays' => $emergencyDays,
                'earnedDays' => $earnedDays,
                'monthlyQuota' => $monthlyQuota,
                'remainingBalance' => $remaining,
                'excessLopDays' => $excessLop,
                'dailyCalendar' => $calendar,
            ];
        }

        echo json_encode([
            'success' => true,
            'month' => $month,
            'daysInMonth' => $daysInMonth,
            'monthlyQuota' => $monthlyQuota,
            'employees' => $summary,
        ]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/leave/review
if (($uri === '/api/leave/review' || $uri === '/leave/review') && $method === 'POST') {
    $data = getJsonBody();
    $leaveId = trim($data['leaveId'] ?? '');
    $status = strtoupper(trim($data['status'] ?? ''));
    $reviewerId = trim($data['reviewerId'] ?? '');
    $reviewerName = trim($data['reviewerName'] ?? '');
    $reviewerRole = strtolower(trim($data['reviewerRole'] ?? getCallerHrmsRole()));
    $reviewNote = trim($data['reviewNote'] ?? '');

    if (empty($leaveId) || !in_array($status, ['APPROVED', 'REJECTED'])) {
        http_response_code(400);
        echo json_encode(['error' => 'Valid leaveId and status (APPROVED/REJECTED) required']);
        exit();
    }

    try {
        $lStmt = $pdo->prepare("SELECT * FROM leave_requests WHERE leave_id = ? LIMIT 1");
        $lStmt->execute([$leaveId]);
        $leaveRow = $lStmt->fetch();
        if (!$leaveRow) {
            http_response_code(404);
            echo json_encode(['error' => 'Leave request not found']);
            exit();
        }
        if ($reviewerRole === 'supervisor' && ($leaveRow['role'] === 'supervisor' || $leaveRow['employee_id'] === $reviewerId)) {
            http_response_code(403);
            echo json_encode(['error' => 'Supervisors cannot approve/reject supervisor or self leave requests']);
            exit();
        }

        $upd = $pdo->prepare("UPDATE leave_requests SET status = ?, reviewed_by_id = ?, reviewed_by_name = ?, review_note = ? WHERE leave_id = ?");
        $upd->execute([$status, $reviewerId, $reviewerName, $reviewNote, $leaveId]);

        logActivityNotification(
            $pdo,
            $reviewerId ?: 'ADMIN',
            $reviewerName ?: 'Supervisor/Manager',
            $reviewerRole,
            $leaveRow['zone'] ?? 'ALL',
            $leaveRow['station_id'] ?? '',
            $leaveRow['station_name'] ?? '',
            'SUPERVISOR_ACTION',
            "Leave $status",
            "$reviewerName marked {$leaveRow['employee_name']}'s leave ({$leaveRow['start_date']}) as $status",
            'INFO'
        );

        echo json_encode(['success' => true, 'leaveId' => $leaveId, 'status' => $status]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 13. Customer Feedback & Vending Machine Complaints
// POST /api/feedback/submit
if (($uri === '/api/feedback/submit' || $uri === '/feedback/submit') && $method === 'POST') {
    $data = getJsonBody();
    $stationId = trim($data['stationId'] ?? '');
    $stationName = trim($data['stationName'] ?? '');
    $machineCode = trim($data['machineCode'] ?? '');
    $zone = trim($data['zone'] ?? 'North');
    $employeeId = trim($data['employeeId'] ?? '');
    $employeeName = trim($data['employeeName'] ?? '');
    $feedbackType = strtoupper(trim($data['feedbackType'] ?? 'COMPLAINT'));
    $category = trim($data['category'] ?? 'Machine Sensor / Jam');
    $severity = strtoupper(trim($data['severity'] ?? 'MEDIUM'));
    $customerName = trim($data['customerName'] ?? '');
    $customerMobile = trim($data['customerMobile'] ?? '');
    $notes = trim($data['notes'] ?? '');

    if (empty($notes) || empty($stationId)) {
        http_response_code(400);
        echo json_encode(['error' => 'Station and complaint/feedback notes are required']);
        exit();
    }

    try {
        $fbId = "FDB-" . time() . "-" . rand(10, 99);
        $stmt = $pdo->prepare("INSERT INTO customer_feedbacks (feedback_id, station_id, station_name, machine_code, zone, employee_id, employee_name, feedback_type, category, severity, customer_name, customer_mobile, notes, status) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'OPEN')");
        $stmt->execute([$fbId, $stationId, $stationName, $machineCode, $zone, $employeeId, $employeeName, $feedbackType, $category, $severity, $customerName, $customerMobile, $notes]);

        logActivityNotification(
            $pdo,
            $employeeId,
            $employeeName,
            'employee',
            $zone,
            $stationId,
            $stationName,
            'COMPLAINT',
            $feedbackType === 'FEEDBACK' ? "Customer Feedback ($category)" : "Customer Complaint ($severity)",
            "$stationName ($machineCode): $notes" . (!empty($customerName) ? " — Customer: $customerName $customerMobile" : ''),
            $feedbackType === 'FEEDBACK' ? 'INFO' : ($severity === 'HIGH' ? 'ALERT' : 'WARNING')
        );

        http_response_code(201);
        echo json_encode(['success' => true, 'feedbackId' => $fbId]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// GET /api/feedback/list
if ((strpos($uri, '/api/feedback/list') === 0 || strpos($uri, '/feedback/list') === 0) && $method === 'GET') {
    $zone = trim($_GET['zone'] ?? '');
    try {
        $sql = "SELECT feedback_id AS feedbackId, station_id AS stationId, station_name AS stationName, machine_code AS machineCode, zone, employee_id AS employeeId, employee_name AS employeeName, feedback_type AS feedbackType, category, severity, customer_name AS customerName, customer_mobile AS customerMobile, notes, status, resolved_by AS resolvedBy, resolution_note AS resolutionNote, DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s+05:30') AS createdAt FROM customer_feedbacks WHERE 1=1";
        $params = [];
        if (!empty($zone) && strtoupper($zone) !== 'ALL') {
            $zones = parseHubList($zone);
            if (!empty($zones)) {
                $placeholders = implode(',', array_fill(0, count($zones), '?'));
                $sql .= " AND zone IN ($placeholders)";
                foreach ($zones as $zItem) {
                    $params[] = $zItem;
                }
            }
        }
        $sql .= " ORDER BY id DESC LIMIT 150";
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        echo json_encode(['success' => true, 'feedbacks' => $stmt->fetchAll()]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/feedback/resolve
if (($uri === '/api/feedback/resolve' || $uri === '/feedback/resolve') && $method === 'POST') {
    $data = getJsonBody();
    $feedbackId = trim($data['feedbackId'] ?? '');
    $resolvedBy = trim($data['resolvedBy'] ?? 'Supervisor');
    $resolutionNote = trim($data['resolutionNote'] ?? 'Resolved');
    $zone = trim($data['zone'] ?? 'ALL');

    if (empty($feedbackId)) {
        http_response_code(400);
        echo json_encode(['error' => 'feedbackId is required']);
        exit();
    }
    try {
        $stmt = $pdo->prepare("UPDATE customer_feedbacks SET status = 'RESOLVED', resolved_by = ?, resolution_note = ? WHERE feedback_id = ?");
        $stmt->execute([$resolvedBy, $resolutionNote, $feedbackId]);
        logActivityNotification($pdo, 'SUP', $resolvedBy, 'supervisor', $zone, '', '', 'SUPERVISOR_ACTION', "Complaint Resolved", "$resolvedBy resolved complaint $feedbackId: $resolutionNote", 'INFO');
        echo json_encode(['success' => true, 'feedbackId' => $feedbackId]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 14. Unified Activity & Alert Notifications Feed
// GET /api/notifications/feed
if ((strpos($uri, '/api/notifications/feed') === 0 || strpos($uri, '/notifications/feed') === 0) && $method === 'GET') {
    $zone = trim($_GET['zone'] ?? '');
    try {
        $sql = "SELECT notif_id AS notifId, actor_id AS actorId, actor_name AS actorName, actor_role AS actorRole, zone, station_id AS stationId, station_name AS stationName, category, title, message, severity, latitude, longitude, DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%s+05:30') AS createdAt FROM activity_notifications WHERE 1=1";
        $params = [];
        if (!empty($zone) && strtoupper($zone) !== 'ALL') {
            $zones = parseHubList($zone);
            if (!empty($zones)) {
                $placeholders = implode(',', array_fill(0, count($zones), '?'));
                $sql .= " AND (zone IN ($placeholders) OR zone = 'ALL')";
                foreach ($zones as $zItem) {
                    $params[] = $zItem;
                }
            }
        }
        $sql .= " ORDER BY id DESC LIMIT 120";
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $items = $stmt->fetchAll();
        foreach ($items as &$it) {
            $it['latitude'] = $it['latitude'] !== null ? (float) $it['latitude'] : null;
            $it['longitude'] = $it['longitude'] !== null ? (float) $it['longitude'] : null;
        }
        echo json_encode(['success' => true, 'notifications' => $items]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 15. Dynamic Hubs / Zonal Areas CRUD (Admin & Manager Only for writes)
// GET /api/hubs/list
if (($uri === '/api/hubs/list' || $uri === '/hubs/list') && $method === 'GET') {
    try {
        $stmt = $pdo->query("
            SELECT h.hub_id AS hubId, h.hub_name AS hubName, h.description,
                   (SELECT COUNT(*) FROM stations s WHERE LOWER(s.zone) = LOWER(h.hub_name)) AS stationCount
            FROM hubs h ORDER BY h.id ASC
        ");
        $rows = $stmt->fetchAll();
        $supRows = $pdo->query("SELECT assigned_zone FROM employees WHERE role = 'supervisor'")->fetchAll();
        foreach ($rows as &$r) {
            $r['stationCount'] = (int) $r['stationCount'];
            $supCount = 0;
            $targetLower = strtolower(trim($r['hubName']));
            foreach ($supRows as $sr) {
                foreach (parseHubList($sr['assigned_zone'] ?? '') as $tok) {
                    if (strtolower($tok) === $targetLower) {
                        $supCount++;
                        break;
                    }
                }
            }
            $r['supervisorCount'] = $supCount;
        }
        echo json_encode(['success' => true, 'hubs' => $rows]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/hubs/create
if (($uri === '/api/hubs/create' || $uri === '/hubs/create') && $method === 'POST') {
    if (getCallerHrmsRole() === 'supervisor') {
        http_response_code(403);
        echo json_encode(['error' => 'Only Managers or Admin can create Hubs']);
        exit();
    }
    $data = getJsonBody();
    $hubName = trim($data['hubName'] ?? '');
    $description = trim($data['description'] ?? '');
    if (empty($hubName) || !preg_match('/[a-zA-Z\x{0B80}-\x{0BFF}]/u', $hubName)) {
        http_response_code(400);
        echo json_encode(['error' => 'Hub name is required and must contain letters']);
        exit();
    }
    try {
        $dup = $pdo->prepare("SELECT hub_id FROM hubs WHERE LOWER(hub_name) = LOWER(?)");
        $dup->execute([$hubName]);
        if ($dup->fetch()) {
            http_response_code(409);
            echo json_encode(['error' => "Hub '$hubName' already exists"]);
            exit();
        }
        $hubId = "HUB-" . time() . "-" . rand(10, 99);
        $ins = $pdo->prepare("INSERT INTO hubs (hub_id, hub_name, description) VALUES (?, ?, ?)");
        $ins->execute([$hubId, $hubName, $description ?: 'Operational Hub']);
        echo json_encode(['success' => true, 'hub' => ['hubId' => $hubId, 'hubName' => $hubName, 'description' => $description]]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/hubs/update
if (($uri === '/api/hubs/update' || $uri === '/hubs/update') && $method === 'POST') {
    if (getCallerHrmsRole() === 'supervisor') {
        http_response_code(403);
        echo json_encode(['error' => 'Only Managers or Admin can rename Hubs']);
        exit();
    }
    $data = getJsonBody();
    $hubId = trim($data['hubId'] ?? '');
    $oldName = trim($data['oldName'] ?? '');
    $newName = trim($data['newName'] ?? '');
    $description = trim($data['description'] ?? '');
    if (empty($newName) || !preg_match('/[a-zA-Z\x{0B80}-\x{0BFF}]/u', $newName)) {
        http_response_code(400);
        echo json_encode(['error' => 'New Hub name must contain letters']);
        exit();
    }
    try {
        $pdo->beginTransaction();
        if (!empty($hubId)) {
            $curStmt = $pdo->prepare("SELECT hub_name FROM hubs WHERE hub_id = ?");
            $curStmt->execute([$hubId]);
            $cur = $curStmt->fetch();
            if ($cur) $oldName = $cur['hub_name'];
        }
        $dup = $pdo->prepare("SELECT hub_id FROM hubs WHERE LOWER(hub_name) = LOWER(?) AND hub_id != ?");
        $dup->execute([$newName, $hubId]);
        if ($dup->fetch()) {
            $pdo->rollBack();
            http_response_code(409);
            echo json_encode(['error' => "Another Hub named '$newName' already exists"]);
            exit();
        }
        $descParam = ($description !== '') ? $description : null;
        $upd = $pdo->prepare("UPDATE hubs SET hub_name = ?, description = COALESCE(?, description) WHERE hub_id = ? OR LOWER(hub_name) = LOWER(?)");
        $upd->execute([$newName, $descParam, $hubId, $oldName]);
        if (!empty($oldName)) {
            $pdo->prepare("UPDATE stations SET zone = ? WHERE LOWER(zone) = LOWER(?)")->execute([$newName, $oldName]);
            $pdo->prepare("UPDATE leave_requests SET zone = ? WHERE LOWER(zone) = LOWER(?)")->execute([$newName, $oldName]);
            $pdo->prepare("UPDATE customer_feedbacks SET zone = ? WHERE LOWER(zone) = LOWER(?)")->execute([$newName, $oldName]);
            $pdo->prepare("UPDATE activity_notifications SET zone = ? WHERE LOWER(zone) = LOWER(?)")->execute([$newName, $oldName]);
            $empRows = $pdo->query("SELECT employee_id, role, assigned_zone FROM employees WHERE role != 'admin'")->fetchAll();
            $empUpd = $pdo->prepare("UPDATE employees SET assigned_zone = ?, assigned_station_name = CASE WHEN role = 'supervisor' THEN ? ELSE assigned_station_name END WHERE employee_id = ?");
            foreach ($empRows as $er) {
                $tokens = parseHubList($er['assigned_zone'] ?? '');
                $changed = false;
                foreach ($tokens as &$tk) {
                    if (strtolower($tk) === strtolower($oldName)) {
                        $tk = $newName;
                        $changed = true;
                    }
                }
                if ($changed) {
                    $joined = implode(', ', array_unique($tokens));
                    $empUpd->execute([$joined, "Hubs: $joined", $er['employee_id']]);
                }
            }
        }
        $pdo->commit();
        echo json_encode(['success' => true, 'oldName' => $oldName, 'newName' => $newName]);
    } catch (PDOException $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/hubs/delete
if (($uri === '/api/hubs/delete' || $uri === '/hubs/delete') && $method === 'POST') {
    if (getCallerHrmsRole() === 'supervisor') {
        http_response_code(403);
        echo json_encode(['error' => 'Only Managers or Admin can delete Hubs']);
        exit();
    }
    $data = getJsonBody();
    $hubId = trim($data['hubId'] ?? '');
    $hubName = trim($data['hubName'] ?? '');
    $reassignTo = trim($data['reassignToHub'] ?? 'Unassigned');
    try {
        $pdo->beginTransaction();
        if (!empty($hubId)) {
            $curStmt = $pdo->prepare("SELECT hub_name FROM hubs WHERE hub_id = ?");
            $curStmt->execute([$hubId]);
            $cur = $curStmt->fetch();
            if ($cur) $hubName = $cur['hub_name'];
        }
        $pdo->prepare("DELETE FROM hubs WHERE hub_id = ? OR LOWER(hub_name) = LOWER(?)")->execute([$hubId, $hubName]);
        if (!empty($hubName)) {
            $pdo->prepare("UPDATE stations SET zone = ? WHERE LOWER(zone) = LOWER(?)")->execute([$reassignTo, $hubName]);
            $empRows = $pdo->query("SELECT employee_id, role, assigned_zone FROM employees WHERE role != 'admin'")->fetchAll();
            $empUpd = $pdo->prepare("UPDATE employees SET assigned_zone = ?, assigned_station_name = CASE WHEN role = 'supervisor' THEN ? ELSE assigned_station_name END WHERE employee_id = ?");
            foreach ($empRows as $er) {
                $tokens = parseHubList($er['assigned_zone'] ?? '');
                $changed = false;
                $newTokens = [];
                foreach ($tokens as $tk) {
                    if (strtolower($tk) === strtolower($hubName)) {
                        $changed = true;
                        if ($reassignTo !== 'Unassigned' && $reassignTo !== '') {
                            $newTokens[] = $reassignTo;
                        }
                    } else {
                        $newTokens[] = $tk;
                    }
                }
                if ($changed) {
                    $joined = !empty($newTokens) ? implode(', ', array_unique($newTokens)) : $reassignTo;
                    $empUpd->execute([$joined, "Hubs: $joined", $er['employee_id']]);
                }
            }
        }
        $pdo->commit();
        echo json_encode(['success' => true, 'deletedHub' => $hubName, 'reassignedTo' => $reassignTo]);
    } catch (PDOException $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// 16. Employee Mistaken Entry Correction (Edit / Delete Duty Reading)
// GET /api/fleet/readings/today?stationId=STN-001
if ((strpos($uri, '/api/fleet/readings/today') === 0 || strpos($uri, '/fleet/readings/today') === 0) && $method === 'GET') {
    $stationId = trim($_GET['stationId'] ?? '');
    if (empty($stationId)) {
        echo json_encode(['success' => true, 'logs' => []]);
        exit();
    }
    try {
        $stmt = $pdo->prepare("SELECT log_id AS id, station_id AS stationId, machine_code AS machineCode, employee_name AS employeeName, employee_id AS employeeId, entry_type AS entryType, bottle_count AS bottleCount, crate_count AS crateCount, vendor_name AS vendorName, vehicle_or_driver AS vehicleOrDriver, timestamp FROM duty_logs WHERE station_id = ? AND DATE(CONVERT_TZ(created_at, '+00:00', '+05:30')) = CURDATE() AND entry_type IN ('RECEIVED', 'PACKED', 'DAMAGED', 'TRUCK_LOADED') ORDER BY id DESC LIMIT 50");
        $stmt->execute([$stationId]);
        echo json_encode(['success' => true, 'logs' => $stmt->fetchAll()]);
    } catch (PDOException $e) {
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/fleet/readings/update
if (($uri === '/api/fleet/readings/update' || $uri === '/fleet/readings/update') && $method === 'POST') {
    $data = getJsonBody();
    $logId = trim($data['logId'] ?? '');
    $newBottles = max(0, (int) ($data['bottleCount'] ?? 0));
    $newCrates = max(0, (int) ($data['crateCount'] ?? 0));
    $newVendor = trim($data['vendorName'] ?? '');
    $newNotes = trim($data['notes'] ?? '');
    if (empty($logId) || $newBottles <= 0) {
        http_response_code(400);
        echo json_encode(['error' => 'Valid logId and bottleCount > 0 are required']);
        exit();
    }
    try {
        $pdo->beginTransaction();
        $rowStmt = $pdo->prepare("SELECT * FROM duty_logs WHERE log_id = ? LIMIT 1");
        $rowStmt->execute([$logId]);
        $row = $rowStmt->fetch();
        if (!$row) {
            $pdo->rollBack();
            http_response_code(404);
            echo json_encode(['error' => 'Reading entry not found on server']);
            exit();
        }
        $type = $row['entry_type'];
        $stnId = $row['station_id'];
        $deltaBottles = $newBottles - (int) $row['bottle_count'];
        $deltaCrates = $newCrates - (int) $row['crate_count'];

        $vendorParam = ($newVendor !== '') ? $newVendor : null;
        if ($type === 'RECEIVED') {
            $pdo->prepare("UPDATE stations SET today_bottles_received = GREATEST(0, today_bottles_received + ?) WHERE station_id = ?")->execute([$deltaBottles, $stnId]);
            $pdo->prepare("UPDATE duty_logs SET bottle_count = ? WHERE log_id = ?")->execute([$newBottles, $logId]);
        } elseif ($type === 'PACKED') {
            $pdo->prepare("UPDATE stations SET today_bottles_packed = GREATEST(0, today_bottles_packed + ?), today_crates_packed = GREATEST(0, today_crates_packed + ?) WHERE station_id = ?")->execute([$deltaBottles, $deltaCrates, $stnId]);
            $pdo->prepare("UPDATE duty_logs SET bottle_count = ?, crate_count = ?, vendor_name = COALESCE(?, vendor_name) WHERE log_id = ?")->execute([$newBottles, $newCrates, $vendorParam, $logId]);
        } elseif ($type === 'DAMAGED') {
            $pdo->prepare("UPDATE stations SET today_bottles_damaged = GREATEST(0, COALESCE(today_bottles_damaged, 0) + ?) WHERE station_id = ?")->execute([$deltaBottles, $stnId]);
            $pdo->prepare("UPDATE duty_logs SET bottle_count = ?, vendor_name = COALESCE(?, vendor_name), vehicle_or_driver = ? WHERE log_id = ?")->execute([$newBottles, $vendorParam, $newNotes, $logId]);
        }

        $stnRow = $pdo->prepare("SELECT station_name, zone, today_bottles_received, today_bottles_packed, today_crates_packed, COALESCE(today_bottles_damaged, 0) AS today_bottles_damaged FROM stations WHERE station_id = ? LIMIT 1");
        $stnRow->execute([$stnId]);
        $sData = $stnRow->fetch();

        logActivityNotification($pdo, $row['employee_id'] ?? '', $row['employee_name'] ?? 'Operator', 'employee', $sData['zone'] ?? 'North', $stnId, $sData['station_name'] ?? $stnId, 'READING_EDIT', "Bottle Count Corrected ($type)", "{$row['employee_name']} updated $type from {$row['bottle_count']} to $newBottles btls", 'WARN');
        $pdo->commit();
        echo json_encode(['success' => true, 'stationTotals' => $sData]);
    } catch (PDOException $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// POST /api/fleet/readings/delete
if (($uri === '/api/fleet/readings/delete' || $uri === '/fleet/readings/delete') && $method === 'POST') {
    $data = getJsonBody();
    $logId = trim($data['logId'] ?? '');
    if (empty($logId)) {
        http_response_code(400);
        echo json_encode(['error' => 'logId is required']);
        exit();
    }
    try {
        $pdo->beginTransaction();
        $rowStmt = $pdo->prepare("SELECT * FROM duty_logs WHERE log_id = ? LIMIT 1");
        $rowStmt->execute([$logId]);
        $row = $rowStmt->fetch();
        if (!$row) {
            $pdo->rollBack();
            http_response_code(404);
            echo json_encode(['error' => 'Reading entry not found']);
            exit();
        }
        $type = $row['entry_type'];
        $stnId = $row['station_id'];
        $oldBottles = (int) $row['bottle_count'];
        $oldCrates = (int) $row['crate_count'];

        if ($type === 'RECEIVED') {
            $pdo->prepare("UPDATE stations SET today_bottles_received = GREATEST(0, today_bottles_received - ?) WHERE station_id = ?")->execute([$oldBottles, $stnId]);
        } elseif ($type === 'PACKED') {
            $pdo->prepare("UPDATE stations SET today_bottles_packed = GREATEST(0, today_bottles_packed - ?), today_crates_packed = GREATEST(0, today_crates_packed - ?) WHERE station_id = ?")->execute([$oldBottles, $oldCrates, $stnId]);
        } elseif ($type === 'DAMAGED') {
            $pdo->prepare("UPDATE stations SET today_bottles_damaged = GREATEST(0, COALESCE(today_bottles_damaged, 0) - ?) WHERE station_id = ?")->execute([$oldBottles, $stnId]);
        }
        $pdo->prepare("DELETE FROM duty_logs WHERE log_id = ?")->execute([$logId]);

        $stnRow = $pdo->prepare("SELECT station_name, zone, today_bottles_received, today_bottles_packed, today_crates_packed, COALESCE(today_bottles_damaged, 0) AS today_bottles_damaged FROM stations WHERE station_id = ? LIMIT 1");
        $stnRow->execute([$stnId]);
        $sData = $stnRow->fetch();

        logActivityNotification($pdo, $row['employee_id'] ?? '', $row['employee_name'] ?? 'Operator', 'employee', $sData['zone'] ?? 'North', $stnId, $sData['station_name'] ?? $stnId, 'READING_DELETE', "Mistaken Entry Deleted ($type)", "{$row['employee_name']} removed mistaken $type entry ($oldBottles btls)", 'WARN');
        $pdo->commit();
        echo json_encode(['success' => true, 'stationTotals' => $sData]);
    } catch (PDOException $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        http_response_code(500);
        echo json_encode(['error' => $e->getMessage()]);
    }
    exit();
}

// Fallback: 404 Not Found
http_response_code(404);
echo json_encode([
    'error' => 'Endpoint not found',
    'uri' => $uri,
    'method' => $method
]);
