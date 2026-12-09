/// 重量單位列舉：公斤 (kg) 與磅 (lbs)
enum WeightUnit {
  kg,
  lbs;

  /// 顯示給使用者的單位文字
  String get label => name;

  /// 1 公斤等於幾磅（國際標準換算係數）
  static const double lbsPerKg = 2.20462262185;

  /// 將此單位的數值換算為公斤 (kg)
  double toKg(double value) {
    if (this == WeightUnit.kg) return value;
    return value / lbsPerKg;
  }

  /// 將公斤 (kg) 換算為此單位的數值
  double fromKg(double kgValue) {
    if (this == WeightUnit.kg) return kgValue;
    return kgValue * lbsPerKg;
  }

  /// 從字串安全解析單位，預設回傳 kg
  static WeightUnit fromString(String? raw) {
    if (raw == 'lbs') return WeightUnit.lbs;
    return WeightUnit.kg;
  }
}
