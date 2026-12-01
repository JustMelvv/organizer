import 'package:uuid/uuid.dart';

/// Helper for generating and validating time-sortable UUID v7 identifiers.
abstract final class UuidV7 {
  static const Uuid _uuid = Uuid();
  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Generates a new UUID v7 string.
  static String generate() => _uuid.v7();

  /// Returns true if [value] matches canonical UUID hex-hyphen format.
  static bool isValid(String value) => _uuidRegex.hasMatch(value);
}
