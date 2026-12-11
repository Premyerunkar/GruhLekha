import 'package:flutter/material.dart';

/// Centralized Financial Year Configuration (Configurable Day & Month)
class FinancialYearConfig {
  /// Financial Year Start Month (Default: 4 -> April)
  static const int fyStartMonth = 4;

  /// Financial Year Start Day (Default: 1 -> 1st)
  static const int fyStartDay = 1;

  /// Calculates the Financial Year Start Year for any date [date]
  static int getFyStartYear([DateTime? date]) {
    final now = date ?? TestDateConfig.now();
    if (now.month > fyStartMonth || (now.month == fyStartMonth && now.day >= fyStartDay)) {
      return now.year;
    } else {
      return now.year - 1;
    }
  }

  /// Returns the Financial Year Start Date (April 1st of current FY) for any date [date]
  static DateTime getFyStartDate([DateTime? date]) {
    final startYear = getFyStartYear(date);
    return DateTime(startYear, fyStartMonth, fyStartDay);
  }

  /// Returns the current dynamic Financial Year string (e.g., "2025 - 2026 (Current FY)")
  static String getCurrentFyString([DateTime? date]) {
    final startYear = getFyStartYear(date);
    return '$startYear - ${startYear + 1} (Current FY)';
  }

  /// Returns the previous dynamic Financial Year string (e.g., "2024 - 2025 (Previous FY)")
  static String getPreviousFyString([DateTime? date]) {
    final startYear = getFyStartYear(date) - 1;
    return '$startYear - ${startYear + 1} (Previous FY)';
  }
}

/// Centralized Testing Override for Date Simulation
class TestDateConfig {
  /// Set to [true] to enable simulated date for testing FY transitions.
  /// Set to [false] for normal live application operation.
  static const bool isTestingMockDate = false;

  /// Set your mock date here to test different Financial Years:
  /// Example: DateTime(2026, 4, 15) tests FY 2026 - 2027 after April 1st.
  static final DateTime mockTestDate = DateTime(2026, 4, 15);

  /// Returns either the simulated mock test date or current live DateTime.now()
  static DateTime now() {
    if (isTestingMockDate) {
      return mockTestDate;
    }
    return DateTime.now();
  }
}
