import 'package:intl/intl.dart';

import 'i18n.dart';
import 'session.dart';

// Same formats as frontend/src/utils/format.ts

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inr2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _plain = NumberFormat.decimalPattern('en_IN');

/// ₹1,00,000 (shows paise only when there are any)
String money(num? v) {
  final d = (v ?? 0).toDouble();
  return d == d.roundToDouble() ? _inr.format(d) : _inr2.format(d);
}

String plainNum(num v) => _plain.format(v);

DateTime parseDate(String iso) => DateTime.parse(iso.length == 10 ? '${iso}T00:00:00' : iso);

/// 14 Nov 2026 (Tamil month names when the app is in Tamil)
String fmtDate(String iso) => DateFormat('dd MMM yyyy', dateLocale).format(parseDate(iso));

/// Always English — the PDF font has no Tamil glyphs.
String fmtDateEn(String iso) => DateFormat('dd MMM yyyy', 'en_IN').format(parseDate(iso));

String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String today() => isoDate(DateTime.now());

String monthStart() => isoDate(DateTime(DateTime.now().year, DateTime.now().month, 1));

/// Label for chit month N given the group start date, e.g. "Oct 26"
String monthLabel(String startIso, int monthNo) {
  final s = parseDate(startIso);
  return DateFormat('MMM yy', dateLocale).format(DateTime(s.year, s.month + monthNo - 1, 1));
}

const idDocLabel = {
  'aadhaar': 'Aadhaar',
  'pan': 'PAN',
  'voter_id': 'Voter ID',
  'driving_licence': 'Driving licence',
  'passport': 'Passport',
  'ration_card': 'Ration card',
};

const modeLabel = {
  'cash': 'Cash',
  'upi': 'UPI',
  'bank': 'Bank',
  'cheque': 'Cheque',
  'auction': 'Auction adjust',
};

// Receipt header: each company's own details (set on the website → Company & Plan)
String get businessName => session.companyName ?? '';
String get businessLine => [session.companyAddress, if (session.companyPhone != null) 'Ph: ${session.companyPhone}']
    .whereType<String>()
    .where((s) => s.trim().isNotEmpty)
    .join(' · ');

/// App (product) name on the login screen and task switcher.
const productName = 'Zayrove Chits';

/// Display names in the current language (the maps above stay English for PDFs).
String docName(String? key) => tr(idDocLabel[key] ?? key ?? '');
String modeName(String key) => tr(modeLabel[key] ?? key);
