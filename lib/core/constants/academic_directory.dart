/// Centralized, Authoritative TAR UMT Academic Structure Data
/// Covers all 7 Faculties + Centre for Pre-University Studies (CPUS),
/// all 6 Campuses, and verified programme codes.
class AcademicDirectory {
  static const List<String> campuses = [
    'Main Campus (Kuala Lumpur)',
    'Penang Branch',
    'Perak Branch',
    'Johor Branch',
    'Pahang Branch',
    'Sabah Branch',
  ];

  static const Map<String, String> programmeCodeMapping = {
    // FOCS
    'RSW': 'Bachelor of Software Engineering (Honours)',
    'RSD': 'Bachelor of Computer Science (Honours) in Software Systems Development',
    'RDS': 'Bachelor of Computer Science (Honours) in Data Science',
    'RST': 'Bachelor of Computer Science (Honours) in Interactive Software Technology',
    'RIS': 'Bachelor of Information Technology (Honours) in Information Security',
    'RIT': 'Bachelor of Information Technology (Honours) in Internet Technology',
    'REI': 'Bachelor of Information Systems (Honours) in Enterprise Information Systems',
    'DCS': 'Diploma in Computer Science',
    'DFT': 'Diploma in Information Technology',
    'DIT': 'Diploma in Information Technology',
    'DIS': 'Diploma in Information Systems',
    // FOAS
    'RAC': 'Bachelor of Science (Honours) in Analytical Chemistry',
    'RBC': 'Bachelor of Science (Honours) in Bioscience with Chemistry',
    'RAP': 'Bachelor of Science (Honours) in Applied Physics',
    'RFS': 'Bachelor of Science (Honours) in Food Science',
    'RSE': 'Bachelor of Science (Honours) in Sports and Exercise Science',
    'DAC': 'Diploma in Science (Chemistry and Biology)',
    'DFS': 'Diploma in Food Science',
    // FAFB
    'RAE': 'Bachelor of Accounting (Honours)',
    'RBF': 'Bachelor of Business (Honours) in Banking and Finance',
    'RFI': 'Bachelor of Finance and Investment (Honours)',
    'RMK': 'Bachelor of Business (Honours) in Marketing',
    'RCA': 'Bachelor of Corporate Administration (Honours)',
    'RIB': 'Bachelor of Business (Honours) in International Business',
    'RHR': 'Bachelor of Business (Honours) in Human Resource Management',
    'REC': 'Bachelor of Business (Honours) in Economics',
    'DBS': 'Diploma in Business Studies',
    'DMK': 'Diploma in Marketing',
    'DBF': 'Diploma in Banking and Finance',
    // FOET
    'REE': 'Bachelor of Electrical and Electronics Engineering with Honours',
    'RME': 'Bachelor of Mechanical Engineering with Honours',
    'RMC': 'Bachelor of Mechatronics Engineering with Honours',
    'RTT': 'Bachelor of Telecommunication Engineering with Honours',
    'DEE': 'Diploma in Electrical and Electronic Engineering',
    'DME': 'Diploma in Mechanical Engineering',
    'DMC': 'Diploma in Mechatronics Engineering',
    // FOBE
    'RQS': 'Bachelor of Quantity Surveying (Honours)',
    'RRE': 'Bachelor of Science in Real Estate Management (Honours)',
    'RCM': 'Bachelor of Construction Management and Economics (Honours)',
    'RAR': 'Bachelor of Science in Architecture (Honours)',
    'DQS': 'Diploma in Quantity Surveying',
    'DAR': 'Diploma in Architecture',
    'DBT': 'Diploma in Building Technology',
    // FCCI
    'RPR': 'Bachelor of Communication (Honours) in Public Relations',
    'RMD': 'Bachelor of Communication (Honours) in Media Studies',
    'RJN': 'Bachelor of Communication (Honours) in Journalism',
    'RBR': 'Bachelor of Communication (Honours) in Broadcasting',
    'RGD': 'Bachelor of Creative Arts (Honours) in Graphic Design',
    'RFT': 'Bachelor of Creative Arts (Honours) in Fashion Design',
    'DPR': 'Diploma in Communication (Public Relations)',
    'DBR': 'Diploma in Communication (Broadcasting)',
    'DGD': 'Diploma in Graphic Design',
    // FSSH
    'RPS': 'Bachelor of Social Science (Honours) in Psychology',
    'RHM': 'Bachelor of Hospitality Management (Honours)',
    'RTM': 'Bachelor of Tourism Management (Honours)',
    'RCE': 'Bachelor of Early Childhood Education (Honours)',
    'RES': 'Bachelor of Arts (Honours) in English with Study Skills',
    'DHM': 'Diploma in Hospitality Management (Hotel Management)',
    'DTM': 'Diploma in Tourism Management',
    'DEC': 'Diploma in Early Childhood Education',
    'DCL': 'Diploma in Culinary Arts',
    // CPUS
    'FSC': 'Foundation in Science',
    'FAR': 'Foundation in Arts',
    'FAC': 'Foundation in Accounting',
    'FBA': 'Foundation in Business',
  };

