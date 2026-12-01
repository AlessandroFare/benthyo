import 'package:supabase_flutter/supabase_flutter.dart';

/// Whether a PostgREST failure is worth queueing for a later retry.
///
/// A row the server *refused* (RLS, constraint, bad enum) carries the Postgres
/// SQLSTATE in [PostgrestException.code] — five characters, e.g. `'42501'` or
/// `'23505'` — and retrying that forever would hide the reason from the diver.
/// A failure of the host itself has no structured body, so the client falls
/// back to the HTTP status as `code`: exactly three digits, e.g. `'503'`. That
/// one is transient and belongs in the offline queue.
bool isTransientPostgrestFailure(PostgrestException error) {
  final code = error.code;
  if (code == null || code.length != 3) return false;
  final status = int.tryParse(code);
  return status != null && status >= 500;
}
