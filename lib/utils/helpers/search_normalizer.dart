class SearchNormalizer {
  SearchNormalizer._();

  static const Map<String, String> _vietnameseMap = {
    'àáạảãâầấậẩẫăằắặẳẵ': 'a',
    'èéẹẻẽêềếệểễ': 'e',
    'ìíịỉĩ': 'i',
    'òóọỏõôồốộổỗơờớợởỡ': 'o',
    'ùúụủũưừứựửữ': 'u',
    'ỳýỵỷỹ': 'y',
    'đ': 'd',
  };

  static String normalize(String value) {
    var result = value.toLowerCase();

    _vietnameseMap.forEach((characters, replacement) {
      for (final character in characters.split('')) {
        result = result.replaceAll(character, replacement);
      }
    });

    return result.trim().replaceAll(RegExp(r'\s+'), ' ');
  }
}