  static const List<Map<String, dynamic>> faculties = [
    {
      'code': 'FOCS',
      'name': 'Faculty of Computing and Information Technology (FOCS)',
      'short_name': 'Faculty of Computing and Information Technology',
      'departments': [
        'Department of Computer Science',
        'Department of Software Engineering',
        'Department of Information and Communication Technology',
        'Department of Mathematical and Data Science',
      ],
      'programmes': [
        'Bachelor of Software Engineering (Honours)',
        'Bachelor of Computer Science (Honours) in Software Systems Development',
        'Bachelor of Computer Science (Honours) in Data Science',
        'Bachelor of Computer Science (Honours) in Interactive Software Technology',
        'Bachelor of Information Technology (Honours) in Information Security',
        'Bachelor of Information Technology (Honours) in Internet Technology',
        'Bachelor of Information Systems (Honours) in Enterprise Information Systems',
        'Diploma in Computer Science',
        'Diploma in Information Technology',
        'Diploma in Information Systems',
      ],
      'programme_codes': {
        'RSW': 'Bachelor of Software Engineering (Honours)',
        'RSD': 'Bachelor of Computer Science (Honours) in Software Systems Development',
        'RDS': 'Bachelor of Computer Science (Honours) in Data Science',
        'RST': 'Bachelor of Computer Science (Honours) in Interactive Software Technology',
        'RIS': 'Bachelor of Information Technology (Honours) in Information Security',
        'RIT': 'Bachelor of Information Technology (Honours) in Internet Technology',
        'REI': 'Bachelor of Information Systems (Honours) in Enterprise Information Systems',
        'DCS': 'Diploma in Computer Science',
        'DFT': 'Diploma in Information Technology',
        'DIT': 'Diploma in Information Technology',
        'DIS': 'Diploma in Information Systems',
      },
    },
    {
      'code': 'FOAS',
      'name': 'Faculty of Applied Sciences (FOAS)',
      'short_name': 'Faculty of Applied Sciences',
      'departments': [
        'Department of Physical and Mathematical Science',
        'Department of Biological Science',
        'Department of Sports and Exercise Science',
      ],
      'programmes': [
        'Bachelor of Science (Honours) in Analytical Chemistry',
        'Bachelor of Science (Honours) in Bioscience with Chemistry',
        'Bachelor of Science (Honours) in Applied Physics',
        'Bachelor of Science (Honours) in Food Science',
        'Bachelor of Science (Honours) in Sports and Exercise Science',
        'Diploma in Science (Chemistry and Biology)',
        'Diploma in Food Science',
      ],
      'programme_codes': {
        'RAC': 'Bachelor of Science (Honours) in Analytical Chemistry',
        'RBC': 'Bachelor of Science (Honours) in Bioscience with Chemistry',
        'RAP': 'Bachelor of Science (Honours) in Applied Physics',
        'RFS': 'Bachelor of Science (Honours) in Food Science',
        'RSE': 'Bachelor of Science (Honours) in Sports and Exercise Science',
        'DAC': 'Diploma in Science (Chemistry and Biology)',
        'DFS': 'Diploma in Food Science',
      },
    },
    {
      'code': 'FAFB',
      'name': 'Faculty of Accountancy, Finance and Business (FAFB)',
      'short_name': 'Faculty of Accountancy, Finance and Business',
      'departments': [
        'Department of Accountancy',
        'Department of Finance',
        'Department of Business Studies',
        'Department of Marketing',
        'Department of Economics',
      ],
      'programmes': [
        'Bachelor of Accounting (Honours)',
        'Bachelor of Business (Honours) in Banking and Finance',
        'Bachelor of Finance and Investment (Honours)',
        'Bachelor of Business (Honours) in Marketing',
        'Bachelor of Corporate Administration (Honours)',
        'Bachelor of Business (Honours) in International Business',
        'Bachelor of Business (Honours) in Human Resource Management',
        'Bachelor of Business (Honours) in Economics',
        'Diploma in Accounting',
        'Diploma in Banking and Finance',
        'Diploma in Business Studies',
        'Diploma in Marketing',
      ],
      'programme_codes': {
        'RAC': 'Bachelor of Accounting (Honours)',
        'RAE': 'Bachelor of Accounting (Honours)',
        'RBF': 'Bachelor of Business (Honours) in Banking and Finance',
        'RFI': 'Bachelor of Finance and Investment (Honours)',
        'RMK': 'Bachelor of Business (Honours) in Marketing',
        'RCA': 'Bachelor of Corporate Administration (Honours)',
        'RIB': 'Bachelor of Business (Honours) in International Business',
        'RHR': 'Bachelor of Business (Honours) in Human Resource Management',
        'REC': 'Bachelor of Business (Honours) in Economics',
        'DAC': 'Diploma in Accounting',
        'DBF': 'Diploma in Banking and Finance',
        'DBS': 'Diploma in Business Studies',
        'DMK': 'Diploma in Marketing',
      },
    },
    {
      'code': 'FOET',
      'name': 'Faculty of Engineering and Technology (FOET)',
      'short_name': 'Faculty of Engineering and Technology',
      'departments': [
        'Department of Electrical and Electronics Engineering',
        'Department of Mechanical Engineering',
        'Department of Materials and Manufacturing Engineering',
        'Department of Mechatronics Engineering',
      ],
      'programmes': [
        'Bachelor of Electrical and Electronics Engineering with Honours',
        'Bachelor of Mechanical Engineering with Honours',
        'Bachelor of Mechatronics Engineering with Honours',
        'Bachelor of Telecommunication Engineering with Honours',
        'Diploma in Electrical and Electronic Engineering',
        'Diploma in Mechanical Engineering',
        'Diploma in Mechatronics Engineering',
      ],
      'programme_codes': {
        'REE': 'Bachelor of Electrical and Electronics Engineering with Honours',
        'RME': 'Bachelor of Mechanical Engineering with Honours',
        'RMC': 'Bachelor of Mechatronics Engineering with Honours',
        'RTT': 'Bachelor of Telecommunication Engineering with Honours',
        'DEE': 'Diploma in Electrical and Electronic Engineering',
        'DME': 'Diploma in Mechanical Engineering',
        'DMC': 'Diploma in Mechatronics Engineering',
      },
    },
    {
      'code': 'FOBE',
      'name': 'Faculty of Built Environment (FOBE)',
      'short_name': 'Faculty of Built Environment',
      'departments': [
        'Department of Built Environment',
        'Department of Architecture',
      ],
      'programmes': [
        'Bachelor of Quantity Surveying (Honours)',
        'Bachelor of Science in Real Estate Management (Honours)',
        'Bachelor of Construction Management and Economics (Honours)',
        'Bachelor of Science in Architecture (Honours)',
        'Diploma in Quantity Surveying',
        'Diploma in Architecture',
        'Diploma in Building Technology',
      ],
      'programme_codes': {
        'RQS': 'Bachelor of Quantity Surveying (Honours)',
        'RRE': 'Bachelor of Science in Real Estate Management (Honours)',
        'RCM': 'Bachelor of Construction Management and Economics (Honours)',
        'RAR': 'Bachelor of Science in Architecture (Honours)',
        'DQS': 'Diploma in Quantity Surveying',
        'DAR': 'Diploma in Architecture',
        'DBT': 'Diploma in Building Technology',
      },
    },
    {
      'code': 'FCCI',
      'name': 'Faculty of Communication and Creative Industries (FCCI)',
      'short_name': 'Faculty of Communication and Creative Industries',
      'departments': [
        'Department of Communication',
        'Department of Creative Arts',
      ],
      'programmes': [
        'Bachelor of Communication (Honours) in Journalism',
        'Bachelor of Communication (Honours) in Media Studies',
        'Bachelor of Communication (Honours) in Public Relations',
        'Bachelor of Communication (Honours) in Broadcasting',
        'Bachelor of Creative Arts (Honours) in Graphic Design',
        'Bachelor of Creative Arts (Honours) in Fashion Design',
        'Diploma in Communication (Public Relations)',
        'Diploma in Communication (Broadcasting)',
        'Diploma in Graphic Design',
      ],
      'programme_codes': {
        'RJN': 'Bachelor of Communication (Honours) in Journalism',
        'RMD': 'Bachelor of Communication (Honours) in Media Studies',
        'RPR': 'Bachelor of Communication (Honours) in Public Relations',
        'RBR': 'Bachelor of Communication (Honours) in Broadcasting',
        'RGD': 'Bachelor of Creative Arts (Honours) in Graphic Design',
        'RFT': 'Bachelor of Creative Arts (Honours) in Fashion Design',
        'DPR': 'Diploma in Communication (Public Relations)',
        'DBR': 'Diploma in Communication (Broadcasting)',
        'DGD': 'Diploma in Graphic Design',
      },
    },
    {
      'code': 'FSSH',
      'name': 'Faculty of Social Science and Humanities (FSSH)',
      'short_name': 'Faculty of Social Science and Humanities',
      'departments': [
        'Department of Social Science',
        'Department of Hospitality Management',
        'Department of Humanities',
      ],
      'programmes': [
        'Bachelor of Social Science (Honours) in Psychology',
        'Bachelor of Hospitality Management (Honours)',
        'Bachelor of Tourism Management (Honours)',
        'Bachelor of Early Childhood Education (Honours)',
        'Bachelor of Arts (Honours) in English with Study Skills',
        'Diploma in Hospitality Management (Hotel Management)',
        'Diploma in Tourism Management',
        'Diploma in Early Childhood Education',
        'Diploma in Culinary Arts',
      ],
      'programme_codes': {
        'RPS': 'Bachelor of Social Science (Honours) in Psychology',
        'RHM': 'Bachelor of Hospitality Management (Honours)',
        'RTM': 'Bachelor of Tourism Management (Honours)',
        'REC': 'Bachelor of Early Childhood Education (Honours)',
        'RES': 'Bachelor of Arts (Honours) in English with Study Skills',
        'DHM': 'Diploma in Hospitality Management (Hotel Management)',
        'DTM': 'Diploma in Tourism Management',
        'DEC': 'Diploma in Early Childhood Education',
        'DCL': 'Diploma in Culinary Arts',
      },
    },
    {
      'code': 'CPUS',
      'name': 'Centre for Pre-University Studies (CPUS)',
      'short_name': 'Centre for Pre-University Studies',
      'departments': [
        'Department of Pre-University Studies',
      ],
      'programmes': [
        'Foundation in Science',
        'Foundation in Arts',
        'Foundation in Accounting',
        'Foundation in Business',
      ],
      'programme_codes': {
        'FSC': 'Foundation in Science',
        'FAR': 'Foundation in Arts',
        'FAC': 'Foundation in Accounting',
        'FBA': 'Foundation in Business',
      },
    },
  ];

