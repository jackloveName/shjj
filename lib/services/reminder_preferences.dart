import 'package:shared_preferences/shared_preferences.dart';

abstract final class ReminderPreferences {
  static const defaultLeadDays = 1;
  static const options = <int>[0, 1, 3, 7];
  static const _leadDaysKey = 'shjj.reminder.leadDays';

  static Future<int> load() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getInt(_leadDaysKey);
    return options.contains(stored) ? stored! : defaultLeadDays;
  }

  static Future<void> save(int leadDays) async {
    if (!options.contains(leadDays)) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_leadDaysKey, leadDays);
  }

  static String label(int leadDays) {
    return leadDays == 0 ? '当天提醒' : '提前 $leadDays 天';
  }
}
