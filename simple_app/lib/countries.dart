// Generated country table (dial code and allowed national lengths). Length check only, not full carrier validation.
class Country { const Country(this.iso, this.name, this.dial, this.lens); final String iso, name, dial; final List<int> lens; String get flag => String.fromCharCodes(iso.codeUnits.map((c) => 0x1F1E6 + c - 65)); }
const countries = <Country>[
  Country('IN', 'India', '91', [10]),
  Country('US', 'United States', '1', [10]),
  Country('CA', 'Canada', '1', [10]),
  Country('GB', 'United Kingdom', '44', [10]),
  Country('AE', 'United Arab Emirates', '971', [9]),
  Country('SA', 'Saudi Arabia', '966', [9]),
  Country('QA', 'Qatar', '974', [8]),
  Country('KW', 'Kuwait', '965', [8]),
  Country('OM', 'Oman', '968', [8]),
  Country('BH', 'Bahrain', '973', [8]),
  Country('SG', 'Singapore', '65', [8]),
  Country('MY', 'Malaysia', '60', [9,10]),
  Country('AU', 'Australia', '61', [9]),
  Country('NZ', 'New Zealand', '64', [8,9,10]),
  Country('PK', 'Pakistan', '92', [10]),
  Country('BD', 'Bangladesh', '880', [10]),
  Country('LK', 'Sri Lanka', '94', [9]),
  Country('NP', 'Nepal', '977', [10]),
  Country('BT', 'Bhutan', '975', [8]),
  Country('MV', 'Maldives', '960', [7]),
  Country('ID', 'Indonesia', '62', [9,10,11,12]),
  Country('PH', 'Philippines', '63', [10]),
  Country('TH', 'Thailand', '66', [9]),
  Country('VN', 'Vietnam', '84', [9]),
  Country('HK', 'Hong Kong', '852', [8]),
  Country('CN', 'China', '86', [11]),
  Country('JP', 'Japan', '81', [10]),
  Country('KR', 'South Korea', '82', [9,10]),
  Country('DE', 'Germany', '49', [10,11]),
  Country('FR', 'France', '33', [9]),
  Country('IT', 'Italy', '39', [9,10]),
  Country('ES', 'Spain', '34', [9]),
  Country('NL', 'Netherlands', '31', [9]),
  Country('IE', 'Ireland', '353', [9]),
  Country('CH', 'Switzerland', '41', [9]),
  Country('SE', 'Sweden', '46', [9]),
  Country('NO', 'Norway', '47', [8]),
  Country('DK', 'Denmark', '45', [8]),
  Country('PT', 'Portugal', '351', [9]),
  Country('RU', 'Russia', '7', [10]),
  Country('KZ', 'Kazakhstan', '7', [10]),
  Country('TR', 'Turkey', '90', [10]),
  Country('IL', 'Israel', '972', [9]),
  Country('EG', 'Egypt', '20', [10]),
  Country('ZA', 'South Africa', '27', [9]),
  Country('NG', 'Nigeria', '234', [10]),
  Country('KE', 'Kenya', '254', [9]),
  Country('GH', 'Ghana', '233', [9]),
  Country('BR', 'Brazil', '55', [10,11]),
  Country('MX', 'Mexico', '52', [10]),
  Country('AR', 'Argentina', '54', [10]),
  Country('CL', 'Chile', '56', [9]),
  Country('CO', 'Colombia', '57', [10]),
  Country('PE', 'Peru', '51', [9]),
  Country('JO', 'Jordan', '962', [9]),
  Country('LB', 'Lebanon', '961', [7,8]),
  Country('IQ', 'Iraq', '964', [10]),
  Country('IR', 'Iran', '98', [10]),
  Country('AF', 'Afghanistan', '93', [9]),
  Country('MM', 'Myanmar', '95', [8,9,10]),
  Country('KH', 'Cambodia', '855', [8,9]),
  Country('TZ', 'Tanzania', '255', [9]),
  Country('UG', 'Uganda', '256', [9]),
  Country('ET', 'Ethiopia', '251', [9]),
  Country('MA', 'Morocco', '212', [9]),
  Country('DZ', 'Algeria', '213', [9]),
  Country('PL', 'Poland', '48', [9]),
  Country('CZ', 'Czechia', '420', [9]),
  Country('GR', 'Greece', '30', [10]),
  Country('AT', 'Austria', '43', [10,11,12,13]),
  Country('BE', 'Belgium', '32', [9]),
  Country('FI', 'Finland', '358', [9,10]),
  Country('UA', 'Ukraine', '380', [9]),
  Country('RO', 'Romania', '40', [9]),
  Country('HU', 'Hungary', '36', [9]),
];

Country countryOf(String iso) => countries.firstWhere((c) => c.iso == iso, orElse: () => countries.first);

/// Null when the number is fine, otherwise a short message for the field.
String? checkNational(Country c, String input) {
  final d = input.replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return 'Enter your WhatsApp number.';
  if (!c.lens.contains(d.length)) {
    final want = c.lens.length == 1 ? '${c.lens.first}' : '${c.lens.first} to ${c.lens.last}';
    return '${c.name} numbers have $want digits.';
  }
  if (c.iso == 'IN' && !RegExp(r'^[6-9]').hasMatch(d)) return 'Indian mobile numbers start with 6, 7, 8 or 9.';
  return null;
}

/// Full number as stored: country code plus national digits, no plus sign.
String fullNumber(Country c, String input) => c.dial + input.replaceAll(RegExp(r'\D'), '');

/// Splits a stored number into country and national digits. Old 10-digit numbers are India.
(Country, String) splitStored(String stored) {
  final d = stored.replaceAll(RegExp(r'\D'), '');
  if (RegExp(r'^[6-9]\d{9}$').hasMatch(d)) return (countryOf('IN'), d);
  final order = [...countries]..sort((a, b) => b.dial.length.compareTo(a.dial.length));
  for (final c in order) {
    if (d.startsWith(c.dial) && c.lens.contains(d.length - c.dial.length)) return (c, d.substring(c.dial.length));
  }
  return (countryOf('IN'), d.length > 10 ? d.substring(d.length - 10) : d);
}
