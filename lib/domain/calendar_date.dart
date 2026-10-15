extension CalendarDate on DateTime {
  /// Advances local calendar dates without treating a DST day as 24 hours.
  DateTime shiftCalendarDays(int days) => isUtc
      ? DateTime.utc(year, month, day + days, hour, minute, second, millisecond,
          microsecond)
      : DateTime(year, month, day + days, hour, minute, second, millisecond,
          microsecond);
}