  static const Map<String, Map<String, dynamic>> campusOfferings = {
    'Main Campus (Kuala Lumpur)': {
      'faculties': ['FOCS', 'FOAS', 'FAFB', 'FOET', 'FOBE', 'FCCI', 'FSSH', 'CPUS'],
    },
    'Penang Branch': {
      'faculties': ['FOCS', 'FAFB', 'FOET', 'FOBE', 'FCCI', 'FSSH', 'CPUS'],
      'programmes_by_faculty': {
        'FOCS': [
          'Bachelor of Software Engineering (Honours)',
          'Bachelor of Computer Science (Honours) in Data Science',
          'Bachelor of Information Technology (Honours) in Internet Technology',
          'Diploma in Computer Science',
          'Diploma in Information Technology',
        ],
        'FAFB': [
          'Bachelor of Accounting (Honours)',
          'Bachelor of Business (Honours) in Banking and Finance',
          'Bachelor of Business (Honours) in Marketing',
          'Bachelor of Business (Honours) in International Business',
          'Diploma in Accounting',
          'Diploma in Business Studies',
        ],
        'FOET': [
          'Bachelor of Electrical and Electronics Engineering with Honours',
          'Bachelor of Mechatronics Engineering with Honours',
          'Diploma in Electrical and Electronic Engineering',
          'Diploma in Mechanical Engineering',
        ],
        'FOBE': [
          'Diploma in Building Technology',
          'Diploma in Quantity Surveying',
        ],
        'FCCI': [
          'Bachelor of Communication (Honours) in Public Relations',
          'Diploma in Communication (Public Relations)',
          'Diploma in Graphic Design',
        ],
        'FSSH': [
          'Diploma in Hospitality Management (Hotel Management)',
          'Diploma in Tourism Management',
          'Diploma in Culinary Arts',
        ],
        'CPUS': [
          'Foundation in Science',
          'Foundation in Arts',
          'Foundation in Business',
        ],
      },
    },
    'Perak Branch': {
      'faculties': ['FOCS', 'FAFB', 'FCCI', 'FSSH', 'CPUS'],
      'programmes_by_faculty': {
        'FOCS': [
          'Bachelor of Information Technology (Honours) in Internet Technology',
          'Diploma in Computer Science',
          'Diploma in Information Technology',
        ],
        'FAFB': [
          'Bachelor of Accounting (Honours)',
          'Bachelor of Business (Honours) in Banking and Finance',
          'Bachelor of Business (Honours) in Marketing',
          'Diploma in Accounting',
          'Diploma in Business Studies',
        ],
        'FCCI': [
          'Bachelor of Communication (Honours) in Public Relations',
          'Diploma in Communication (Public Relations)',
        ],
        'FSSH': [
          'Bachelor of Social Science (Honours) in Psychology',
          'Bachelor of Early Childhood Education (Honours)',
          'Diploma in Hospitality Management (Hotel Management)',
          'Diploma in Tourism Management',
          'Diploma in Early Childhood Education',
        ],
        'CPUS': [
          'Foundation in Arts',
          'Foundation in Business',
        ],
      },
    },
    'Johor Branch': {
      'faculties': ['FOCS', 'FOAS', 'FAFB', 'FSSH', 'CPUS'],
      'programmes_by_faculty': {
        'FOCS': [
          'Bachelor of Information Technology (Honours) in Internet Technology',
          'Diploma in Computer Science',
          'Diploma in Information Technology',
        ],
        'FOAS': [
          'Bachelor of Science (Honours) in Bioscience with Chemistry',
          'Diploma in Science (Chemistry and Biology)',
        ],
        'FAFB': [
          'Bachelor of Accounting (Honours)',
          'Bachelor of Business (Honours) in Banking and Finance',
          'Diploma in Accounting',
          'Diploma in Business Studies',
        ],
        'FSSH': [
          'Diploma in Hospitality Management (Hotel Management)',
          'Diploma in Tourism Management',
        ],
        'CPUS': [
          'Foundation in Arts',
          'Foundation in Business',
        ],
      },
    },
    'Pahang Branch': {
      'faculties': ['FOCS', 'FAFB', 'CPUS'],
      'programmes_by_faculty': {
        'FOCS': [
          'Diploma in Information Technology',
        ],
        'FAFB': [
          'Bachelor of Accounting (Honours)',
          'Diploma in Accounting',
          'Diploma in Business Studies',
        ],
        'CPUS': [
          'Foundation in Business',
        ],
      },
    },
    'Sabah Branch': {
      'faculties': ['FOCS', 'FAFB', 'FSSH', 'CPUS'],
      'programmes_by_faculty': {
        'FOCS': [
          'Bachelor of Information Technology (Honours) in Internet Technology',
          'Diploma in Information Technology',
        ],
        'FAFB': [
          'Bachelor of Accounting (Honours)',
          'Bachelor of Business (Honours) in International Business',
          'Diploma in Accounting',
          'Diploma in Business Studies',
        ],
        'FSSH': [
          'Diploma in Hospitality Management (Hotel Management)',
        ],
        'CPUS': [
          'Foundation in Business',
        ],
      },
    },
  };

