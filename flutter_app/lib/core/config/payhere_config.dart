import 'package:flutter_dotenv/flutter_dotenv.dart';

class PayHereConfig {
  static String get merchantId => dotenv.env['PAYHERE_MERCHANT_ID'] ?? '';
  static String get merchantSecret => dotenv.env['PAYHERE_MERCHANT_SECRET'] ?? '';
  static bool get isSandbox => dotenv.env['PAYHERE_MODE'] != 'production';
  
}
