import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefsUtil {
  static const List<String> userKeys = [
    'user_uid',
    'user_name',
    'user_username',
    'user_hp',
    'user_address',
    'med_dob',
    'med_blood',
    'med_weight',
    'med_height',
    'med_conditions',
    'med_medications',
    'ec_name',
    'ec_hp',
    'ec_relation',
    'user_photo',
    'isRegistered',
    'isGuest',
  ];

  static Future<void> clearUserData() async {
    final prefs = await SharedPreferences.getInstance();
    for (String key in userKeys) {
      await prefs.remove(key);
    }
  }

  static Future<void> updateUserData(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    data.forEach((key, value) {
      if (value is String) {
        prefs.setString(key, value);
      } else if (value is bool) {
        prefs.setBool(key, value);
      } else if (value is int) {
        prefs.setInt(key, value);
      } else if (value is double) {
        prefs.setDouble(key, value);
      }
    });
  }
}
