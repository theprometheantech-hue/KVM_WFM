/// Central Bilingual Translation Dictionary for KVM Workforce Tracker
/// Supports English ('en') and Tamil ('ta')
class AppStrings {
  static const Map<String, Map<String, String>> _translations = {
    // App & Navigation
    'app_title': {
      'en': 'KVM Workforce Tracker',
      'ta': 'கேவிஎம் பணிப்பாய்வு டிராக்கர்',
    },
    'admin_monitor_title': {
      'en': 'Admin / Supervisor Fleet Monitor',
      'ta': 'நிர்வாக / மண்டல கண்காணிப்பு',
    },
    'employee_duty_title': {
      'en': 'KVM Machine Station Operator',
      'ta': 'கேவிஎம் நிலைய பணி',
    },
    'staff_management_title': {
      'en': 'Staff Management & Provisioning',
      'ta': 'பணியாளர் மேலாண்மை',
    },
    'cash_audit_title': {
      'en': 'Manual Cash & Machine Audit',
      'ta': 'ரொக்கம் & மெஷின் கணக்கு',
    },
    'gate_pass_title': {
      'en': 'Vendor Truck Gate Passes',
      'ta': 'லாரி சரக்கு அனுமதி சீட்டு',
    },

    // Login Screen
    'welcome_back': {
      'en': 'Welcome Back',
      'ta': 'மீண்டும் வருக',
    },
    'login_subtitle': {
      'en': 'Employee & Supervisor Portal',
      'ta': 'பணியாளர் & மேற்பார்வையாளர் உள்நுழைவு',
    },
    'admin_portal_subtitle': {
      'en': 'Administrator Command Portal',
      'ta': 'நிர்வாகி கட்டுப்பாட்டு உள்நுழைவு',
    },
    'employee_login_title': {
      'en': 'Employee Login',
      'ta': 'பணியாளர் உள்நுழைவு',
    },
    'employee_login_desc': {
      'en': 'Employee ID, Supervisor ID, Mobile, or Email',
      'ta': 'பணியாளர் / மேற்பார்வையாளர் ஐடி, மொபைல் / மின்னஞ்சல்',
    },
    'employee_id': {
      'en': 'Employee / Supervisor ID / Mobile',
      'ta': 'பணியாளர் / மேற்பார்வையாளர் ஐடி',
    },
    'employee_id_hint': {
      'en': 'e.g. EMP-101 or SUP-01',
      'ta': 'உதா. EMP-101 அல்லது SUP-01',
    },
    'admin_login_title': {
      'en': 'Admin Login',
      'ta': 'நிர்வாகி உள்நுழைவு',
    },
    'admin_login_desc': {
      'en': 'Administrator ID or Email & Password',
      'ta': 'நிர்வாகி ஐடி / மின்னஞ்சல் & கடவுச்சொல்',
    },
    'admin_id_label': {
      'en': 'Admin ID / Email',
      'ta': 'நிர்வாகி ஐடி / மின்னஞ்சல்',
    },
    'admin_id_hint': {
      'en': 'e.g. ADMIN-01 or admin@kvm.com',
      'ta': 'உதா. ADMIN-01 அல்லது admin@kvm.com',
    },
    'sign_in_as_admin': {
      'en': 'Sign In as Admin',
      'ta': 'நிர்வாகியாக உள்நுழைக',
    },
    'go_to_admin_login': {
      'en': 'Administrator? Go to Admin Login',
      'ta': 'நிர்வாகியா? நிர்வாகி உள்நுழைவுக்குச் செல்லவும்',
    },
    'go_to_employee_login': {
      'en': 'Employee? Go to Employee Login',
      'ta': 'பணியாளரா? பணியாளர் உள்நுழைவுக்குச் செல்லவும்',
    },
    'back_to_employee_login': {
      'en': 'Back to Employee Login',
      'ta': 'பணியாளர் உள்நுழைவுக்குத் திரும்பு',
    },
    'password': {
      'en': 'Password',
      'ta': 'கடவுச்சொல் (Password)',
    },
    'password_hint': {
      'en': 'Enter your password',
      'ta': 'கடவுச்சொல்லை உள்ளிடவும்',
    },
    'sign_in': {
      'en': 'Sign In',
      'ta': 'உள்நுழைக (Sign In)',
    },
    'quick_admin_login': {
      'en': 'Quick Login as Admin / Supervisor',
      'ta': 'நிர்வாகியாக விரைவு உள்நுழைவு',
    },
    'quick_emp_login': {
      'en': 'Quick Login as Staff Operator',
      'ta': 'பணியாளராக விரைவு உள்நுழைவு',
    },
    'invalid_credentials': {
      'en': 'Invalid Employee ID or Password.',
      'ta': 'தவறான பணியாளர் ஐடி அல்லது கடவுச்சொல்.',
    },
    'empty_credentials': {
      'en': 'Please enter both Employee ID and Password.',
      'ta': 'பணியாளர் ஐடி மற்றும் கடவுச்சொல்லை உள்ளிடவும்.',
    },
    'logout': {
      'en': 'Logout',
      'ta': 'வெளியேறு',
    },

    // Attendance & Shift
    'shift_check_in': {
      'en': 'Shift Check-in',
      'ta': 'பணி தொடக்கம்',
    },
    'shift_check_out': {
      'en': 'Shift Check-out',
      'ta': 'பணி முடிவு',
    },
    'on_duty': {
      'en': 'ON DUTY',
      'ta': 'பணியில் உள்ளார்',
    },
    'checked_out': {
      'en': 'CHECKED OUT',
      'ta': 'பணி நிறைவுற்றது',
    },
    'unattended': {
      'en': 'UNATTENDED',
      'ta': 'பணியாளர் இல்லை',
    },
    'staff_present': {
      'en': 'STAFF PRESENT',
      'ta': 'பணியாளர் உள்ளார்',
    },
    'shift_started_at': {
      'en': 'Shift Started: ',
      'ta': 'பணி தொடங்கிய நேரம்: ',
    },
    'not_checked_in': {
      'en': 'Shift not started yet today',
      'ta': 'இன்று பணி இன்னும் தொடங்கப்படவில்லை',
    },
    'gps_verified': {
      'en': 'GPS Location Verified',
      'ta': 'ஜிபிஎஸ் இருப்பிடம் உறுதிசெய்யப்பட்டது',
    },
    'view_on_maps': {
      'en': 'View on Google Maps',
      'ta': 'கூகிள் மேப்ஸில் பார்க்க',
    },

    // Metrics & Counts
    'customer_deposits': {
      'en': 'Customer Deposits',
      'ta': 'பெறப்பட்ட பாட்டில்கள்',
    },
    'bottles_received': {
      'en': 'Bottles Received',
      'ta': 'பெறப்பட்ட பாட்டில்கள்',
    },
    'no_staff_absent': {
      'en': 'No Staff / Absent',
      'ta': 'பணியாளர் இல்லை',
    },
    'work_history': {
      'en': 'Work History',
      'ta': 'பணி வரலாறு',
    },
    'work_report_details': {
      'en': 'Work Report Details',
      'ta': 'பணி அறிக்கை விவரங்கள்',
    },
    'machine_fault_report': {
      'en': '4. Machine Fault / Issue Report',
      'ta': '4. இயந்திர கோளாறு புகார்',
    },
    'reset_daily_counters': {
      'en': 'Reset Daily Counters',
      'ta': 'தினசரி எண்ணிக்கையை மீட்டமை',
    },
    'export_csv': {
      'en': 'Export CSV',
      'ta': 'CSV ஏற்றுமதி',
    },
    'bottles_packed': {
      'en': 'Bottles Packed',
      'ta': 'பேக் செய்த பாட்டில்கள்',
    },
    'crates_ready': {
      'en': 'Crates Ready',
      'ta': 'தயாரான கிரேட்டுகள்',
    },
    'cash_handed_out': {
      'en': 'Cash Handed to Customers',
      'ta': 'வாடிக்கையாளருக்கு வழங்கிய பணம்',
    },
    'bin_capacity': {
      'en': 'Bin Capacity / Fill',
      'ta': 'தொட்டி கொள்ளளவு நிலை',
    },
    'locations': {
      'en': 'Locations',
      'ta': 'நிலையங்கள்',
    },
    'staff_on_duty': {
      'en': 'Staff On Duty',
      'ta': 'பணியில் உள்ள ஊழியர்கள்',
    },
    'total_received': {
      'en': 'Total Received',
      'ta': 'மொத்தம் பெறப்பட்டவை',
    },
    'total_packed': {
      'en': 'Total Packed',
      'ta': 'மொத்தம் பேக் செய்தவை',
    },

    // Actions & Buttons
    'add_employee': {
      'en': '+ Add Employee',
      'ta': '+ பணியாளர்',
    },
    'add_location': {
      'en': '+ Add Location',
      'ta': '+ நிலையம்',
    },
    'edit_rename': {
      'en': 'Edit',
      'ta': 'திருத்து',
    },
    'delete_station': {
      'en': 'Delete Station',
      'ta': 'நிலையத்தை நீக்கு',
    },
    'save_rename_station': {
      'en': 'Save Changes',
      'ta': 'சேமிக்கவும்',
    },
    'reassign_staff': {
      'en': 'Reassign Staff',
      'ta': 'பணியாளரை மாற்றவும்',
    },
    'assign_staff': {
      'en': '+ Assign Staff',
      'ta': '+ பணியாளர் நியமி',
    },
    'search_hint': {
      'en': 'Search any location, machine code or employee name...',
      'ta': 'நிலையம், மெஷின் எண் அல்லது பணியாளர் பெயரைத் தேடவும்...',
    },
    'all_stations': {
      'en': 'All Stations',
      'ta': 'அனைத்து நிலையங்கள்',
    },
    'present': {
      'en': 'Staff Present',
      'ta': 'பணியில் உள்ளவர்கள்',
    },
    'absent': {
      'en': 'Staff Absents',
      'ta': 'பணியில் இல்லாதோர்',
    },
    'view_all_staff': {
      'en': 'View All Staff',
      'ta': 'அனைத்து ஊழியர்களையும் பார்க்க',
    },
    'cancel': {
      'en': 'Cancel',
      'ta': 'ரத்து செய்',
    },
    'save': {
      'en': 'Save',
      'ta': 'சேமிக்க',
    },
    'done': {
      'en': 'Done',
      'ta': 'முடிந்தது',
    },
    'close': {
      'en': 'Close',
      'ta': 'மூடு',
    },
    'confirm': {
      'en': 'Confirm',
      'ta': 'உறுதி செய்',
    },
    'yes_delete': {
      'en': 'Yes, Delete',
      'ta': 'ஆம், நீக்கவும்',
    },
    'yes_remove': {
      'en': 'Yes, Remove',
      'ta': 'ஆம், நீக்குக',
    },

    // Modals & Labels
    'station_name_label': {
      'en': 'Location / Station Name *',
      'ta': 'நிலையம் / இருப்பிடம் பெயர் *',
    },
    'machine_code_label': {
      'en': 'Machine Hardware Code *',
      'ta': 'மெஷின் குறியீட்டு எண் *',
    },
    'address_label': {
      'en': 'Landmark / Area Physical Address',
      'ta': 'முகவரி / அடையாள இடம் (Landmark)',
    },
    'assigned_operator_label': {
      'en': 'Assigned Operator',
      'ta': 'நியமிக்கப்பட்ட பணியாளர்',
    },
    'unassigned_vacant': {
      'en': 'Unassigned (Vacant)',
      'ta': 'பணியாளர் இல்லை (காலியிடம்)',
    },
    'fleet_management_actions': {
      'en': 'Fleet Management Actions',
      'ta': 'நிலையங்கள் மேலாண்மை நடவடிக்கைகள்',
    },
    'audit_float': {
      'en': 'Audit Float',
      'ta': 'ரொக்கம் தணிக்கை',
    },
    'sync_cloud': {
      'en': 'Sync with Hostinger Cloud',
      'ta': 'ஹோஸ்டிங்கர் கிளவுட் உடன் ஒத்திசை',
    },
    'cloud_sync_complete': {
      'en': 'Cloud Sync Complete!',
      'ta': 'கிளவுட் ஒத்திசைவு முடிந்தது!',
    },
    'employee_created_title': {
      'en': 'Employee Created & Assigned!',
      'ta': 'பணியாளர் உருவாக்கப்பட்டு நியமிக்கப்பட்டார்!',
    },
    'delete_station_confirm': {
      'en': 'Are you sure you want to delete this station from your fleet?',
      'ta':
          'இந்த நிலையத்தை உங்கள் பட்டியலில் இருந்து நிச்சயமாக நீக்க விரும்புகிறீர்களா?',
    },
    'remove_employee_confirm': {
      'en': 'Are you sure you want to remove this employee?',
      'ta': 'இந்த பணியாளரை நிச்சயமாக நீக்க விரும்புகிறீர்களா?',
    },
    'record_cash_exchange': {
      'en': 'Record Cash Given to Customer',
      'ta': 'வாடிக்கையாளருக்கு பணம் வழங்கியதை பதிவு செய்',
    },
    'dispatch_truck': {
      'en': 'Dispatch Truck / Gate Pass',
      'ta': 'லாரி அனுப்புதல் / கேட் பாஸ் பதிவு',
    },
    'log_hourly_deposit': {
      'en': 'Log Hourly Machine Reading',
      'ta': 'மணிநேர மெஷின் அளவீடு பதிவு செய்',
    },
    'view_manage': {
      'en': '(Manage)',
      'ta': '(மேலாண்மை)',
    },
    'bottles_unit': {
      'en': 'Bottles',
      'ta': 'பாட்டில்கள்',
    },
    'crates_unit': {
      'en': 'Crates',
      'ta': 'கிரேட்கள்',
    },
    'save_count': {
      'en': 'Save Count',
      'ta': 'சேமி',
    },
    'sec1_received_title': {
      'en': '1. Bottles Received',
      'ta': '1. பெற்ற பாட்டில்கள்',
    },
    'sec1_received_sub': {
      'en': 'Customer deposit counter',
      'ta': 'மெஷின் கவுண்டர் எண்ணிக்கை',
    },
    'sec1_received_hint': {
      'en': 'Check the reverse vending machine counter and update count.',
      'ta': 'மெஷின் கவுண்டரை சரிபார்த்து எண்ணிக்கையை பதிவு செய்க.',
    },
    'sec2_packed_title': {
      'en': '2. Packing & Crating',
      'ta': '2. பேக்கிங் & கிரேட்கள்',
    },
    'sec3_truck_title': {
      'en': '3. Truck Loading & Dispatch',
      'ta': '3. லாரி சரக்கு அனுப்புதல்',
    },
    'sec5_damaged_title': {
      'en': '5. Damaged / Rejected Bottles',
      'ta': '5. சேதமடைந்த பாட்டில்கள்',
    },
    'sec5_damaged_sub': {
      'en': 'Log crushed, dirty or rejected bottles separately',
      'ta': 'நசுங்கிய அல்லது நிராகரிக்கப்பட்ட பாட்டில்கள்',
    },
    'log_damage_btn': {
      'en': 'Log Damaged Bottles',
      'ta': 'சேதம் பதிவு செய்க',
    },
    'damaged_bottles': {
      'en': 'Damaged',
      'ta': 'சேதம்',
    },
    'dispatched_bottles': {
      'en': 'Dispatched',
      'ta': 'அனுப்பியவை',
    },
    'all_zones': {
      'en': 'All Zones',
      'ta': 'அனைத்து மண்டலங்கள்',
    },
    'zone_north': {
      'en': 'North',
      'ta': 'வடக்கு',
    },
    'zone_south': {
      'en': 'South',
      'ta': 'தெற்கு',
    },
    'zone_east': {
      'en': 'East',
      'ta': 'கிழக்கு',
    },
    'zone_west': {
      'en': 'West',
      'ta': 'மேற்கு',
    },
    'machine_ledger': {
      'en': 'Machine Bottle Ledger',
      'ta': 'மெஷின் பாட்டில் கணக்கு',
    },
    'cash_ledger': {
      'en': 'Manual Cash Ledger',
      'ta': 'ரொக்கப் பணக் கணக்கு',
    },
    'settled_reimbursed': {
      'en': 'Settled (Digital Received)',
      'ta': 'தீர்வு (UPI பெறப்பட்டது)',
    },
    'pending_owed': {
      'en': 'Pending (Owed to Staff)',
      'ta': 'நிலுவை (பணியாளருக்கு தரவேண்டியது)',
    },
    'mark_settled': {
      'en': 'Mark Settled',
      'ta': 'தீர்வு செய்',
    },
    'shift_checkin_prompt_title': {
      'en': 'Confirm Today\'s Shift Check-In',
      'ta': 'இன்றைய பணி வருகையை உறுதி செய்க',
    },
    'confirm_check_in': {
      'en': 'Confirm Check-In Now',
      'ta': 'பணியைத் தொடங்கு',
    },
    'shift_checkout_warning_title': {
      'en': 'End Shift & Logout?',
      'ta': 'பணியை முடித்து வெளியேறவா?',
    },
    'shift_checkout_warning_body': {
      'en':
          'Checking out will end your shift for today and automatically log you out of the app.',
      'ta':
          'பணியை முடித்தால் இன்றைய ஷிப்ட் நிறைவடைந்து தானாக வெளியேற்றப்படுவீர்கள்.',
    },
    'all_zones_summary': {
      'en': 'All Zones Summary',
      'ta': 'அனைத்து மண்டல சுருக்கம்',
    },
    'zone_summary_label': {
      'en': 'Zone Summary',
      'ta': 'மண்டல சுருக்கம்',
    },
    'truck_dispatched_label': {
      'en': 'Truck Dispatched',
      'ta': 'அனுப்பிய லாரி',
    },
    'manual_cash_banner_label': {
      'en': 'Manual Cash to Customers',
      'ta': 'வாடிக்கையாளர் ரொக்கம்',
    },
    'add_new_employee_title': {
      'en': 'Add New Employee',
      'ta': 'புதிய பணியாளர் சேர்க்க',
    },
    'provision_credentials_sub': {
      'en': 'Provision credentials & assign to station',
      'ta': 'உள்நுழைவு & நிலையம் ஒதுக்கீடு',
    },
    'full_name_label': {
      'en': 'Full Name *',
      'ta': 'முழு பெயர் *',
    },
    'mobile_number_label': {
      'en': 'Mobile Number *',
      'ta': 'கைபேசி எண் *',
    },
    'email_optional_label': {
      'en': 'Email Address (Optional)',
      'ta': 'மின்னஞ்சல் (விருப்பம்)',
    },
    'hrms_role_label': {
      'en': 'HRMS Role *',
      'ta': 'பதவி *',
    },
    'assign_station_label': {
      'en': 'Assign Station *',
      'ta': 'நிலையம் ஒதுக்க *',
    },
    'assign_zone_label': {
      'en': 'Assign Zonal Area *',
      'ta': 'மண்டலம் ஒதுக்க *',
    },
    'provision_and_assign_btn': {
      'en': 'Provision & Assign Employee',
      'ta': 'சேர்த்து ஒதுக்கவும்',
    },
    'customize_machine_btn': {
      'en': 'Customize Machine Details for this Station',
      'ta': 'மெஷின் விவரங்களை மாற்ற',
    },
    'hide_machine_btn': {
      'en': 'Hide Machine Customization',
      'ta': 'மெஷின் விவரங்களை மறை',
    },
    'reassign_btn': {
      'en': 'Reassign',
      'ta': 'மாற்றவும்',
    },
    // Leave Management (v1.2.0)
    'apply_leave': {
      'en': 'Apply Leave',
      'ta': 'விடுப்பு விண்ணப்பம்',
    },
    'leave_management': {
      'en': 'Leave Requests',
      'ta': 'விடுப்பு மேலாண்மை',
    },
    'my_leaves': {
      'en': 'My Leaves',
      'ta': 'என் விடுப்புகள்',
    },
    'leave_approvals': {
      'en': 'Approvals',
      'ta': 'ஒப்புதல்கள்',
    },
    'leave_type': {
      'en': 'Leave Type',
      'ta': 'விடுப்பு வகை',
    },
    'start_date': {
      'en': 'Start Date',
      'ta': 'தொடக்க தேதி',
    },
    'end_date': {
      'en': 'End Date',
      'ta': 'முடிவு தேதி',
    },
    'leave_reason': {
      'en': 'Reason for Leave',
      'ta': 'விடுப்பு காரணம்',
    },
    'submit_leave': {
      'en': 'Submit Leave Request',
      'ta': 'விடுப்பு சமர்ப்பிக்கவும்',
    },
    'approve': {
      'en': 'Approve',
      'ta': 'ஒப்புதல்',
    },
    'reject': {
      'en': 'Reject',
      'ta': 'நிராகரி',
    },
    'on_leave_badge': {
      'en': 'ON LEAVE',
      'ta': 'விடுப்பில்',
    },
    // Activity Notifications (v1.2.0)
    'activity_center': {
      'en': 'Activity & Alerts Center',
      'ta': 'செயல்பாடு & எச்சரிக்கைகள்',
    },
    'notif_all': {
      'en': 'All',
      'ta': 'அனைத்தும்',
    },
    'notif_alerts': {
      'en': 'Alerts',
      'ta': 'எச்சரிக்கை',
    },
    'notif_staff': {
      'en': 'Field Staff',
      'ta': 'பணியாளர்',
    },
    'notif_supervisors': {
      'en': 'Supervisors',
      'ta': 'மேற்பார்வை',
    },
    'notif_leave_complaints': {
      'en': 'Leave & Complaints',
      'ta': 'விடுப்பு & புகார்',
    },
    // GPS Tracking & Customer Feedback (v1.2.0)
    'gps_tracking_active': {
      'en': 'GPS Tracked',
      'ta': 'GPS கண்காணிப்பு',
    },
    'last_gps_ping': {
      'en': 'Last GPS Ping',
      'ta': 'கடைசி GPS',
    },
    'customer_feedback_title': {
      'en': '6. Customer Feedback & Complaints',
      'ta': '6. வாடிக்கையாளர் புகார் & கருத்து',
    },
    'customer_feedback_sub': {
      'en': 'Log vending machine complaints or customer feedback',
      'ta': 'மெஷின் புகார் அல்லது வாடிக்கையாளர் கருத்தை பதிவு செய்க',
    },
    'complaint_label': {
      'en': 'Complaint',
      'ta': 'புகார்',
    },
    'feedback_label': {
      'en': 'Feedback',
      'ta': 'கருத்து',
    },
    'submit_feedback_btn': {
      'en': 'Submit Report',
      'ta': 'புகார் / கருத்து சமர்ப்பி',
    },
    'complaints_board': {
      'en': 'Complaints',
      'ta': 'புகார்கள்',
    },
    'mark_resolved': {
      'en': 'Mark Resolved',
      'ta': 'தீர்வு செய்',
    },
    'apply_leave_instead': {
      'en': 'Apply Leave Instead',
      'ta': 'விடுப்பு விண்ணப்பி',
    },
    'later_btn': {
      'en': 'Later',
      'ta': 'பிறகு',
    },
    'approved_leave_today_banner': {
      'en': 'Approved Leave Active Today',
      'ta': 'இன்று அனுமதிக்கப்பட்ட விடுப்பு',
    },
    'manage_hubs': {
      'en': 'Manage Hubs',
      'ta': 'ஹப் மேலாண்மை',
    },
    'all_hubs': {
      'en': 'All Hubs',
      'ta': 'அனைத்து ஹப்',
    },
    'hub_area_label': {
      'en': 'Hub / Area *',
      'ta': 'ஹப் / பகுதி *',
    },
    'edit_count': {
      'en': 'Edit Count',
      'ta': 'எண்ணிக்கை திருத்து',
    },
    'delete_entry': {
      'en': 'Delete Entry',
      'ta': 'பதிவை நீக்கு',
    },
    'edit_staff': {
      'en': 'Edit Staff',
      'ta': 'பணியாளர் திருத்து',
    },
    'change_hubs': {
      'en': 'Change Hubs',
      'ta': 'ஹப் மாற்றம்',
    },
    'change_station': {
      'en': 'Change Location',
      'ta': 'நிலையம் மாற்றம்',
    },
    'assigned_hubs_label': {
      'en': 'Assigned Hubs',
      'ta': 'ஒதுக்கப்பட்ட ஹப்',
    },
  };

  static String get(String key, {required bool isTamil}) {
    final langKey = isTamil ? 'ta' : 'en';
    if (_translations.containsKey(key)) {
      return _translations[key]![langKey] ?? _translations[key]!['en'] ?? key;
    }
    return key;
  }
}
