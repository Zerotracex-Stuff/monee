/// Currency metadata and static USD-based fallback rates.
class CurrencyInfo {
  final String code;
  final String name;
  final String symbol;
  const CurrencyInfo(this.code, this.name, this.symbol);
}

const List<CurrencyInfo> kCurrencies = [
  CurrencyInfo('USD', 'US Dollar', r'$'),
  CurrencyInfo('EUR', 'Euro', '€'),
  CurrencyInfo('GBP', 'British Pound', '£'),
  CurrencyInfo('JPY', 'Japanese Yen', '¥'),
  CurrencyInfo('INR', 'Indian Rupee', '₹'),
  CurrencyInfo('CNY', 'Chinese Yuan', '¥'),
  CurrencyInfo('AUD', 'Australian Dollar', r'A$'),
  CurrencyInfo('CAD', 'Canadian Dollar', r'C$'),
  CurrencyInfo('CHF', 'Swiss Franc', 'Fr'),
  CurrencyInfo('SGD', 'Singapore Dollar', r'S$'),
  CurrencyInfo('HKD', 'Hong Kong Dollar', r'HK$'),
  CurrencyInfo('NZD', 'New Zealand Dollar', r'NZ$'),
  CurrencyInfo('SEK', 'Swedish Krona', 'kr'),
  CurrencyInfo('NOK', 'Norwegian Krone', 'kr'),
  CurrencyInfo('DKK', 'Danish Krone', 'kr'),
  CurrencyInfo('PLN', 'Polish Zloty', 'zł'),
  CurrencyInfo('CZK', 'Czech Koruna', 'Kč'),
  CurrencyInfo('HUF', 'Hungarian Forint', 'Ft'),
  CurrencyInfo('RON', 'Romanian Leu', 'lei'),
  CurrencyInfo('TRY', 'Turkish Lira', '₺'),
  CurrencyInfo('RUB', 'Russian Ruble', '₽'),
  CurrencyInfo('UAH', 'Ukrainian Hryvnia', '₴'),
  CurrencyInfo('ILS', 'Israeli Shekel', '₪'),
  CurrencyInfo('AED', 'UAE Dirham', 'د.إ'),
  CurrencyInfo('SAR', 'Saudi Riyal', '﷼'),
  CurrencyInfo('QAR', 'Qatari Riyal', 'ر.ق'),
  CurrencyInfo('KWD', 'Kuwaiti Dinar', 'د.ك'),
  CurrencyInfo('EGP', 'Egyptian Pound', 'E£'),
  CurrencyInfo('ZAR', 'South African Rand', 'R'),
  CurrencyInfo('NGN', 'Nigerian Naira', '₦'),
  CurrencyInfo('KES', 'Kenyan Shilling', 'KSh'),
  CurrencyInfo('GHS', 'Ghanaian Cedi', '₵'),
  CurrencyInfo('MAD', 'Moroccan Dirham', 'د.م.'),
  CurrencyInfo('BRL', 'Brazilian Real', r'R$'),
  CurrencyInfo('MXN', 'Mexican Peso', r'MX$'),
  CurrencyInfo('ARS', 'Argentine Peso', r'AR$'),
  CurrencyInfo('CLP', 'Chilean Peso', r'CL$'),
  CurrencyInfo('COP', 'Colombian Peso', r'CO$'),
  CurrencyInfo('PEN', 'Peruvian Sol', 'S/'),
  CurrencyInfo('KRW', 'South Korean Won', '₩'),
  CurrencyInfo('THB', 'Thai Baht', '฿'),
  CurrencyInfo('VND', 'Vietnamese Dong', '₫'),
  CurrencyInfo('IDR', 'Indonesian Rupiah', 'Rp'),
  CurrencyInfo('MYR', 'Malaysian Ringgit', 'RM'),
  CurrencyInfo('PHP', 'Philippine Peso', '₱'),
  CurrencyInfo('TWD', 'New Taiwan Dollar', r'NT$'),
  CurrencyInfo('PKR', 'Pakistani Rupee', '₨'),
  CurrencyInfo('BDT', 'Bangladeshi Taka', '৳'),
  CurrencyInfo('LKR', 'Sri Lankan Rupee', 'Rs'),
  CurrencyInfo('NPR', 'Nepalese Rupee', 'रू'),
  CurrencyInfo('KZT', 'Kazakhstani Tenge', '₸'),
  CurrencyInfo('ISK', 'Icelandic Krona', 'kr'),
  CurrencyInfo('BHD', 'Bahraini Dinar', 'BD'),
  CurrencyInfo('OMR', 'Omani Rial', 'ر.ع.'),
  CurrencyInfo('JOD', 'Jordanian Dinar', 'JD'),
  CurrencyInfo('LBP', 'Lebanese Pound', 'L£'),
  CurrencyInfo('XAF', 'Central African CFA Franc', 'FCFA'),
  CurrencyInfo('XOF', 'West African CFA Franc', 'CFA'),
];

/// Units of each currency per 1 USD (approximate fallback table).
const Map<String, double> kFallbackRates = {
  'USD': 1.0,
  'EUR': 0.92,
  'GBP': 0.79,
  'JPY': 149.0,
  'INR': 83.2,
  'CNY': 7.24,
  'AUD': 1.52,
  'CAD': 1.36,
  'CHF': 0.88,
  'SGD': 1.34,
  'HKD': 7.82,
  'NZD': 1.64,
  'SEK': 10.5,
  'NOK': 10.6,
  'DKK': 6.87,
  'PLN': 3.98,
  'CZK': 23.2,
  'HUF': 356.0,
  'RON': 4.58,
  'TRY': 32.1,
  'RUB': 92.5,
  'UAH': 41.3,
  'ILS': 3.72,
  'AED': 3.67,
  'SAR': 3.75,
  'QAR': 3.64,
  'KWD': 0.31,
  'EGP': 47.6,
  'ZAR': 18.7,
  'NGN': 1450.0,
  'KES': 131.0,
  'GHS': 14.8,
  'MAD': 10.1,
  'BRL': 5.15,
  'MXN': 17.1,
  'ARS': 870.0,
  'CLP': 940.0,
  'COP': 3950.0,
  'PEN': 3.72,
  'KRW': 1345.0,
  'THB': 35.8,
  'VND': 24800.0,
  'IDR': 15800.0,
  'MYR': 4.72,
  'PHP': 56.5,
  'TWD': 32.1,
  'PKR': 278.0,
  'BDT': 110.0,
  'LKR': 325.0,
  'NPR': 133.0,
  'KZT': 455.0,
  'ISK': 138.0,
  'BHD': 0.376,
  'OMR': 0.385,
  'JOD': 0.709,
  'LBP': 89500.0,
  'XAF': 604.0,
  'XOF': 604.0,
};

String currencySymbol(String code) {
  for (final c in kCurrencies) {
    if (c.code == code) return c.symbol;
  }
  return code;
}

String currencyName(String code) {
  for (final c in kCurrencies) {
    if (c.code == code) return '${c.name} ($code)';
  }
  return code;
}
