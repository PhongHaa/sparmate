/// Nhãn tiếng Việt cho các mã mà backend dùng.
class FightLabels {
  FightLabels._();

  static const disciplines = <String, String>{
    'boxing': 'Boxing',
    'muay_thai': 'Muay Thái',
    'kickboxing': 'Kickboxing',
    'mma': 'MMA',
    'bjj': 'Nhu thuật BJJ',
    'wrestling': 'Vật',
    'karate': 'Karate',
    'taekwondo': 'Taekwondo',
    'vovinam': 'Vovinam',
    'judo': 'Judo',
  };

  static const stances = <String, String>{
    'orthodox': 'Thuận (tay trái trước)',
    'southpaw': 'Nghịch (tay phải trước)',
    'switch': 'Đổi tấn linh hoạt',
  };

  static const skillLevels = <String, String>{
    'beginner': 'Tập sự',
    'amateur': 'Nghiệp dư',
    'pro': 'Chuyên nghiệp',
  };

  static String discipline(String code) => disciplines[code] ?? code;
  static String stance(String? code) => code == null ? 'Chưa rõ' : stances[code] ?? code;
  static String skill(String code) => skillLevels[code] ?? code;

  /// Hạng Elo hiển thị cho vui
  static String rank(int elo) {
    if (elo >= 1600) return 'Huyền thoại';
    if (elo >= 1450) return 'Cao thủ';
    if (elo >= 1300) return 'Lão luyện';
    if (elo >= 1200) return 'Võ sĩ';
    return 'Tân binh';
  }
}
