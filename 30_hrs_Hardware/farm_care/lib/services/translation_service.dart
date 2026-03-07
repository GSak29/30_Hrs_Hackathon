import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TranslationService {
  static String selectedLanguage = 'en';

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    selectedLanguage = prefs.getString('language') ?? 'en';
  }

  static Future<void> setLanguage(String lang) async {
    selectedLanguage = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', lang);
  }

  static final Map<String, Map<String, String>> _translations = {
    'en': {
      'alert': 'Alert',
      'notifications': 'Notifications & Alerts',
      'history': 'Hardware Notification History',
      'unread': 'Unread',
      'read': 'Read',
      'no_notifications': 'No notifications in this tab.',
      'mark_as_read': 'Mark as Read',
      'close': 'Close',
      'select_language': 'Select Language',
      'english': 'English',
      'tamil': 'Tamil',
      'hindi': 'Hindi',
      // Common messages
      'soil_dry': 'Soil is dry! Water levels are low.',
      'motor_on': 'Motor turned ON successfully.',
      'motor_off': 'Motor turned OFF successfully.',
      'intrusion': 'Intrusion detected in the farm!',
      'rain_detected': 'Rain detected! Motor turned off automatically.',
      'low_temp': 'Low temperature alert.',
      'high_temp': 'High temperature alert.',
      'optimal_conditions': 'Optimal Conditions',
      'irrigation_required': 'Irrigation Required',
      'rain_expected_delayed': 'Rain Expected - Delayed',
      'awaiting_telemetry': 'Awaiting sensor telemetry...',
    },
    'ta': {
      'alert': 'எச்சரிக்கை',
      'notifications': 'அறிவிப்புகள் மற்றும் எச்சரிக்கைகள்',
      'history': 'வன்பொருள் அறிவிப்பு வரலாறு',
      'unread': 'படிக்காதவை',
      'read': 'படித்தவை',
      'no_notifications': 'இந்தத் தாவலில் அறிவிப்புகள் எதுவும் இல்லை.',
      'mark_as_read': 'படித்ததாகக் குறிக்கவும்',
      'close': 'மூடு',
      'select_language': 'மொழியைத் தேர்ந்தெடுக்கவும்',
      'english': 'ஆங்கிலம்',
      'tamil': 'தமிழ்',
      'hindi': 'இந்தி',
      'soil_dry': 'மண் உலர்ந்துள்ளது! நீர் மட்டம் குறைவாக உள்ளது.',
      'motor_on': 'மோட்டார் வெற்றிகரமாக இயக்கப்பட்டது.',
      'motor_off': 'மோட்டார் வெற்றிகரமாக அணைக்கப்பட்டது.',
      'intrusion': 'பண்ணையில் ஊடுருவல் கண்டறியப்பட்டுள்ளது!',
      'rain_detected': 'மழை பெய்கிறது! மோட்டார் தானாகவே அணைக்கப்பட்டது.',
      'low_temp': 'குறைந்த வெப்பநிலை எச்சரிக்கை.',
      'high_temp': 'அதிக வெப்பநிலை எச்சரிக்கை.',
      'optimal_conditions': 'சிறந்த நிலைமைகள்',
      'irrigation_required': 'பாசனம் தேவைப்படுகிறது',
      'rain_expected_delayed': 'மழை எதிர்பார்க்கப்படுகிறது - தாமதமானது',
      'awaiting_telemetry': 'சென்சார் டெலிமெட்ரிக்காக காத்திருக்கிறது...',
    },
    'hi': {
      'alert': 'चेतावनी',
      'notifications': 'सूचनाएं और अलर्ट',
      'history': 'हार्डवेयर अधिसूचना इतिहास',
      'unread': 'अपठित',
      'read': 'पढ़े गए',
      'no_notifications': 'इस टैब में कोई सूचना नहीं है।',
      'mark_as_read': 'पढ़ा हुआ मानें',
      'close': 'बंद करें',
      'select_language': 'भाषा चुनें',
      'english': 'अंग्रेज़ी',
      'tamil': 'तमिल',
      'hindi': 'हिंदी',
      'soil_dry': 'मिट्टी सूखी है! जल स्तर कम है।',
      'motor_on': 'मोटर सफलतापूर्वक चालू हो गई।',
      'motor_off': 'मोटर सफलतापूर्वक बंद हो गई।',
      'intrusion': 'खेत में घुसपैठ का पता चला!',
      'rain_detected': 'बारिश का पता चला! मोटर अपने आप बंद हो गई।',
      'low_temp': 'कम तापमान की चेतावनी।',
      'high_temp': 'उच्च तापमान की चेतावनी।',
      'optimal_conditions': 'इष्टतम स्थितियां',
      'irrigation_required': 'सिंचाई आवश्यक है',
      'rain_expected_delayed': 'बारिश की उम्मीद - देरी',
      'awaiting_telemetry': 'सेंसर टेलीमेट्री की प्रतीक्षा है...',
    }
  };

  static String translate(String text) {
    if (selectedLanguage == 'en') return text;
    
    String key = text.toLowerCase().trim();
    
    // Normalize key
    String normalizedKey = key.replaceAll('!', '').replaceAll('.', '').replaceAll(' ', '_');
    
    if (_translations[selectedLanguage]?.containsKey(normalizedKey) ?? false) {
      return _translations[selectedLanguage]![normalizedKey]!;
    }

    // Try partial matches for common phrases
    if (key.contains('soil is dry')) return _translations[selectedLanguage]?['soil_dry'] ?? text;
    if (key.contains('motor turned on') || key.contains('motor on')) return _translations[selectedLanguage]?['motor_on'] ?? text;
    if (key.contains('motor turned off') || key.contains('motor off')) return _translations[selectedLanguage]?['motor_off'] ?? text;
    if (key.contains('intrusion')) return _translations[selectedLanguage]?['intrusion'] ?? text;
    if (key.contains('rain')) return _translations[selectedLanguage]?['rain_detected'] ?? text;
    if (key.contains('high temperature')) return _translations[selectedLanguage]?['high_temp'] ?? text;
    if (key.contains('low temperature')) return _translations[selectedLanguage]?['low_temp'] ?? text;
    if (key.contains('optimal conditions')) return _translations[selectedLanguage]?['optimal_conditions'] ?? text;
    if (key.contains('irrigation required')) return _translations[selectedLanguage]?['irrigation_required'] ?? text;
    if (key.contains('rain expected') || key.contains('delayed')) return _translations[selectedLanguage]?['rain_expected_delayed'] ?? text;
    if (key.contains('awaiting') || key.contains('telemetry')) return _translations[selectedLanguage]?['awaiting_telemetry'] ?? text;
    if (key.contains('alert')) return _translations[selectedLanguage]?['alert'] ?? text;

    return text; // Return original if no translation found
  }
  
  static String translateUI(String key) {
    return _translations[selectedLanguage]?[key] ?? key;
  }
}
