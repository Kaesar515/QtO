import 'package:drift/drift.dart';

@DataClassName('PinnedLabel')
class PinnedLabels extends Table {
  TextColumn get label => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {label};
}