  /// Returns faculties available at a given campus
  static List<Map<String, dynamic>> getFacultiesForCampus(String? campus) {
    if (campus == null || campus.isEmpty) return faculties;
    final cfg = campusOfferings[campus];
    if (cfg == null) return faculties;

    final allowed = (cfg['faculties'] as List?)?.cast<String>() ?? [];
    return faculties.where((f) => allowed.contains(f['code'])).toList();
  }

  /// Returns programmes available for a given campus and faculty
  static List<String> getProgrammesForCampusAndFaculty(String? campus, String? facultyNameOrCode) {
    if (facultyNameOrCode == null || facultyNameOrCode.isEmpty) return [];

    // Find faculty
    Map<String, dynamic>? faculty;
    for (var f in faculties) {
      if (f['name'] == facultyNameOrCode || f['code'] == facultyNameOrCode) {
        faculty = f;
        break;
      }
    }
    if (faculty == null) return [];

    final fCode = faculty['code'] as String;
    if (campus != null && campusOfferings.containsKey(campus)) {
      final campusCfg = campusOfferings[campus]!;
      final progsByFaculty = campusCfg['programmes_by_faculty'] as Map<String, dynamic>?;
      if (progsByFaculty != null && progsByFaculty.containsKey(fCode)) {
        return (progsByFaculty[fCode] as List).cast<String>();
      }
    }

    return (faculty['programmes'] as List).cast<String>();
  }

