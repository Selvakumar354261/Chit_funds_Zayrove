import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'transliterate.dart';

/// English / Tamil switch.
///
/// The English text itself is the key: tr('Save') → 'சேமி' in Tamil.
/// Placeholders use {name}: tr('{n} groups', {'n': 5}).
/// Anything missing from the Tamil table falls back to English.
class LangController extends ValueNotifier<String> {
  LangController() : super('en');
  static const _key = 'chit_lang';

  Future<void> load() async {
    final v = (await SharedPreferences.getInstance()).getString(_key);
    if (v == 'ta') value = 'ta';
  }

  Future<void> toggle() async {
    value = value == 'ta' ? 'en' : 'ta';
    _rebuildAll();
    await (await SharedPreferences.getInstance()).setString(_key, value);
  }

  /// tr() reads a global, so mark every widget dirty to redraw the open screens in the new language
  /// (without resetting the navigation stack).
  void _rebuildAll() {
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(mark);
  }
}

final langController = LangController();

bool get isTamil => langController.value == 'ta';

/// Locale for intl date formats.
String get dateLocale => isTamil ? 'ta' : 'en_IN';

String tr(String en, [Map<String, Object?> args = const {}]) {
  var s = isTamil ? (_ta[en] ?? en) : en;
  args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

/// A person's name in the current language: the saved Tamil name, else an automatic
/// conversion of the English one (until someone saves a corrected Tamil name).
String nm(String en, String? ta, [String? ref]) {
  final r = ref?.trim() ?? '';
  if (!isTamil) return withRef(en, r);
  final name = (ta != null && ta.trim().isNotEmpty) ? ta : toTamil(en);
  return withRef(name, r.isEmpty ? null : toTamil(r));
}

/// Customer name with the referrer in brackets, e.g. "Ravi (Kumar)".
String withRef(String name, String? ref) =>
    (ref == null || ref.trim().isEmpty) ? name : '$name (${ref.trim()})';

const _ta = <String, String>{
  // ---- auctions / agent
  'Commission earned': 'சம்பாதித்த கமிஷன்',
  '{a} more as members pay in full': 'உறுப்பினர்கள் முழுமையாகச் செலுத்தும்போது இன்னும் {a}',
  'This is me (admin)': 'இது நான் (நிர்வாகி)',
  'Installments I pay on my own tickets are taken from My Balance': 'என் சீட்டுகளுக்கு நான் செலுத்தும் தவணை என் இருப்பில் இருந்து கழிக்கப்படும்',
  'My Balance': 'என் இருப்பு',
  '+ Add money': '+ பணம் சேர்',
  '− Take out': '− பணம் எடு',
  'Add money': 'பணம் சேர்',
  'Take out': 'பணம் எடு',
  'Add money to My Balance': 'என் இருப்பில் பணம் சேர்',
  'Take money out of My Balance': 'என் இருப்பில் இருந்து பணம் எடு',
  'Current balance': 'தற்போதைய இருப்பு',
  'Money added': 'சேர்த்த பணம்',
  'Commission from auctions': 'ஏல கமிஷன்',
  'My installments paid': 'நான் செலுத்திய தவணை',
  'My installments': 'என் தவணை',
  'Money taken out': 'எடுத்த பணம்',
  'History': 'வரலாறு',
  'Added': 'சேர்த்தது',
  'Taken out': 'எடுத்தது',
  'My installment': 'என் தவணை',
  'Commission': 'கமிஷன்',
  'Everyone has paid': 'அனைவரும் செலுத்திவிட்டனர்',
  '{n} to pay {a}': '{n} பேர் {a} செலுத்த வேண்டும்',
  'Running month': 'நடப்பு மாதம்',
  'Total to pay so far': 'இதுவரை செலுத்த வேண்டியது',
  'Paid extra (advance)': 'கூடுதல் (முன்பணம்)',
  'Balance to pay': 'செலுத்த வேண்டிய மீதி',
  'Month by month': 'மாதவாரியாக',
  'Payments (receipts)': 'வசூல் (ரசீதுகள்)',
  'Paid in advance': 'முன்பணம்',
  'Not started': 'தொடங்கவில்லை',
  'Paid': 'செலுத்தியது',
  'Part paid': 'பகுதி செலுத்தியது',
  'Not paid': 'செலுத்தவில்லை',
  'TOOK CHIT': 'சீட்டு எடுத்தார்',
  '(auction month)': '(ஏல மாதம்)',
  'Month view': 'மாத பார்வை',
  'All months': 'எல்லா மாதங்கள்',
  'Each member pays {a}': 'ஒவ்வொருவரும் {a} செலுத்த வேண்டும்',
  'Month not started': 'மாதம் தொடங்கவில்லை',
  'Auction details': 'ஏல விவரம்',
  'Each member pays': 'ஒவ்வொருவரும் செலுத்துவது',
  'Paid to winner': 'எடுத்தவருக்கு கொடுத்தது',
  'Upcoming': 'வரவிருக்கிறது',
  'Not recorded': 'பதிவு இல்லை',
  'NOW': 'இப்போது',
  'Chit taken in month {m} · {d}': '{m}-ஆம் மாதம் சீட்டு எடுத்தார் · {d}',
  '+ Commission': '+ கமிஷன்',
  'M{m} installment ({a} ÷ {n})': 'M{m} தவணை ({a} ÷ {n})',
  'Already paid for M{m} before the auction': 'ஏலத்திற்கு முன் M{m}-க்கு செலுத்தியது',
  'Balance of M{m} — deducted from payout': 'M{m} மீதி — கொடுக்கும் தொகையில் கழிப்பு',
  'Paid to customer': 'வாடிக்கையாளருக்கு கொடுத்தது',
  'Installment (until auction)': 'தவணை (ஏலம் வரை)',
  'Chit value ÷ months': 'சீட்டு மதிப்பு ÷ மாதங்கள்',
  'month': 'மாதம்',
  'Commission (%)': 'கமிஷன் (%)',
  'e.g. 10': 'உதா. 10',
  '0 to 99': '0 முதல் 99',
  'For every auction in this group': 'இந்த குழுவின் ஒவ்வொரு ஏலத்திற்கும்',
  '= {a} · bidding starts at {b}': '= {a} · ஏலம் {b}-இல் தொடங்கும்',
  'Auction amount cannot be more than {a}': 'ஏலத் தொகை {a}-க்கு மேல் இருக்கக்கூடாது',
  'Auction amount (₹)': 'ஏலத் தொகை (₹)',
  'Bidding starts at {a}': 'ஏலம் {a}-இல் தொடங்கும்',
  '+ Commission ({p}%)': '+ கமிஷன் ({p}%)',
  'Edit group': 'குழுவைத் திருத்து',
  'Saved auctions keep their commission': 'பதிவான ஏலங்களின் கமிஷன் மாறாது',
  '{a} · {b} months · {c}/month · {p}% commission · started {d}': '{a} · {b} மாதங்கள் · {c}/மாதம் · {p}% கமிஷன் · தொடக்கம் {d}',
  'Logins': 'உள்நுழைவுகள்',
  'New login': 'புதிய உள்நுழைவு',
  'Edit login · {u}': 'உள்நுழைவு திருத்து · {u}',
  'Delete login "{u}"?': '"{u}" உள்நுழைவை நீக்கவா?',
  'Admins see everything · Agents see only how much each customer has to pay': 'நிர்வாகி எல்லாவற்றையும் பார்க்கலாம் · முகவர் வாடிக்கையாளர் நிலுவை மட்டும் பார்க்கலாம்',
  '(you)': '(நீங்கள்)',
  'Admin': 'நிர்வாகி',
  'Agent': 'முகவர்',
  'Role': 'பங்கு',
  'Agent — customer dues only': 'முகவர் — நிலுவை மட்டும்',
  'Admin — full access': 'நிர்வாகி — முழு அணுகல்',
  'New password': 'புதிய கடவுச்சொல்',
  'min 6 characters': 'குறைந்தது 6 எழுத்துகள்',
  'leave empty to keep the current one': 'மாற்ற வேண்டாம் என்றால் காலியாக விடவும்',
  'Username min 3 characters, password min 6': 'பயனர் பெயர் குறைந்தது 3, கடவுச்சொல் குறைந்தது 6 எழுத்துகள்',
  'Password must be at least 6 characters': 'கடவுச்சொல் குறைந்தது 6 எழுத்துகள் வேண்டும்',
  'Member since {d}': 'உறுப்பினர் முதல் {d}',
  'View copy': 'நகலைப் பார்',
  'No copy': 'நகல் இல்லை',
  'CUSTOMER ID': 'வாடிக்கையாளர் எண்',
  'Commission (₹)': 'கமிஷன் (₹)',
  'Subtracted from amount taken': 'எடுத்த தொகையில் கழிக்கப்படும்',
  'Commission must be less than the amount taken': 'கமிஷன் எடுத்த தொகையை விட குறைவாக இருக்க வேண்டும்',
  'Amount taken': 'எடுத்த தொகை',
  '− Commission': '− கமிஷன்',
  'Auction amount': 'ஏலத் தொகை',
  'Each ticket pays this month (÷ {n})': 'இந்த மாதம் ஒவ்வொரு சீட்டும் செலுத்த வேண்டியது (÷ {n})',
  '− Winner\'s own share': '− ஏலம் எடுத்தவரின் பங்கு',
  'Pay to winner': 'ஏலம் எடுத்தவருக்கு கொடுக்க வேண்டியது',
  'Commission {a}': 'கமிஷன் {a}',
  'Per ticket {a}': 'ஒரு சீட்டுக்கு {a}',
  'Payout {a}': 'கொடுப்பது {a}',
  'Auction adjust': 'ஏலத்தில் கழிப்பு',
  'Customer Dues': 'வாடிக்கையாளர் நிலுவை',
  'Search name, phone or group': 'பெயர், கைபேசி அல்லது குழு தேடு',
  'Only customers with dues': 'நிலுவை உள்ளவர்கள் மட்டும்',
  'Total to collect': 'வசூலிக்க வேண்டிய மொத்தம்',
  'Customers with dues': 'நிலுவை உள்ள வாடிக்கையாளர்கள்',
  'This month': 'இந்த மாதம்',
  'Auction': 'ஏலம்',
  'Record auction': 'ஏலம் பதிவு',
  'Auction date': 'ஏல தேதி',
  'Taken by': 'எடுத்தவர்',
  'Amount taken (₹)': 'எடுத்த தொகை (₹)',
  'Discount: {a}': 'தள்ளுபடி: {a}',
  'Chit value {a}': 'சீட்டு மதிப்பு {a}',
  'Note (optional)': 'குறிப்பு (விருப்பம்)',
  'Save auction': 'ஏலத்தைச் சேமி',
  'Auction saved': 'ஏலம் சேமிக்கப்பட்டது',
  'Auction history': 'ஏல வரலாறு',
  '{a} of {b} months done': '{b} மாதங்களில் {a} முடிந்தது',
  'No auctions recorded yet': 'இன்னும் ஏலம் பதிவு இல்லை',
  'All months are auctioned.': 'எல்லா மாதங்களும் ஏலம் முடிந்தது.',
  'Every ticket has already taken the chit.': 'எல்லா சீட்டுகளும் ஏற்கனவே எடுக்கப்பட்டது.',
  'Delete month {m} auction?': '{m}-ஆம் மாத ஏலத்தை நீக்கவா?',
  'Select month, ticket and amount': 'மாதம், சீட்டு, தொகை தேர்வு செய்யவும்',
  'Chit taken: M{m} · {a}': 'சீட்டு எடுத்தது: M{m} · {a}',
  'Chit taken in month {m} for {a} on {d}': '{m}-ஆம் மாதம் {d} அன்று {a}-க்கு சீட்டு எடுத்தார்',
  'Chit not taken yet': 'இன்னும் சீட்டு எடுக்கவில்லை',
  // ---- navigation / app bar
  'Overview': 'கண்ணோட்டம்',
  'Dashboard': 'முகப்பு',
  'Chit Groups': 'சீட்டு குழுக்கள்',
  'Groups': 'குழுக்கள்',
  'Members': 'உறுப்பினர்கள்',
  'Payments': 'வசூல்',
  'Reports': 'அறிக்கைகள்',
  'Switch to light mode': 'வெளிர் நிறத்திற்கு மாற்று',
  'Switch to dark mode': 'இருண்ட நிறத்திற்கு மாற்று',
  'Light mode': 'வெளிர் நிறம்',
  'Dark mode': 'இருண்ட நிறம்',
  'Switch to Tamil': 'தமிழுக்கு மாற்று',
  'Switch to English': 'ஆங்கிலத்திற்கு மாற்று',
  'Logout': 'வெளியேறு',
  'Logout?': 'வெளியேற வேண்டுமா?',

  // ---- common
  'OK': 'சரி',
  'Cancel': 'ரத்து',
  'Save': 'சேமி',
  'Saving…': 'சேமிக்கிறது…',
  'Delete': 'நீக்கு',
  'Edit': 'திருத்து',
  'Remove': 'அகற்று',
  'Add': 'சேர்',
  'Call': 'அழை',
  'Print': 'அச்சிடு',
  'View': 'பார்',
  'Retry': 'மீண்டும் முயற்சி',
  'Required': 'கட்டாயம்',
  'Total': 'மொத்தம்',
  'From': 'முதல்',
  'To': 'வரை',
  'Date': 'தேதி',
  'Month': 'மாதம்',
  'Months': 'மாதங்கள்',
  'Note': 'குறிப்பு',
  'Open': 'காலி',
  'Live': 'நேரலை',
  'Nil': 'இல்லை',
  'Missing': 'இல்லை',
  'active': 'செயலில்',
  'closed': 'மூடப்பட்டது',
  'Active': 'செயலில்',
  'Closed': 'மூடப்பட்டவை',
  'All': 'அனைத்தும்',
  'paid': 'செலுத்தியது',
  'partial': 'பகுதி',
  'due': 'நிலுவை',
  'Cannot reach the server. Check the server address and your network.':
      'சர்வரை அணுக முடியவில்லை. சர்வர் முகவரி மற்றும் இணையத்தைச் சரிபார்க்கவும்.',
  'Server address is not set': 'சர்வர் முகவரி அமைக்கப்படவில்லை',

  // ---- login
  'Super admin: please use the website.': 'சூப்பர் அட்மின்: இணையதளத்தைப் பயன்படுத்தவும்.',
  'Subscription expired. You can view your data, but adding or changing anything is locked. Please renew.':
      'சந்தா காலாவதியானது. தரவைப் பார்க்கலாம், ஆனால் புதிதாகச் சேர்க்கவோ மாற்றவோ முடியாது. புதுப்பிக்கவும்.',
  'Your plan ended on {date}. The app becomes read-only in {n} days. Please renew.':
      'உங்கள் திட்டம் {date} அன்று முடிந்தது. {n} நாட்களில் செயலி படிக்க மட்டும் ஆகும். புதுப்பிக்கவும்.',
  'Free trial ends in {n} days ({date}).': 'இலவச சோதனை {n} நாட்களில் முடியும் ({date}).',
  'Your plan ends in {n} days ({date}).': 'உங்கள் திட்டம் {n} நாட்களில் முடியும் ({date}).',
  'This account is suspended. Please contact support.': 'இந்தக் கணக்கு நிறுத்தி வைக்கப்பட்டுள்ளது. ஆதரவைத் தொடர்பு கொள்ளவும்.',
  'Welcome back! Please sign in to continue.': 'மீண்டும் வருக! தொடர உள்நுழையவும்.',
  'Username': 'பயனர் பெயர்',
  'Password': 'கடவுச்சொல்',
  'Login': 'உள்நுழை',
  'Signing in…': 'உள்நுழைகிறது…',
  'Server: {url}': 'சர்வர்: {url}',
  'Server address': 'சர்வர் முகவரி',
  "Phone: use your computer's Wi-Fi IP, e.g. http://192.168.1.10:8000\nHosted: https://your-domain.com":
      'போன்: கணினியின் Wi-Fi IP, எ.கா. http://192.168.1.10:8000\nஆன்லைன்: https://your-domain.com',

  // ---- dashboard
  'This Month': 'இந்த மாதம்',
  ' collected today': ' இன்று வசூல்',
  'Active Groups': 'செயலில் உள்ள குழுக்கள்',
  '{n} groups in total': 'மொத்தம் {n} குழுக்கள்',
  'Pending Dues': 'நிலுவைத் தொகை',
  ' collection rate': ' வசூல் விகிதம்',
  '{a} of {b} tickets filled': '{b} டிக்கெட்டுகளில் {a} நிரம்பியது',
  'Chit Value by Group': 'குழு வாரியான சீட்டுத் தொகை',
  '{n} active': '{n} செயலில்',
  'Total Chit Value': 'மொத்த சீட்டுத் தொகை',
  'No groups yet': 'இன்னும் குழுக்கள் இல்லை',
  'Group Collection Progress': 'குழு வசூல் நிலை',
  'Collected / Due': 'வசூல் / நிலுவை',
  'No active groups': 'செயலில் உள்ள குழுக்கள் இல்லை',
  'Overall Collection Rate': 'மொத்த வசூல் விகிதம்',
  'Recent Payments': 'சமீபத்திய வசூல்',
  'No payments yet': 'இன்னும் வசூல் இல்லை',
  'Collect payment': 'பணம் வசூலி',

  // ---- groups
  '{n} groups': '{n} குழுக்கள்',
  'New group': 'புதிய குழு',
  'No groups. Create your first chit group.': 'குழுக்கள் இல்லை. உங்கள் முதல் சீட்டு குழுவை உருவாக்குங்கள்.',
  '{a}/month · from {b}': '{a}/மாதம் · {b} முதல்',
  'Tickets': 'டிக்கெட்டுகள்',
  'Collected': 'வசூலானது',
  'Pending': 'நிலுவை',
  'New chit group': 'புதிய சீட்டு குழு',
  'Group name': 'குழுவின் பெயர்',
  'e.g. 1L-20M-Nov26': 'எ.கா. 1L-20M-Nov26',
  'Chit value (₹)': 'சீட்டுத் தொகை (₹)',
  '= no. of members': '= உறுப்பினர் எண்ணிக்கை',
  'Enter amount': 'தொகையை உள்ளிடவும்',
  '1 to 120': '1 முதல் 120',
  'Monthly installment (₹)': 'மாதத் தவணை (₹)',
  'Leave empty to use chit value ÷ months': 'காலியாக விட்டால் சீட்டுத் தொகை ÷ மாதங்கள்',
  'Start date': 'தொடக்க தேதி',
  '{a} / {b} · optional': '{a} / {b} · விருப்பம்',
  '+ Add as ticket #{n}': '+ டிக்கெட் #{n} ஆக சேர்',
  'Create group': 'குழுவை உருவாக்கு',
  'Create group with {n} member(s)': '{n} உறுப்பினர்களுடன் குழுவை உருவாக்கு',
  'Creating…': 'உருவாக்குகிறது…',
  'Group has only {n} tickets': 'குழுவில் {n} டிக்கெட்டுகள் மட்டுமே உள்ளன',
  'Group has only {n} tickets, remove {m} member(s)':
      'குழுவில் {n} டிக்கெட்டுகள் மட்டுமே உள்ளன, {m} உறுப்பினர்களை அகற்றவும்',
  'Group created': 'குழு உருவாக்கப்பட்டது',
  'Some members were not added:': 'சில உறுப்பினர்கள் சேர்க்கப்படவில்லை:',

  // ---- group detail
  'Close group': 'குழுவை மூடு',
  'Reopen': 'மீண்டும் திற',
  'Print ledger': 'கணக்கேட்டை அச்சிடு',
  'Mark this group as {s}?': 'இந்தக் குழுவை "{s}" என மாற்றவா?',
  'Delete this group permanently?': 'இந்தக் குழுவை நிரந்தரமாக நீக்கவா?',
  'Remove {name} (ticket #{n}) from this group?': '{name} (டிக்கெட் #{n}) ஐ இந்தக் குழுவிலிருந்து அகற்றவா?',
  '{a} · {b} months · {c}/month · started {d}': '{a} · {b} மாதங்கள் · {c}/மாதம் · {d} தொடக்கம்',
  'Current month': 'நடப்பு மாதம்',
  'Tickets filled': 'நிரம்பிய டிக்கெட்டுகள்',
  'Members ({n})': 'உறுப்பினர்கள் ({n})',
  'Ledger': 'கணக்கேடு',
  'No members yet.': 'இன்னும் உறுப்பினர்கள் இல்லை.',
  'Add members': 'உறுப்பினர்களைச் சேர்',
  '{phone} · joined {date}': '{phone} · சேர்ந்தது {date}',
  'Paid {a} of {b}': '{b} இல் {a} செலுத்தியது',
  'Paid {a} · advance {b}': '{a} செலுத்தியது · முன்பணம் {b}',
  'Collect': 'வசூலி',
  'Collect — #{n} {name}': 'வசூல் — #{n} {name}',
  '{a} open of {b} · tap an open ticket to pick it': '{b} இல் {a} காலி · தேர்வு செய்ய காலி டிக்கெட்டைத் தொடவும்',
  'Add member': 'உறுப்பினரைச் சேர்',
  'All {n} tickets are filled.': 'அனைத்து {n} டிக்கெட்டுகளும் நிரம்பிவிட்டன.',
  'Ticket no': 'டிக்கெட் எண்',
  'Joined on': 'சேர்ந்த தேதி',
  'Remove from group': 'குழுவிலிருந்து அகற்று',
  '{name} added as ticket #{n}': '{name} டிக்கெட் #{n} ஆக சேர்க்கப்பட்டார்',
  'TICKET / MEMBER': 'டிக்கெட் / உறுப்பினர்',
  'PAID': 'செலுத்தியது',
  'DUE': 'நிலுவை',

  // ---- members
  '{n} members': '{n} உறுப்பினர்கள்',
  'New member': 'புதிய உறுப்பினர்',
  'Search name, phone, ID or document no': 'பெயர், போன், ID அல்லது ஆவண எண் தேடவும்',
  'No members found': 'உறுப்பினர்கள் இல்லை',
  'Document missing': 'ஆவணம் இல்லை',
  '{n} ticket(s)': '{n} டிக்கெட்',
  'Member': 'உறுப்பினர்',
  'Statement': 'கணக்கு அறிக்கை',
  'Delete {name}?': '{name} ஐ நீக்கவா?',
  'Customer ID': 'வாடிக்கையாளர் ID',
  'Cheque leaf': 'காசோலைத் தாள்',
  'Collected · #{n}': 'பெறப்பட்டது · #{n}',
  'Collected ': 'பெறப்பட்டது',
  'Not collected': 'பெறப்படவில்லை',
  'ID document': 'அடையாள ஆவணம்',
  '(no copy)': '(நகல் இல்லை)',
  'Referred by': 'பரிந்துரைத்தவர்',
  'Address': 'முகவரி',
  'Total paid': 'மொத்தம் செலுத்தியது',
  'Total due': 'மொத்த நிலுவை',
  'Not part of any chit group yet.': 'இன்னும் எந்தச் சீட்டு குழுவிலும் இல்லை.',
  ' · Ticket #{n}': ' · டிக்கெட் #{n}',
  'Due {a}': 'நிலுவை {a}',
  'No dues': 'நிலுவை இல்லை',
  '{a}/month · month {b} · paid {c} of {d}': '{a}/மாதம் · மாதம் {b} · {d} இல் {c} செலுத்தியது',
  'No payments': 'வசூல் இல்லை',

  // ---- member form
  'Edit member · {code}': 'உறுப்பினரைத் திருத்து · {code}',
  'Customer ID is generated automatically on save.': 'சேமிக்கும்போது வாடிக்கையாளர் ID தானாக உருவாகும்.',
  'Full name': 'முழுப் பெயர்',
  'Name in Tamil': 'தமிழில் பெயர்',
  'Filled in automatically — correct it if needed': 'தானாக நிரப்பப்படும் — தேவைப்பட்டால் திருத்தவும்',
  'Phone': 'போன்',
  '10 digits': '10 இலக்கங்கள்',
  'Enter 10 digits': '10 இலக்கங்களை உள்ளிடவும்',
  'ID document (any one)': 'அடையாள ஆவணம் (ஏதேனும் ஒன்று)',
  'Document type': 'ஆவண வகை',
  'Select a document': 'ஆவணத்தைத் தேர்ந்தெடுக்கவும்',
  'Document number': 'ஆவண எண்',
  '12 digits': '12 இலக்கங்கள்',
  'e.g. ABCDE1234F': 'எ.கா. ABCDE1234F',
  'Document copy': 'ஆவண நகல்',
  'photo or PDF, max 8 MB': 'புகைப்படம் அல்லது PDF, அதிகபட்சம் 8 MB',
  'Choose': 'தேர்வு செய்',
  'View uploaded': 'பதிவேற்றியதைப் பார்',
  'Take photo': 'புகைப்படம் எடு',
  'Choose from gallery': 'கேலரியிலிருந்து தேர்வு செய்',
  'Choose PDF / file': 'PDF / கோப்பைத் தேர்வு செய்',
  'Photo & other details': 'புகைப்படம் & பிற விவரங்கள்',
  'Camera': 'கேமரா',
  'Gallery': 'கேலரி',
  'Cheque leaf collected': 'காசோலைத் தாள் பெறப்பட்டது',
  'Cheque no (optional)': 'காசோலை எண் (விருப்பம்)',
  'Referred by (optional)': 'பரிந்துரைத்தவர் (விருப்பம்)',
  '{name} is larger than 8 MB': '{name} 8 MB-ஐ விடப் பெரியது',
  'Photo must be an image': 'புகைப்படம் படமாக இருக்க வேண்டும்',
  'Details saved, but photo upload failed: {e}': 'விவரங்கள் சேமிக்கப்பட்டன, ஆனால் புகைப்படம் பதிவேறவில்லை: {e}',
  'Details saved, but document upload failed: {e}': 'விவரங்கள் சேமிக்கப்பட்டன, ஆனால் ஆவணம் பதிவேறவில்லை: {e}',

  // ---- member picker
  'Search name, phone or ID': 'பெயர், போன் அல்லது ID தேடவும்',
  'added': 'சேர்க்கப்பட்டது',
  'Adding…': 'சேர்க்கிறது…',
  'Register new member': 'புதிய உறுப்பினரைப் பதிவு செய்',

  // ---- payments
  'Payment history': 'வசூல் வரலாறு',
  'No payments in this period': 'இந்தக் காலத்தில் வசூல் இல்லை',
  'Total ({n})': 'மொத்தம் ({n})',
  'Delete receipt {r} ({a})?': 'ரசீது {r} ({a}) ஐ நீக்கவா?',
  'Chit group': 'சீட்டு குழு',
  'Ticket / Member': 'டிக்கெட் / உறுப்பினர்',
  'Amount (₹)': 'தொகை (₹)',
  'balance {a}': 'மீதம் {a}',
  'Mode': 'முறை',
  'Paid on': 'செலுத்திய தேதி',
  'UPI ref no, cheque no, etc.': 'UPI எண், காசோலை எண் போன்றவை',
  'Save payment': 'வசூலைச் சேமி',
  'Auto — oldest unpaid month first': 'தானாக — பழைய நிலுவை மாதம் முதலில்',
  'Any amount · total remaining {a}': 'எந்தத் தொகையும் · மொத்த மீதம் {a}',
  'Will be applied to:': 'இவ்வாறு வரவு வைக்கப்படும்:',
  '  ✓ completes the month': '  ✓ மாதம் முழுமை',
  '  ({b} still due)': '  ({b} இன்னும் நிலுவை)',
  'This month (M{m}): paid {a} · balance {b}': 'இந்த மாதம் (M{m}): செலுத்தியது {a} · மீதம் {b}',
  'Month {n} · {a}': 'மாதம் {n} · {a}',
  'Enter an amount': 'தொகையை உள்ளிடவும்',
  'Amount is more than the balance {a}': 'தொகை மீதத்தை ({a}) விட அதிகம்',
  'Saved {a} — receipt {r}': '{a} சேமிக்கப்பட்டது — ரசீது {r}',
  'Receipt': 'ரசீது',
  ' ✓ paid': ' ✓ செலுத்தியது',
  ' (paid {a})': ' ({a} செலுத்தியது)',
  '{name}: paid {a} of {b} till month {m} — ': '{name}: மாதம் {m} வரை {b} இல் {a} செலுத்தியது — ',
  'due {a}': 'நிலுவை {a}',
  'no dues': 'நிலுவை இல்லை',

  // ---- reports
  'Group': 'குழு',
  'All groups': 'அனைத்து குழுக்கள்',
  'Pending dues': 'நிலுவைகள்',
  'Collections': 'வசூல்',
  'Total pending': 'மொத்த நிலுவை',
  'Tickets with dues': 'நிலுவையுள்ள டிக்கெட்டுகள்',
  'No pending dues 🎉': 'நிலுவை எதுவும் இல்லை 🎉',
  '{a} #{b} · {c}/month': '{a} #{b} · {c}/மாதம்',
  'Paid {a} of {b} · {c} months due': '{b} இல் {a} செலுத்தியது · {c} மாதங்கள் நிலுவை',
  'Total collected': 'மொத்த வசூல்',
  'Receipts': 'ரசீதுகள்',
  'Day-wise': 'நாள் வாரியாக',
  'Group-wise': 'குழு வாரியாக',
  'All receipts': 'அனைத்து ரசீதுகள்',
  'No collections': 'வசூல் இல்லை',

  // ---- receipt
  'PAYMENT RECEIPT': 'பணம் பெற்ற ரசீது',
  'Receipt No': 'ரசீது எண்',
  'Ticket No': 'டிக்கெட் எண்',
  'Installment': 'தவணை',
  'Month {n}': 'மாதம் {n}',
  'Member signature': 'உறுப்பினர் கையொப்பம்',
  'Authorised signature': 'அங்கீகரிக்கப்பட்ட கையொப்பம்',
  'Print / Share PDF': 'அச்சிடு / PDF பகிர்',

  // ---- payment modes & ID documents
  'Cash': 'ரொக்கம்',
  'UPI': 'UPI',
  'Bank': 'வங்கி',
  'Bank transfer': 'வங்கிப் பரிமாற்றம்',
  'Cheque': 'காசோலை',
  'Aadhaar': 'ஆதார்',
  'PAN': 'பான்',
  'Voter ID': 'வாக்காளர் அட்டை',
  'Driving licence': 'ஓட்டுநர் உரிமம்',
  'Passport': 'கடவுச்சீட்டு',
  'Ration card': 'குடும்ப அட்டை',
};
