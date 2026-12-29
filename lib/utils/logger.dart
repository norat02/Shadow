/// Logging helper.
///
/// Rule: never log message content, keys, SDP payloads with secrets, or tokens.
/// Only log event names and non-sensitive state.
class AppLogger {
  static void info(String msg) => _log('I', msg);
  static void warn(String msg) => _log('W', msg);
  static void error(String msg) => _log('E', msg);

  static void _log(String level, String msg) {
    // ignore: avoid_print
    print('[$level] $msg');
  }
}