  /// Returns programmes for a given faculty, optionally filtered by campus
  static List<String> getProgrammesForFaculty(String? facultyNameOrCode, {String? campus}) {
    return getProgrammesForCampusAndFaculty(campus, facultyNameOrCode);
  }

  /// Returns departments for a given faculty
  static List<String> getDepartmentsForFaculty(String? facultyNameOrCode) {
    if (facultyNameOrCode == null || facultyNameOrCode.isEmpty) return [];
    for (var f in faculties) {
      if (f['name'] == facultyNameOrCode || f['code'] == facultyNameOrCode) {
        return (f['departments'] as List).cast<String>();
      }
    }
    return [];
  }

  /// Resolves faculty code from full or partial name
  static String getFacultyCode(String? facultyNameOrCode) {
    if (facultyNameOrCode == null || facultyNameOrCode.trim().isEmpty) return '';
    final trimmed = facultyNameOrCode.trim();
    final parenMatch = RegExp(r'\(([^)]+)\)$').firstMatch(trimmed);
    if (parenMatch != null) {
      return parenMatch.group(1)!.trim();
    }
    for (var f in faculties) {
      if (f['code'] == trimmed || f['name'] == trimmed || f['short_name'] == trimmed) {
        return f['code'] as String;
      }
    }
    return trimmed;
  }

