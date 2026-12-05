import 'package:flutter/foundation.dart';

/// English and Malayalam. Malayalam wording should be reviewed by a native speaker.
final ValueNotifier<String> lang = ValueNotifier<String>('en');

const Map<String, List<String>> _t = {
  'orders': ['Orders', 'ഓർഡറുകൾ'],
  'products': ['Products', 'സാധനങ്ങൾ'],
  'mystore': ['My Store', 'എന്റെ കട'],
  'settings': ['Settings', 'സെറ്റിങ്സ്'],
  'newo': ['Unconfirmed', 'ഉറപ്പിക്കാത്തത്'],
  'unconf': ['Not verified yet. The customer may not have sent the WhatsApp message. Ask them to confirm, then tap Mark verified.', 'ഇതുവരെ പരിശോധിച്ചിട്ടില്ല. ഉപഭോക്താവ് വാട്ട്സ്ആപ്പ് സന്ദേശം അയച്ചിട്ടുണ്ടാകണമെന്നില്ല. സ്ഥിരീകരിക്കാൻ ആവശ്യപ്പെടുക, എന്നിട്ട് പരിശോധിച്ചു എന്ന് അടയാളപ്പെടുത്തുക.'],
  'unconfb': ['Unconfirmed order', 'ഉറപ്പിക്കാത്ത ഓർഡർ'],
  'confirmed': ['Verified', 'പരിശോധിച്ചത്'],
  'done': ['Done', 'കഴിഞ്ഞു'],
  'cancelled': ['Cancelled', 'റദ്ദാക്കി'],
  'confirm': ['Mark verified', 'പരിശോധിച്ചു എന്ന് അടയാളപ്പെടുത്തുക'],
  'askconf': ['Ask to confirm', 'സ്ഥിരീകരണം ചോദിക്കുക'],
  'verb': ['Verified by you', 'നിങ്ങൾ പരിശോധിച്ചു'],
  'colourhint': ['One product for each colour. Put the colour in the name, like Linen Shirt - Red.', 'ഓരോ നിറത്തിനും വേറെ ഉൽപ്പന്നം ചേർക്കുക. പേരിൽ നിറം ചേർക്കുക, ഉദാ: ലിനൻ ഷർട്ട് - ചുവപ്പ്.'],
  'dup': ['Add another colour (copy this product)', 'മറ്റൊരു നിറം ചേർക്കുക (ഇതിന്റെ കോപ്പി)'],
  'markdone': ['Mark done', 'കഴിഞ്ഞു എന്ന് അടയാളപ്പെടുത്തുക'],
  'cancel': ['Cancel order', 'ഓർഡർ റദ്ദാക്കുക'],
  'whatsapp': ['WhatsApp', 'വാട്ട്സ്ആപ്പ്'],
  'call': ['Call', 'വിളിക്കുക'],
  'noorders': ['No requests yet. Share your shop link to get your first order.', 'ഇതുവരെ ഓർഡർ ഇല്ല. ആദ്യ ഓർഡറിനായി ഷോപ്പ് ലിങ്ക് ഷെയർ ചെയ്യൂ.'],
  'delivery': ['Delivery', 'ഡെലിവറി'],
  'pickup': ['Pickup', 'കടയിൽ നിന്ന് എടുക്കും'],
  'addproduct': ['Add product', 'സാധനം ചേർക്കുക'],
  'editproduct': ['Edit product', 'സാധനം തിരുത്തുക'],
  'noproducts': ['No products yet. Tap Add product.', 'സാധനങ്ങൾ ഇല്ല. "സാധനം ചേർക്കുക" അമർത്തുക.'],
  'addphoto': ['Tap to add photo', 'ഫോട്ടോ ചേർക്കാൻ അമർത്തുക'],
  'name': ['Name', 'പേര്'],
  'price': ['Price (Rs)', 'വില (രൂ)'],
  'sizes': ['Sizes', 'സൈസ്'],
  'colours': ['Colours', 'നിറങ്ങൾ'],
  'addcolour': ['Add a colour', 'നിറം ചേർക്കുക'],
  'category': ['Category', 'വിഭാഗം'],
  'none': ['None', 'ഇല്ല'],
  'newcat': ['New category', 'പുതിയ വിഭാഗം'],
  'soldout': ['Sold out', 'തീർന്നു'],
  'save': ['Save', 'സേവ് ചെയ്യുക'],
  'saved': ['Saved', 'സേവ് ചെയ്തു'],
  'delete': ['Delete', 'ഡിലീറ്റ്'],
  'deleteq': ['Delete this product?', 'ഈ സാധനം ഡിലീറ്റ് ചെയ്യട്ടെ?'],
  'yes': ['Yes', 'ശരി'],
  'no': ['No', 'വേണ്ട'],
  'link': ['Your shop link', 'നിങ്ങളുടെ ഷോപ്പ് ലിങ്ക്'],
  'sharewa': ['Share on WhatsApp', 'വാട്ട്സ്ആപ്പിൽ ഷെയർ ചെയ്യുക'],
  'copy': ['Copy link', 'ലിങ്ക് കോപ്പി ചെയ്യുക'],
  'copied': ['Link copied', 'ലിങ്ക് കോപ്പി ചെയ്തു'],
  'openshop': ['See my shop', 'എന്റെ ഷോപ്പ് കാണുക'],
  'scan': ['Customers scan this to open your shop', 'ഇത് സ്കാൻ ചെയ്ത് ഉപഭോക്താക്കൾക്ക് കട തുറക്കാം'],
  'editshop': ['Edit your shop look', 'ഷോപ്പിന്റെ രൂപം മാറ്റുക'],
  'logo': ['Logo', 'ലോഗോ'],
  'cover': ['Cover photo', 'കവർ ഫോട്ടോ'],
  'colour': ['Shop colour', 'ഷോപ്പിന്റെ നിറം'],
  'tagline': ['Short line under the name', 'പേരിന് താഴെ ഒരു ചെറിയ വരി'],
  'address': ['Shop address (shown at the bottom of your shop)', 'കടയുടെ വിലാസം (ഷോപ്പിന്റെ താഴെ കാണിക്കും)'],
  'insta': ['Instagram (optional)', 'ഇൻസ്റ്റാഗ്രാം (ഓപ്ഷണൽ)'],
  'returnsn': ['Exchange or return note (optional)', 'എക്സ്ചേഞ്ച് / റിട്ടേൺ കുറിപ്പ് (ഓപ്ഷണൽ)'],
  'returnsh': ['7 days exchange on unused items', '7 ദിവസത്തിനുള്ളിൽ എക്സ്ചേഞ്ച്'],
  'about': ['About your shop', 'കടയെക്കുറിച്ച്'],
  'shopname': ['Shop name', 'കടയുടെ പേര്'],
  'wanumber': ['WhatsApp number', 'വാട്ട്സ്ആപ്പ് നമ്പർ'],
  'email': ['Email', 'ഇമെയിൽ'],
  'password': ['Password', 'പാസ്‌വേഡ്'],
  'start': ['Start your shop', 'നിങ്ങളുടെ കട തുടങ്ങൂ'],
  'startsub': ['Takes under a minute', 'ഒരു മിനിറ്റ് മതി'],
  'create': ['Create my shop', 'എന്റെ കട ഉണ്ടാക്കുക'],
  'trial': ['7 days free, then Rs 59 a month', '7 ദിവസം സൗജന്യം, പിന്നെ മാസം 59 രൂപ'],
  'haveshop': ['I already have a shop', 'എനിക്ക് കട ഉണ്ട്'],
  'signin': ['Sign in', 'സൈൻ ഇൻ'],
  'newshop': ['Create a new shop', 'പുതിയ കട ഉണ്ടാക്കുക'],
  'language': ['Language', 'ഭാഷ'],
  'delivery_on': ['Home delivery', 'ഹോം ഡെലിവറി'],
  'pickup_on': ['Pickup from shop', 'കടയിൽ നിന്ന് എടുക്കൽ'],
  'fee': ['Delivery fee (Rs, 0 for free)', 'ഡെലിവറി ചാർജ് (രൂ, സൗജന്യമെങ്കിൽ 0)'],
  'plan': ['Your plan', 'നിങ്ങളുടെ പ്ലാൻ'],
  'daysleft': ['days left', 'ദിവസം ബാക്കി'],
  'expired': ['Your plan has ended. Pay to continue.', 'പ്ലാൻ കഴിഞ്ഞു. തുടരാൻ പണം അടയ്ക്കുക.'],
  'payupi': ['Pay Rs 59 by UPI, then send the reference number', '59 രൂപ UPI വഴി അടച്ച ശേഷം റഫറൻസ് നമ്പർ അയയ്ക്കുക'],
  'upiref': ['UPI reference number', 'UPI റഫറൻസ് നമ്പർ'],
  'sendref': ['I have paid', 'ഞാൻ അടച്ചു'],
  'pending': ['Payment is being checked', 'പേയ്മെന്റ് പരിശോധിക്കുന്നു'],
  'logout': ['Log out', 'ലോഗ് ഔട്ട്'],
  'retry': ['Try again', 'വീണ്ടും ശ്രമിക്കുക'],
  'loading': ['Loading...', 'കാത്തിരിക്കൂ...'],
  'items': ['items', 'സാധനങ്ങൾ'],
  'total': ['Total', 'ആകെ'],
  'note': ['Note', 'കുറിപ്പ്'],
  'today': ['Today', 'ഇന്ന്'],
  'taps': ['Taps this week', 'ഈ ആഴ്ചയിലെ ക്ലിക്കുകൾ'],
};

