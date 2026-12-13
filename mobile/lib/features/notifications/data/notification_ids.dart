/// A notification id that stays the same for the same [key] on every run
/// and in every isolate (String.hashCode doesn't promise that): FNV-1a,
/// cut to 31 bits because Android ids are positive Java ints.
///
/// Keys: `bill:<id>:<yyyy-mm-dd>:<hh:mm>`, `rec:<id>:<yyyy-mm>`,
/// `bank:<fingerprint>`. The same key replaces its notification instead of
/// adding a second one.
int notificationId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}