  /// Resolves programme code, returning code if available or fallback
  static String getProgrammeCode(String? programmeNameOrCode) {
    if (programmeNameOrCode == null || programmeNameOrCode.trim().isEmpty) return '';
    final trimmed = programmeNameOrCode.trim();
    if (programmeCodeMapping.containsKey(trimmed.toUpperCase())) {
      return trimmed.toUpperCase();
    }
    final code = getCodeForProgramme(trimmed);
    if (code != null) return code;
    return trimmed;
  }

  /// Resolves programme code from full name
  static String? getCodeForProgramme(String programmeName) {
    for (var entry in programmeCodeMapping.entries) {
      if (entry.value.toLowerCase() == programmeName.toLowerCase()) {
        return entry.key;
      }
    }
    return null;
  }

  /// Formats programme for display: "CODE — Full Name"
  static String formatProgrammeDisplay(String programmeName) {
    final code = getCodeForProgramme(programmeName);
    if (code != null) {
      return '$code — $programmeName';
    }
    return programmeName;
  }

  /// Resolves any faculty string (code, short name, or full name) to the canonical full dropdown name.
  static String? resolveCanonicalFacultyName(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    for (final f in faculties) {
      final name = f['name'] as String;
      final code = f['code'] as String;
      final shortName = f['short_name'] as String;
      if (name.toLowerCase() == trimmed.toLowerCase() ||
          code.toLowerCase() == trimmed.toLowerCase() ||
          shortName.toLowerCase() == trimmed.toLowerCase() ||
          trimmed.toUpperCase().contains('(${code.toUpperCase()})') ||
          (trimmed.toUpperCase() == code.toUpperCase())) {
        return name;
      }
    }
    // Substring fallback
    for (final f in faculties) {
      final name = f['name'] as String;
      final code = f['code'] as String;
      if (trimmed.toUpperCase().contains(code.toUpperCase())) {
        return name;
      }
    }
    return null;
  }

