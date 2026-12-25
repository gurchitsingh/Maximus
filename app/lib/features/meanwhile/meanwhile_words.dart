import '../../data/models/meanwhile.dart';

/// "300 BCE" for years before the common era.
String yearLabel(int year) => year < 0 ? '${-year} BCE' : '$year';

/// The year Explore shows and the screen opens on: 1799 (Napoleon in Paris,
/// Ranjit Singh in Lahore), else the first. [years] must not be empty.
int featuredIndex(List<MeanwhileYear> years) {
  final i = years.indexWhere((y) => y.year == 1799);
  return i < 0 ? 0 : i;
}
