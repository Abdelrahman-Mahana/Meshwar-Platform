/// Short, speakable reference for a request or ticket.
///
/// Support conversations and phone calls need something a person can read
/// out. The stored id is a millisecond timestamp, so the last six characters
/// are what the rest of the app already shows for tickets.
String shortReferenceCode(String id) {
  final clean = id.trim();
  if (clean.length <= 6) return clean.toUpperCase();
  return clean.substring(clean.length - 6).toUpperCase();
}