String t(String k) {
  final v = _t[k];
  if (v == null) return k;
  return lang.value == 'ml' ? v[1] : v[0];
}

String errText(Object e, [String? code]) {
  final c = code ?? e.toString();
  const en = {
    'bad_credentials': 'Wrong email or password.',
    'email_taken': 'This email is already registered. Use "I already have a shop".',
    'invalid': 'Please check what you typed.',
    'invalid_email': 'Enter a valid email.',
    'subscription_readonly': 'Your plan has ended. Pay in Settings to continue.',
    'plan_limit': 'You reached the limit of 50 products.',
    'reference_already_used': 'That reference was already sent.',
    'too_many_pending': 'Please wait, your earlier payments are being checked.',
    'rate_limited': 'Too many tries. Wait a minute.',
  };
  const ml = {
    'bad_credentials': 'ഇമെയിൽ അല്ലെങ്കിൽ പാസ്‌വേഡ് തെറ്റാണ്.',
    'email_taken': 'ഈ ഇമെയിൽ നേരത്തേ ഉപയോഗിച്ചിട്ടുണ്ട്.',
    'invalid': 'ടൈപ്പ് ചെയ്തത് ഒന്ന് പരിശോധിക്കൂ.',
    'subscription_readonly': 'പ്ലാൻ കഴിഞ്ഞു. തുടരാൻ സെറ്റിങ്സിൽ പണം അടയ്ക്കുക.',
    'plan_limit': '50 സാധനങ്ങളുടെ പരിധി എത്തി.',
  };
  final m = (lang.value == 'ml' ? ml : en)[c] ?? en[c];
  if (m != null) return m;
  if (e is! Exception || c.startsWith('http_')) return lang.value == 'ml' ? 'ശ്രമിച്ചിട്ട് നടന്നില്ല. വീണ്ടും ശ്രമിക്കൂ.' : 'Something went wrong. Please try again.';
  return lang.value == 'ml' ? 'ഇന്റർനെറ്റ് പരിശോധിച്ച് വീണ്ടും ശ്രമിക്കൂ.' : 'Cannot reach the server. Check your internet and try again.';
}
