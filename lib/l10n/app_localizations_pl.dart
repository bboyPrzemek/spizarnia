// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get appTitle => 'Spiżarnia';

  @override
  String get statusGreen => 'Dużo';

  @override
  String get statusYellow => 'Średnio';

  @override
  String get statusRed => 'Kończy się';

  @override
  String get typeFood => 'Spożywcze';

  @override
  String get typeHousehold => 'Przemysłowe';

  @override
  String get searchHint => 'Szukaj produktu…';
}
