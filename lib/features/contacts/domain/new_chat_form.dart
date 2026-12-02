/// Normalizes a typed phone number for `importContacts`.
String normalizePhoneNumber(String raw) {
  return raw.replaceAll(RegExp(r'[\s\-().]'), '');
}

/// Validates a new-contact form. Returns the first problem, if any.
String? validateNewContact({
  required String phoneNumber,
  required String firstName,
}) {
  final phone = normalizePhoneNumber(phoneNumber);
  if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(phone)) {
    return 'Enter a valid phone number with country code.';
  }
  if (firstName.trim().isEmpty) {
    return 'Enter a first name.';
  }
  return null;
}

/// Validates a username lookup.
String? validateUsername(String username) {
  final trimmed = username.trim().replaceFirst(RegExp(r'^@'), '');
  if (!RegExp(r'^[A-Za-z0-9_]{2,}$').hasMatch(trimmed)) {
    return 'Enter a valid username.';
  }
  return null;
}

/// Strips a leading `@` for lookup calls.
String normalizeUsername(String username) {
  return username.trim().replaceFirst(RegExp(r'^@'), '');
}
