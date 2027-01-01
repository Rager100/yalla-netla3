import 'package:yalla_netla3/l10n/tr.dart';

/// Page texts the app's owner can change from edit mode. Each key has the name the
/// owner sees in the form, then the text the app ships with in Arabic and English.
const copyTexts = <String, (String, String, String)>{
  'home.ask.text': ('سطر «اسأل Outly»', 'خلّي Outly يختارلك', 'Let Outly choose'),
  'home.ask.button': ('زر «اسأل Outly»', 'اقترحلي طلعة ✦', 'Plan a trip ✦'),
  'home.offers.text': ('سطر العروض', 'وفّر بطلعتك الجاية', 'Save on your next outing'),
  'home.offers.button': ('زر العروض', 'شوف العروض  ←', 'See offers →'),
  'home.moods.cafe': ('المزاج الأول', 'روقان', 'Relax'),
  'home.moods.friends': ('المزاج الثاني', 'ويّا الربع', 'Friends'),
  'home.moods.play': ('المزاج الثالث', 'حماس', 'Play'),
  'map.title': ('العنوان', 'اكتشف الخريطة', 'Map Discovery'),
  'map.subtitle': (
    'السطر تحت العنوان',
    'مطاعم وكافيهات وألعاب ورياضة ببغداد.',
    'Restaurants, cafés, games and sports in Baghdad.'
  ),
  'map.restaurant': ('عنوان المطاعم', 'مطاعم تستاهل التجربة', 'Top restaurants'),
  'map.cafe': ('عنوان الكافيهات', 'كافيهات نقترحها إلك', 'Coffee stops'),
  'map.entertainment': ('عنوان الترفيه', 'طلعات ونشاطات', 'Things to do'),
  'map.health_beauty': ('عنوان الصحة والجمال', 'صحة وجمال', 'Health & beauty'),
  'ask.title': ('العنوان', 'اسأل Outly', 'Ask Outly'),
  'ask.subtitle': (
    'السطر تحت العنوان',
    'اقتراحات تناسبك ببغداد، من كافيهات ومطاعم إلى فعاليات وأكثر.',
    'Personalized recommendations in Baghdad — cafés, restaurants, activities, and more.'
  ),
  'ask.hello': (
    'رسالة الترحيب',
    'هلا! گلّي شنو تدوّر عليه: نوع المكان، المنطقة، وشنو يهمك (واي فاي، عوائل، مفتوح هسة…).',
    'Hi! Tell me what you’re after: the kind of place, the area and what matters to you (Wi-Fi, families, open now…).'
  ),
  'ask.s1': ('السؤال الجاهز 1', 'اريد كافيه هادي بيه واي فاي ومفتوح هسة', 'A quiet café with Wi-Fi, open now'),
  'ask.s2': ('السؤال الجاهز 2', 'وين أشوف المباراة؟', 'Where can I watch the match?'),
  'ask.s3': ('السؤال الجاهز 3', 'عشاء عائلي بالكرادة بيه باركينگ', 'Family dinner in Karrada with parking'),
  'ask.s4': ('السؤال الجاهز 4', 'مكان رخيص للربع بيه أرگيلة', 'A cheap shisha place for friends'),
  'rewards.title': ('العنوان', 'المكافآت والعضوية', 'Rewards & Membership'),
  'rewards.subtitle': (
    'السطر تحت العنوان',
    'اجمع نقاط، افتح مزايا خاصة، واستفاد أكثر ويا Outly.',
    'Earn points, unlock exclusive benefits, and get more from Outly.'
  ),
  'rewards.earn': ('عنوان جمع النقاط', 'شلون تجمع نقاط', 'How to Earn Points'),
  'rewards.redeem': ('عنوان الاستفادة', 'استفاد من نقاطك', 'Redeem Your Points'),
  'rewards.tiers': ('عنوان المستويات', 'مستويات العضوية', 'Membership Tiers'),
  'rewards.perk1': ('مكافأة مستوى مستكشف', 'خصم 10%\nبأماكن مختارة', '10% Off at\nSelected Places'),
  'rewards.perk2': ('مكافأة مستوى خبير', 'خصم 15%\nوحجز أولوية', '15% Off & Early\nBooking Access'),
  'rewards.perk3': ('مكافأة مستوى سفير', 'دعوات\nالافتتاحات', 'Invites to\nNew Openings'),
  'level.0.title': ('اسم المستوى 1', 'عضو', 'Member'),
  'level.0.perk': ('ميزة المستوى 1', 'تجمع نقاط من كل تقييم وصورة وفيديو', 'Earn points from every review, photo and video'),
  'level.0.about': ('وصف المستوى 1', 'بداية المكافآت\nويا Outly.', 'Get started with Outly rewards.'),
  'level.0.gives': ('يعطي المستوى 1', 'تجمع نقاط', 'Earn points'),
  'level.1.title': ('اسم المستوى 2', 'مستكشف', 'Explorer'),
  'level.1.perk': ('ميزة المستوى 2', 'خصم 10% بأماكن مختارة', '10% off at selected places'),
  'level.1.about': ('وصف المستوى 2', 'مكافآت أكثر\nوعروض الشركاء.', 'More rewards and partner perks.'),
  'level.1.gives': ('يعطي المستوى 2', 'كل مزايا العضو\n+ مكافآت أكثر', 'All Member benefits\n+ extra rewards'),
  'level.2.title': ('اسم المستوى 3', 'خبير طلعات', 'Pro'),
  'level.2.perk': ('ميزة المستوى 3', 'خصم 15% وحجز أولوية', '15% off and priority booking'),
  'level.2.about': ('وصف المستوى 3', 'مزايا أعلى\nوأولوية بالحجز.', 'Elevated perks and priority access.'),
  'level.2.gives': ('يعطي المستوى 3', 'كل مزايا المستكشف\n+ حجز أولوية', 'All Explorer benefits\n+ early access'),
  'level.3.title': ('اسم المستوى 4', 'سفير Outly', 'Outly Ambassador'),
  'level.3.perk': ('ميزة المستوى 4', 'دعوات لافتتاحات الأماكن الجديدة', 'Invitations to new openings'),
  'level.3.about': ('وصف المستوى 4', 'تجربة Outly الكاملة\nبمزايا خاصة.', 'The full Outly experience with premium privileges.'),
  'level.3.gives': ('يعطي المستوى 4', 'كل مزايا الخبير\n+ دعوات خاصة', 'All Pro benefits\n+ VIP experiences'),
};

/// The owner's own texts, `{key: {ar, en}}`, from `app_settings.data.texts`.
Map copyOverrides = const {};

/// The saved text for [key] in the app's language, or the one the app ships with.
String copy(String key) {
  final saved = copyOverrides[key];
  final text = saved is Map ? saved[isEn ? 'en' : 'ar'] : null;
  if (text is String && text.trim().isNotEmpty) return text;
  final (_, ar, en) = copyTexts[key]!;
  return isEn ? en : ar;
}
