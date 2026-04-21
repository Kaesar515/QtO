import 'package:drift/drift.dart';

@DataClassName('AppLabel')
class Labels extends Table {
  TextColumn get name => text()();
  IntColumn get defaultColorIndex => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {name};
}
