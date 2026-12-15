enum AttendanceType {
  checkIn,
  checkOut,
}

extension AttendanceTypeExtension on AttendanceType {
  String get label {
    switch (this) {
      case AttendanceType.checkIn:
        return 'CHECK IN';

      case AttendanceType.checkOut:
        return 'CHECK OUT';
    }
  }

  String get apiValue {
    switch (this) {
      case AttendanceType.checkIn:
        return 'CHECK_IN';

      case AttendanceType.checkOut:
        return 'CHECK_OUT';
    }
  }
}