  /// Resolves any programme string (code like "RSW", partial, or full name) to the exact programme in the list.
  static String? resolveCanonicalProgrammeName(String? raw, {String? facultyName, String? campus}) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    final programmes = getProgrammesForFaculty(facultyName, campus: campus);
    if (programmes.isEmpty) return null;

    // 1. Direct exact match
    for (final p in programmes) {
      if (p.toLowerCase() == trimmed.toLowerCase()) return p;
    }

    // 2. If raw is a code like "RSW", check programmeCodeMapping
    final mappedFull = programmeCodeMapping[trimmed.toUpperCase()];
    if (mappedFull != null) {
      for (final p in programmes) {
        if (p.toLowerCase() == mappedFull.toLowerCase() || p.toLowerCase().contains(mappedFull.toLowerCase())) {
          return p;
        }
      }
    }

    // 3. Substring match
    for (final p in programmes) {
      if (p.toLowerCase().contains(trimmed.toLowerCase()) || trimmed.toLowerCase().contains(p.toLowerCase())) {
        return p;
      }
    }

    return null;
  }

  /// Resolves any department string to the exact department in the faculty's department list.
  static String? resolveCanonicalDepartmentName(String? raw, {String? facultyName}) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    final departments = getDepartmentsForFaculty(facultyName);
    if (departments.isEmpty) return null;

    // 1. Direct exact match
    for (final d in departments) {
      if (d.toLowerCase() == trimmed.toLowerCase()) return d;
    }

    // 2. Substring match
    for (final d in departments) {
      if (d.toLowerCase().contains(trimmed.toLowerCase()) || trimmed.toLowerCase().contains(d.toLowerCase())) {
        return d;
      }
    }

    return null;
  }
}

