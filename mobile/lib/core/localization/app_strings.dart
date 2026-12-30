import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'locale_cubit.dart';

/// Lightweight, dependency-free translation layer. Reads the current
/// [AppLanguage] from [LocaleCubit] and returns the matching string.
///
/// Usage in a widget's build: `final s = AppStrings.of(context);` then `s.settings`.
/// Because it `watch`es the cubit, the widget rebuilds when the language changes.
///
/// New strings: add a getter with its four translations. Migrate screens to use
/// these getters instead of hardcoded literals so they translate.
class AppStrings {
  final AppLanguage lang;
  const AppStrings(this.lang);

  /// The current language, for code without a context (models, snack bars after
  /// an await). Does not rebuild anything: a widget also needs [of] in its build.
  static AppStrings get current => AppStrings(LocaleCubit.current);

  static AppStrings of(BuildContext context) =>
      AppStrings(context.watch<LocaleCubit>().state);

  /// Non-reactive read — for one-shot contexts (bottom sheets, dialogs, tap
  /// callbacks) where `watch` can't be used.
  static AppStrings read(BuildContext context) =>
      AppStrings(context.read<LocaleCubit>().state);

  String _t(String en, String ur, String hi, String ar) {
    switch (lang) {
      case AppLanguage.urdu:
        return ur;
      case AppLanguage.hindi:
        return hi;
      case AppLanguage.arabic:
        return ar;
      case AppLanguage.english:
        return en;
    }
  }

  // ── Bottom navigation ──
  String get navHome => _t('Home', 'ہوم', 'होम', 'الرئيسية');
  String get navTournaments => _t('Tournaments', 'ٹورنامنٹ', 'टूर्नामेंट', 'البطولات');
  String get navRecords => _t('Records', 'ریکارڈ', 'रिकॉर्ड', 'السجلات');
  String get navProfile => _t('Profile', 'پروفائل', 'प्रोफ़ाइल', 'الملف الشخصي');

  // ── Language screen ──
  String get language => _t('Language', 'زبان', 'भाषा', 'اللغة');
  String get languageSubtitle => _t(
        'Choose your app language. Urdu & Arabic display right-to-left.',
        'اپنی ایپ کی زبان منتخب کریں۔ اردو اور عربی دائیں سے بائیں دکھائی دیتی ہیں۔',
        'अपनी ऐप की भाषा चुनें। उर्दू और अरबी दाएँ-से-बाएँ दिखती हैं।',
        'اختر لغة التطبيق. تُعرض الأردية والعربية من اليمين إلى اليسار.',
      );

  // ── Settings ──
  String get settings => _t('Settings', 'ترتیبات', 'सेटिंग्स', 'الإعدادات');
  String get account => _t('Account', 'اکاؤنٹ', 'खाता', 'الحساب');
  String get preferences => _t('Preferences', 'ترجیحات', 'प्राथमिकताएँ', 'التفضيلات');
  String get support => _t('Support', 'سپورٹ', 'सहायता', 'الدعم');
  String get editProfile => _t('Edit profile', 'پروفائل میں ترمیم', 'प्रोफ़ाइल संपादित करें', 'تعديل الملف الشخصي');
  String get notifications => _t('Notifications', 'اطلاعات', 'सूचनाएँ', 'الإشعارات');
  String get privacy => _t('Privacy', 'رازداری', 'गोपनीयता', 'الخصوصية');
  String get contactUs => _t('Contact us', 'ہم سے رابطہ کریں', 'संपर्क करें', 'اتصل بنا');
  String get aboutApp => _t('About PigeonFly', 'پیجن فلائی کے بارے میں', 'पिजनफ्लाई के बारे में', 'حول PigeonFly');
  String get logOut => _t('Log out', 'لاگ آؤٹ', 'लॉग आउट', 'تسجيل الخروج');

  // ── Common actions ──
  String get save => _t('Save', 'محفوظ کریں', 'सहेजें', 'حفظ');
  String get cancel => _t('Cancel', 'منسوخ', 'रद्द करें', 'إلغاء');
  String get rtl => _t('RTL', 'دائیں سے بائیں', 'दाएँ-से-बाएँ', 'يمين لليسار');
  String get seeAll => _t('See all', 'سب دیکھیں', 'सभी देखें', 'عرض الكل');
  String get follow => _t('Follow', 'فالو', 'फ़ॉलो', 'متابعة');
  String get following => _t('Following', 'فالو کر رہے ہیں', 'फ़ॉलो कर रहे हैं', 'تتابع');

  // ── Profile ──
  String get flyer => _t('Flyer', 'فلائر', 'फ़्लायर', 'مربّي');
  String get tournaments => _t('Tournaments', 'ٹورنامنٹ', 'टूर्नामेंट', 'البطولات');
  String get followers => _t('Followers', 'فالوورز', 'फ़ॉलोअर्स', 'المتابِعون');
  String get followingLabel => _t('Following', 'فالوئنگ', 'फ़ॉलोइंग', 'المتابَعون');
  String get myTournaments => _t('My Tournaments', 'میرے ٹورنامنٹ', 'मेरे टूर्नामेंट', 'بطولاتي');
  String get myPosts => _t('My Posts', 'میری پوسٹس', 'मेरी पोस्ट', 'منشوراتي');
  String get myRecords => _t('My Records', 'میرے ریکارڈ', 'मेरे रिकॉर्ड', 'سجلاتي');
  String get profilePosts => _t('Posts', 'پوسٹس', 'पोस्ट', 'المنشورات');
  String get likesLabel => _t('Likes', 'لائکس', 'लाइक', 'الإعجابات');
  String get messageAction => _t('Message', 'پیغام', 'संदेश', 'رسالة');
  String get shareProfile => _t('Share profile', 'پروفائل شیئر کریں', 'प्रोफ़ाइल साझा करें', 'مشاركة الملف');
  String get createPostAction => _t('Create post', 'پوسٹ بنائیں', 'पोस्ट बनाएँ', 'إنشاء منشور');
  String get addRecordAction => _t('Add record', 'ریکارڈ شامل کریں', 'रिकॉर्ड जोड़ें', 'إضافة سجل');
  String get createTournamentAction => _t('Create tournament', 'ٹورنامنٹ بنائیں', 'टूर्नामेंट बनाएँ', 'إنشاء بطولة');
  String get couldNotLoad => _t('Could not load', 'لوڈ نہیں ہو سکا', 'लोड नहीं हो सका', 'تعذّر التحميل');
  String get followedTournaments => _t('Followed tournaments', 'فالو کیے ٹورنامنٹ', 'फ़ॉलो किए टूर्नामेंट', 'البطولات المتابَعة');
  String get liveTag => _t('Live', 'لائیو', 'लाइव', 'مباشر');
  String get dayBreakTag => _t('Day break', 'وقفے کا دن', 'विराम दिन', 'يوم راحة');
  String get upcomingTag => _t('Upcoming', 'آنے والا', 'आगामी', 'قادمة');
  String get completedTag => _t('Completed', 'مکمل', 'पूर्ण', 'مكتملة');
  String pigeonsCount(Object n) => _t('$n pigeons', '$n کبوتر', '$n कबूतर', '$n حمامة');
  String shareProfileText(String name, String username) => _t(
        'Follow $name (@$username) on PigeonFly',
        'PigeonFly پر $name (@$username) کو فالو کریں',
        'PigeonFly पर $name (@$username) को फ़ॉलो करें',
        'تابع $name (@$username) على PigeonFly',
      );

  // ── Home ──
  String get liveNow => _t('Live now', 'ابھی لائیو', 'अभी लाइव', 'مباشر الآن');
  String get goLive => _t('Go live', 'لائیو جائیں', 'लाइव जाएँ', 'بث مباشر');
  String get featuredTournament => _t('Featured tournament', 'نمایاں ٹورنامنٹ', 'फ़ीचर्ड टूर्नामेंट', 'بطولة مميزة');
  String get trendingTournaments => _t('Trending tournaments', 'مقبول ٹورنامنٹ', 'ट्रेंडिंग टूर्नामेंट', 'بطولات رائجة');
  String get feedCommunity => _t('Feed & Community Updates', 'فیڈ اور کمیونٹی اپڈیٹس', 'फ़ीड और समुदाय अपडेट', 'الموجز وتحديثات المجتمع');
  String get exploreAll => _t('Explore all', 'سب دریافت کریں', 'सभी देखें', 'استكشف الكل');
  String get shareLoftHint => _t('Share something about your loft…', 'اپنے لوفٹ کے بارے میں کچھ شیئر کریں…', 'अपने लॉफ़्ट के बारे में कुछ साझा करें…', 'شارك شيئًا عن برجك…');
  String get noPostsInFeed => _t('No posts yet in feed', 'فیڈ میں ابھی کوئی پوسٹ نہیں', 'फ़ीड में अभी कोई पोस्ट नहीं', 'لا منشورات بعد');

  // ── Records ──
  String get noRecordsYet => _t('No records yet', 'ابھی کوئی ریکارڈ نہیں', 'अभी कोई रिकॉर्ड नहीं', 'لا سجلات بعد');
  String get addRecordHint => _t('Add a record to track your flights.', 'اپنی اڑانوں کا ریکارڈ رکھنے کے لیے ریکارڈ شامل کریں۔', 'अपनी उड़ानों को ट्रैक करने के लिए रिकॉर्ड जोड़ें।', 'أضف سجلاً لتتبّع رحلاتك.');
  String get newRecord => _t('New record', 'نیا ریکارڈ', 'नया रिकॉर्ड', 'سجل جديد');
  String get addFirstRecord => _t('Add your first record', 'اپنا پہلا ریکارڈ شامل کریں', 'अपना पहला रिकॉर्ड जोड़ें', 'أضف أول سجل لك');
  String get live => _t('LIVE', 'لائیو', 'लाइव', 'مباشر');
  String get ended => _t('ENDED', 'ختم', 'समाप्त', 'انتهى');
  String get privateLabel => _t('PRIVATE', 'نجی', 'निजी', 'خاص');

  // ── Ads ──
  String noAdsFor(Duration time) {
    final hours = time.inMinutes % 60 == 0;
    final n = hours ? time.inHours : time.inMinutes;
    return hours
        ? _t(n == 1 ? 'No ads for 1 hour' : 'No ads for $n hours', '$n گھنٹے تک کوئی اشتہار نہیں', '$n घंटे तक कोई विज्ञापन नहीं', 'بدون إعلانات لمدة $n ساعة')
        : _t('No ads for $n minutes', '$n منٹ تک کوئی اشتہار نہیں', '$n मिनट तक कोई विज्ञापन नहीं', 'بدون إعلانات لمدة $n دقيقة');
  }

  String get watchOneAd => _t('Watch one short ad to get it', 'اس کے لیے ایک چھوٹا اشتہار دیکھیں', 'इसके लिए एक छोटा विज्ञापन देखें', 'شاهد إعلانًا قصيرًا واحدًا للحصول عليها');
  String watchAd(int seconds) => _t('Watch now ($seconds)', 'ابھی دیکھیں ($seconds)', 'अभी देखें ($seconds)', 'شاهد الآن ($seconds)');
  String get noThanks => _t('No thanks', 'نہیں، شکریہ', 'नहीं, धन्यवाद', 'لا، شكرًا');
  String noAdsUntil(String time) => _t('No ads until $time', '$time تک کوئی اشتہار نہیں', '$time तक कोई विज्ञापन नहीं', 'بدون إعلانات حتى $time');
  String get noAdNow => _t('There is no ad right now. Try again later.', 'ابھی کوئی اشتہار نہیں ہے۔ بعد میں کوشش کریں۔', 'अभी कोई विज्ञापन नहीं है। बाद में कोशिश करें।', 'لا يوجد إعلان الآن. حاول لاحقًا.');
  String get adChoices => _t('Ad privacy choices', 'اشتہارات کی پرائیویسی', 'विज्ञापन गोपनीयता विकल्प', 'خيارات خصوصية الإعلانات');

  // ── Posts ──
  String get noPostsYet => _t('No posts yet', 'ابھی کوئی پوسٹ نہیں', 'अभी कोई पोस्ट नहीं', 'لا منشورات بعد');
  String get newPost => _t('New post', 'نئی پوسٹ', 'नई पोस्ट', 'منشور جديد');
  String get createFirstPost => _t('Create your first post', 'اپنی پہلی پوسٹ بنائیں', 'अपनी पहली पोस्ट बनाएँ', 'أنشئ أول منشور لك');

  // ── Notifications ──
  String get notificationsTitle => _t('Notifications', 'اطلاعات', 'सूचनाएँ', 'الإشعارات');
  String get markAll => _t('Mark all', 'سب پڑھا ہوا', 'सभी पढ़ा हुआ', 'تحديد الكل');
  String get noNotifications => _t('No notifications yet', 'ابھی کوئی اطلاع نہیں', 'अभी कोई सूचना नहीं', 'لا إشعارات بعد');
  String get notificationsEmptySubtitle => _t(
        'Follow tournaments and people to see live updates here.',
        'یہاں لائیو اپڈیٹس دیکھنے کے لیے ٹورنامنٹ اور لوگوں کو فالو کریں۔',
        'यहाँ लाइव अपडेट देखने के लिए टूर्नामेंट और लोगों को फ़ॉलो करें।',
        'تابِع البطولات والأشخاص لرؤية التحديثات المباشرة هنا.',
      );

  // Notification sentences (granular + localized). Sub-phrases are localized
  // first, then slotted into a per-language template.
  String notifNewFollower(String who) =>
      _t('$who started following you', '$who نے آپ کو فالو کرنا شروع کیا', '$who ने आपको फ़ॉलो करना शुरू किया', 'بدأ $who بمتابعتك');

  String notifTournamentCreated(String who, String? title) {
    if (title != null && title.isNotEmpty) {
      return _t('$who created "$title"', '$who نے "$title" بنایا', '$who ने "$title" बनाया', 'أنشأ $who "$title"');
    }
    return _t('$who created a new tournament', '$who نے ایک نیا ٹورنامنٹ بنایا', '$who ने एक नया टूर्नामेंट बनाया', 'أنشأ $who بطولة جديدة');
  }

  String notifParticipantAdded(String? name, String? title) {
    final who = (name != null && name.isNotEmpty)
        ? name
        : _t('A new participant', 'ایک نیا شریک', 'एक नया प्रतिभागी', 'مشارك جديد');
    final wh = (title != null && title.isNotEmpty)
        ? '"$title"'
        : _t('a tournament you follow', 'ایک ٹورنامنٹ جسے آپ فالو کرتے ہیں', 'आपके फ़ॉलो किए टूर्नामेंट', 'بطولة تتابعها');
    return _t('$who joined $wh', '$who $wh میں شامل ہوا', '$who $wh में शामिल हुआ', 'انضم $who إلى $wh');
  }

  String notifDayResults(String? name, String? pigeon, String? at, String? title) {
    final who = (name != null && name.isNotEmpty)
        ? name
        : _t('A loft', 'ایک لوفٹ', 'एक लॉफ़्ट', 'أحد المربّين');
    final wh = (title != null && title.isNotEmpty)
        ? '"$title"'
        : _t('a tournament you follow', 'ایک ٹورنامنٹ جسے آپ فالو کرتے ہیں', 'आपके फ़ॉलो किए टूर्नामेंट', 'بطولة تتابعها');
    final bird = (pigeon != null && pigeon.isNotEmpty) ? ' "$pigeon"' : '';
    final when = (at != null && at.isNotEmpty)
        ? _t(' at $at', ' $at بجے', ' $at बजे', ' عند $at')
        : '';
    return _t(
      "$who's pigeon$bird landed$when in $wh",
      '$who کا کبوتر$bird$when $wh میں پہنچا',
      '$who का कबूतर$bird$when $wh में पहुँचा',
      'وصل حمام $who$bird$when في $wh',
    );
  }

  String notifContentLike(String who, String? entityType) {
    final what = entityType == 'record'
        ? _t('record', 'ریکارڈ', 'रिकॉर्ड', 'سجلّك')
        : entityType == 'tournament'
            ? _t('tournament', 'ٹورنامنٹ', 'टूर्नामेंट', 'بطولتك')
            : _t('post', 'پوسٹ', 'पोस्ट', 'منشورك');
    return _t('$who liked your $what', '$who نے آپ کے $what کو پسند کیا', '$who ने आपके $what को पसंद किया', 'أعجب $who بـ$what');
  }

  String notifLiveNow(String who) =>
      _t('$who is flying live now', '$who ابھی لائیو اڑا رہا ہے', '$who अभी लाइव उड़ा रहा है', '$who يطير مباشرةً الآن');

  String notifMessageRequest(String who) =>
      _t('$who sent you a message request', '$who نے آپ کو پیغام کی درخواست بھیجی', '$who ने आपको संदेश अनुरोध भेजा', 'أرسل لك $who طلب رسالة');

  String get notifModeration => _t(
        'PigeonFly Team: an update about your content',
        'پیجن فلائی ٹیم: آپ کے مواد کے بارے میں ایک اپڈیٹ',
        'पिजनफ्लाई टीम: आपकी सामग्री के बारे में एक अपडेट',
        'فريق PigeonFly: تحديث بخصوص المحتوى الخاص بك',
      );

  String get notifGeneric => _t('New activity', 'نئی سرگرمی', 'नई गतिविधि', 'نشاط جديد');
  String get someoneLabel => _t('Someone', 'کوئی', 'कोई', 'شخص ما');
  String peopleCount(int n) => _t('$n people', '$n لوگ', '$n लोग', '$n أشخاص');
  String andOthers(String name, int n) =>
      _t('$name + $n others', '$name + $n دیگر', '$name + $n अन्य', '$name + $n آخرين');

  // Relative time (notification rows, post cards)
  String get timeJustNow => _t('just now', 'ابھی', 'अभी', 'الآن');
  String timeMinutesAgo(int m) => _t('${m}m ago', '$m منٹ پہلے', '$m मिनट पहले', 'قبل $m د');
  String timeHoursAgo(int h) => _t('${h}h ago', '$h گھنٹے پہلے', '$h घंटे पहले', 'قبل $h س');
  String get timeYesterday => _t('Yesterday', 'کل', 'कल', 'أمس');
  String timeDaysAgo(int d) => _t('${d}d ago', '$d دن پہلے', '$d दिन पहले', 'قبل $d ي');
  String timeAgo(DateTime when) {
    final diff = DateTime.now().difference(when);
    if (diff.inMinutes < 1) return timeJustNow;
    if (diff.inMinutes < 60) return timeMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return timeHoursAgo(diff.inHours);
    if (diff.inDays == 1) return timeYesterday;
    if (diff.inDays < 7) return timeDaysAgo(diff.inDays);
    return '${when.day}/${when.month}';
  }

  /// For an ISO timestamp from the API; empty when it is missing or invalid.
  String timeAgoIso(String iso) {
    final when = DateTime.tryParse(iso)?.toLocal();
    return when == null ? '' : timeAgo(when);
  }

  // ── Tournament card + My Tournaments ──
  String get byAuthor => _t('by', 'بذریعہ', 'द्वारा', 'بواسطة');
  String get pigeonsUnit => _t('pigeons', 'کبوتر', 'कबूतर', 'حمام');
  String get followedTab => _t('Followed', 'فالو شدہ', 'फ़ॉलो किए', 'المتابَعة');
  String get failedLoadTournaments => _t('Failed to load tournaments', 'ٹورنامنٹ لوڈ نہیں ہو سکے', 'टूर्नामेंट लोड नहीं हो सके', 'تعذّر تحميل البطولات');
  String get retry => _t('Retry', 'دوبارہ', 'पुनः प्रयास', 'إعادة');
  String get noTournamentsCreated => _t('No tournaments created yet', 'ابھی کوئی ٹورنامنٹ نہیں بنایا', 'अभी कोई टूर्नामेंट नहीं बनाया', 'لم تُنشئ أي بطولة بعد');
  String get noFollowedTournaments => _t('No followed tournaments yet', 'ابھی کوئی فالو شدہ ٹورنامنٹ نہیں', 'अभी कोई फ़ॉलो किया टूर्नामेंट नहीं', 'لا بطولات متابَعة بعد');
  String get tournamentsCreatedHint => _t('Tournaments you create will show up here.', 'آپ کے بنائے ٹورنامنٹ یہاں نظر آئیں گے۔', 'आपके बनाए टूर्नामेंट यहाँ दिखेंगे।', 'ستظهر هنا البطولات التي تنشئها.');
  String get followedTournamentsHint => _t('Tournaments you follow and tournaments created by flyers you follow will show up here.', 'جو ٹورنامنٹ آپ فالو کرتے ہیں اور جن فلائرز کو فالو کرتے ہیں ان کے بنائے ٹورنامنٹ یہاں نظر آئیں گے۔', 'जिन टूर्नामेंट को आप फ़ॉलो करते हैं और जिन फ़्लायर्स को फ़ॉलो करते हैं उनके बनाए टूर्नामेंट यहाँ दिखेंगे।', 'ستظهر هنا البطولات التي تتابعها وبطولات من تتابعهم.');

  // ── Messages / inbox ──
  String get messagesTitle => _t('Messages', 'پیغامات', 'संदेश', 'الرسائل');
  String get messageRequests => _t('Message requests', 'پیغام کی درخواستیں', 'संदेश अनुरोध', 'طلبات المراسلة');
  String get peopleWhoWantToChat => _t('People who want to chat', 'جو لوگ بات کرنا چاہتے ہیں', 'जो लोग चैट करना चाहते हैं', 'أشخاص يريدون المحادثة');
  String get noConversations => _t('No conversations yet', 'ابھی کوئی گفتگو نہیں', 'अभी कोई बातचीत नहीं', 'لا محادثات بعد');
  String get startChatHint => _t("Start a chat from someone's profile.", 'کسی کی پروفائل سے گفتگو شروع کریں۔', 'किसी की प्रोफ़ाइल से चैट शुरू करें।', 'ابدأ محادثة من ملف أحدهم.');
  String get tapToOpenChat => _t('Tap to open chat', 'چیٹ کھولنے کے لیے دبائیں', 'चैट खोलने के लिए टैप करें', 'اضغط لفتح المحادثة');

  // ── Edit profile ──
  String get nameLabel => _t('Name', 'نام', 'नाम', 'الاسم');
  String get usernameLabel => _t('Username', 'یوزرنیم', 'यूज़रनेम', 'اسم المستخدم');
  String get bioLabel => _t('Bio', 'تعارف', 'परिचय', 'نبذة');
  String get cityLabel => _t('City', 'شہر', 'शहर', 'المدينة');
  String get bioHint => _t('Tell people about your loft…', 'لوگوں کو اپنے لوفٹ کے بارے میں بتائیں…', 'लोगों को अपने लॉफ़्ट के बारे में बताएँ…', 'أخبر الناس عن برجك…');
  String get profileUpdated => _t('Profile updated successfully!', 'پروفائل کامیابی سے اپڈیٹ ہو گئی!', 'प्रोफ़ाइल सफलतापूर्वक अपडेट हुई!', 'تم تحديث الملف بنجاح!');

  // ── Notifications & Privacy settings ──
  String get notifPrivacyTitle => _t('Notifications & Privacy', 'اطلاعات اور رازداری', 'सूचनाएँ और गोपनीयता', 'الإشعارات والخصوصية');
  String get pushNotifications => _t('Push notifications', 'پش اطلاعات', 'पुश सूचनाएँ', 'إشعارات الدفع');
  String get allowPush => _t('Allow push', 'پش کی اجازت', 'पुश की अनुमति', 'السماح بالإشعارات');
  String get masterSwitch => _t('Master switch', 'مرکزی سوئچ', 'मुख्य स्विच', 'المفتاح الرئيسي');
  String get newFollowerToggle => _t('New follower', 'نیا فالوور', 'नया फ़ॉलोअर', 'متابِع جديد');
  String get likesOnContent => _t('Likes on my content', 'میرے مواد پر پسند', 'मेरी सामग्री पर लाइक', 'الإعجابات على محتواي');
  String get tournamentUpdates => _t('Tournament I follow updates', 'جو ٹورنامنٹ فالو کرتا ہوں اس کی اپڈیٹس', 'जिन टूर्नामेंट को फ़ॉलो करता हूँ उनके अपडेट', 'تحديثات البطولات التي أتابعها');
  String get messagesToggle => _t('Messages', 'پیغامات', 'संदेश', 'الرسائل');
  String get showOnlineStatus => _t('Show when I am online', 'آن لائن ہونا دکھائیں', 'ऑनलाइन होना दिखाएँ', 'إظهار حالة الاتصال');
  String get showOnlineStatusSubtitle => _t('The green dot others see next to your name', 'آپ کے نام کے ساتھ سبز نشان جو دوسروں کو نظر آتا ہے', 'आपके नाम के साथ हरा निशान जो दूसरों को दिखता है', 'النقطة الخضراء التي يراها الآخرون بجانب اسمك');
  String get logOutConfirm => _t('Log out of this account?', 'اس اکاؤنٹ سے لاگ آؤٹ کریں؟', 'इस खाते से लॉग आउट करें?', 'تسجيل الخروج من هذا الحساب؟');
  String get aboutText => _t('Pigeon racing tournaments, live records and community.', 'کبوتر بازی کے ٹورنامنٹ، لائیو ریکارڈ اور کمیونٹی۔', 'कबूतरबाज़ी के टूर्नामेंट, लाइव रिकॉर्ड और समुदाय।', 'بطولات سباق الحمام والسجلات المباشرة والمجتمع.');
  String get liveRecordFollow => _t('Live record from people I follow', 'جن کو فالو کرتا ہوں ان کے لائیو ریکارڈ', 'जिन्हें फ़ॉलो करता हूँ उनके लाइव रिकॉर्ड', 'السجلات المباشرة لمن أتابعهم');

  // ── Create post ──
  String get publish => _t('Publish', 'شائع کریں', 'प्रकाशित करें', 'نشر');
  String get publishPost => _t('Publish post', 'پوسٹ شائع کریں', 'पोस्ट प्रकाशित करें', 'نشر المنشور');
  String get publishing => _t('Publishing…', 'شائع ہو رہا ہے…', 'प्रकाशित हो रहा है…', 'جارٍ النشر…');
  String get publicLabel => _t('Public', 'عوامی', 'सार्वजनिक', 'عام');
  String get addPhoto => _t('Add photo', 'تصویر شامل کریں', 'फ़ोटो जोड़ें', 'إضافة صورة');
  String get writeSomethingToPost => _t('Write something to post', 'پوسٹ کرنے کے لیے کچھ لکھیں', 'पोस्ट करने के लिए कुछ लिखें', 'اكتب شيئًا للنشر');

  // ── Create New sheet ──
  String get createNew => _t('Create New', 'نیا بنائیں', 'नया बनाएँ', 'إنشاء جديد');
  String get tournamentSubtitle => _t('Single or multi-day competition', 'ایک یا کئی دن کا مقابلہ', 'एक या कई-दिन की प्रतियोगिता', 'منافسة ليوم أو عدة أيام');
  String get dailyFlightRecord => _t('Daily Flight Record', 'روزانہ فلائٹ ریکارڈ', 'दैनिक उड़ान रिकॉर्ड', 'سجل الطيران اليومي');
  String get recordSubtitle => _t('Track your loft routine live or private', 'اپنے لوفٹ کا معمول لائیو یا نجی ٹریک کریں', 'अपने लॉफ़्ट की दिनचर्या लाइव या निजी ट्रैक करें', 'تتبّع روتين برجك مباشرةً أو بشكل خاص');
  String get newPostTitle => _t('New Post', 'نئی پوسٹ', 'नई पोस्ट', 'منشور جديد');
  String get postSubtitle => _t('Share flight photos and updates', 'فلائٹ کی تصاویر اور اپڈیٹس شیئر کریں', 'उड़ान की तस्वीरें और अपडेट साझा करें', 'شارك صور الطيران والتحديثات');

  // ── Tournaments tab ──
  String get tabAll => _t('All', 'سب', 'सभी', 'الكل');
  String get tabUpcoming => _t('Upcoming', 'آنے والے', 'आगामी', 'القادمة');
  String get tabOngoing => _t('Ongoing', 'جاری', 'चालू', 'الجارية');
  String get tabPast => _t('Past', 'ماضی', 'पिछले', 'السابقة');
  String get newTournament => _t('New Tournament', 'نیا ٹورنامنٹ', 'नया टूर्नामेंट', 'بطولة جديدة');
  String get organizer => _t('Organizer', 'منتظم', 'आयोजक', 'المنظّم');
  String get noUpcomingTournaments => _t('No upcoming tournaments.', 'کوئی آنے والا ٹورنامنٹ نہیں۔', 'कोई आगामी टूर्नामेंट नहीं।', 'لا بطولات قادمة.');
  String get noOngoingTournaments => _t('No tournaments running right now.', 'ابھی کوئی ٹورنامنٹ جاری نہیں۔', 'अभी कोई टूर्नामेंट चालू नहीं।', 'لا بطولات جارية الآن.');
  String get noPastTournaments => _t('No past tournaments yet.', 'ابھی کوئی ماضی کا ٹورنامنٹ نہیں۔', 'अभी कोई पिछला टूर्नामेंट नहीं।', 'لا بطولات سابقة بعد.');
  String get noTournaments => _t('No tournaments found.', 'کوئی ٹورنامنٹ نہیں ملا۔', 'कोई टूर्नामेंट नहीं मिला।', 'لم يُعثر على بطولات.');
  String get tournamentsHint => _t('Tournaments organized by users will show up here.', 'صارفین کے منظم کردہ ٹورنامنٹ یہاں نظر آئیں گے۔', 'उपयोगकर्ताओं द्वारा आयोजित टूर्नामेंट यहाँ दिखेंगे।', 'ستظهر هنا البطولات التي ينظّمها المستخدمون.');

  // ── Records tab ──
  String get recordsTitle => _t('Records', 'ریکارڈ', 'रिकॉर्ड', 'السجلات');
  String get myRecordsTab => _t('My records', 'میرے ریکارڈ', 'मेरे रिकॉर्ड', 'سجلاتي');
  String get noFlightRecords => _t('No flight records logged yet', 'ابھی کوئی فلائٹ ریکارڈ درج نہیں', 'अभी कोई उड़ान रिकॉर्ड दर्ज नहीं', 'لا سجلات طيران بعد');
  String get logLoftHint => _t('Log your loft routine using the + button above.', 'اوپر + بٹن سے اپنے لوفٹ کا معمول درج کریں۔', 'ऊपर + बटन से अपने लॉफ़्ट का रिकॉर्ड जोड़ें।', 'سجّل روتين برجك باستخدام زر + بالأعلى.');
  String get youreLive => _t("You're live now", 'آپ ابھی لائیو ہیں', 'आप अभी लाइव हैं', 'أنت مباشر الآن');
  String get noFlyersLive => _t('No flyers live right now', 'ابھی کوئی فلائر لائیو نہیں', 'अभी कोई फ़्लायर लाइव नहीं', 'لا مربّين مباشرين الآن');
  String get noFlyersLiveHint => _t('When accounts you follow go live with flights, they appear here.', 'جن اکاؤنٹس کو آپ فالو کرتے ہیں وہ لائیو ہوں تو یہاں نظر آئیں گے۔', 'जिन खातों को आप फ़ॉलो करते हैं वे लाइव होने पर यहाँ दिखेंगे।', 'عندما يبث من تتابعهم مباشرةً يظهرون هنا.');
  String get liveNowBadge => _t('LIVE NOW', 'ابھی لائیو', 'अभी लाइव', 'مباشر الآن');
  String get pigeons => _t('Pigeons', 'کبوتر', 'कबूतर', 'الحمام');
  String get flyTimeLabel => _t('Fly Time', 'اڑان کا وقت', 'उड़ान समय', 'وقت الطيران');
  String get average => _t('Average', 'اوسط', 'औसत', 'المعدّل');
  String get tryAgain => _t('Try Again', 'دوبارہ کوشش کریں', 'पुनः प्रयास करें', 'حاول مرة أخرى');
  String landedOf(int a, int b) => _t('$a of $b landed', '$b میں سے $a واپس', '$b में से $a लौटे', '$a من $b عادت');

  // ── Find friends ──
  String get findFriends => _t('Find friends', 'دوست تلاش کریں', 'दोस्त खोजें', 'ابحث عن أصدقاء');
  String get searchPeople => _t('Search people', 'لوگ تلاش کریں', 'लोग खोजें', 'ابحث عن أشخاص');
  String get suggestedForYou => _t('Suggested for you', 'آپ کے لیے تجاویز', 'आपके लिए सुझाव', 'مقترحة لك');
  String get noPeopleFound => _t('No people found', 'کوئی شخص نہیں ملا', 'कोई व्यक्ति नहीं मिला', 'لم يُعثر على أشخاص');
  String get searchNameHint => _t('Search name or @username…', 'نام یا @یوزرنیم تلاش کریں…', 'नाम या @यूज़रनेम खोजें…', 'ابحث بالاسم أو @المعرّف…');
  String get searchTitle => _t('Search', 'تلاش', 'खोजें', 'بحث');
  String get searchTournamentsHint => _t('Tournament or organizer…', 'ٹورنامنٹ یا منتظم…', 'टूर्नामेंट या आयोजक…', 'بطولة أو منظّم…');
  String get searchChatsHint => _t('Search chats or people…', 'چیٹ یا لوگ تلاش کریں…', 'चैट या लोग खोजें…', 'ابحث في المحادثات أو الأشخاص…');
  String get noLiveFlyers => _t('No one is live right now', 'ابھی کوئی لائیو نہیں', 'अभी कोई लाइव नहीं', 'لا أحد مباشر الآن');
  String get noLiveFlyersFound => _t('No live flyers found', 'کوئی لائیو فلائر نہیں ملا', 'कोई लाइव फ़्लायर नहीं मिला', 'لم يُعثر على مربّين مباشرين');
  String get yourConversations => _t('Your conversations', 'آپ کی گفتگو', 'आपकी बातचीत', 'محادثاتك');
  String get startNewChat => _t('Start a new chat', 'نئی چیٹ شروع کریں', 'नई चैट शुरू करें', 'ابدأ محادثة جديدة');

  // ── Shared ──
  String get delete => _t('Delete', 'حذف کریں', 'हटाएँ', 'حذف');
  String get remove => _t('Remove', 'ہٹائیں', 'हटाएँ', 'إزالة');
  String get share => _t('Share', 'شیئر', 'शेयर', 'مشاركة');
  String get savingLabel => _t('Saving…', 'محفوظ ہو رہا ہے…', 'सहेजा जा रहा है…', 'جارٍ الحفظ…');
  String get saveChanges => _t('Save changes', 'تبدیلیاں محفوظ کریں', 'बदलाव सहेजें', 'حفظ التغييرات');
  String errorWith(Object e) => _t('Error: $e', 'خرابی: $e', 'त्रुटि: $e', 'خطأ: $e');
  String daysCount(int n) => _t('$n ${n == 1 ? 'day' : 'days'}', '$n دن', '$n दिन', '$n ${n == 1 ? 'يوم' : 'أيام'}');
  String dayN(Object n) => _t('Day $n', 'دن $n', 'दिन $n', 'اليوم $n');
  String get everyDay => _t('Every day', 'ہر روز', 'हर दिन', 'كل يوم');
  String get alternateDays => _t('Alternate days', 'ایک دن چھوڑ کر', 'एक दिन छोड़कर', 'يوم بعد يوم');
  String followersCount(Object n) => _t('$n followers', '$n فالوورز', '$n फ़ॉलोअर्स', '$n متابع');
  String get pigeonLabel => _t('Pigeon', 'کبوتر', 'कबूतर', 'الحمامة');
  String pigeonN(int n) => _t('Pigeon $n', 'کبوتر $n', 'कबूतर $n', 'حمامة $n');
  String get landedLabel => _t('Landed', 'اترا', 'उतरा', 'الهبوط');
  String get durationLabel => _t('Duration', 'دورانیہ', 'अवधि', 'المدة');
  String landedAt(String time) => _t('Landed $time', '$time پر اترا', '$time पर उतरा', 'هبطت $time');
  String landedCount(Object n) => _t('$n landed', '$n اترے', '$n उतरे', '$n هبطت');
  String get landingTime => _t('Landing time', 'اترنے کا وقت', 'उतरने का समय', 'وقت الهبوط');
  String get pigeonNameLabel => _t('Pigeon name', 'کبوتر کا نام', 'कबूतर का नाम', 'اسم الحمامة');
  String get pigeonNameTag => _t('Pigeon name / tag', 'کبوتر کا نام / ٹیگ', 'कबूतर का नाम / टैग', 'اسم الحمامة / الرقم');
  String get pigeonNameHint => _t('e.g. Shaheen, 01, Blue Ring', 'مثلاً شاہین، 01، نیلا چھلا', 'जैसे शाहीन, 01, नीला छल्ला', 'مثال: شاهين، 01، حلقة زرقاء');
  String get enterPigeonName => _t('Please enter the pigeon name', 'کبوتر کا نام لکھیں', 'कबूतर का नाम लिखें', 'أدخل اسم الحمامة');
  String get addLanding => _t('Add landing', 'لینڈنگ شامل کریں', 'लैंडिंग जोड़ें', 'إضافة هبوط');
  String get addPigeonLanding => _t('Add pigeon landing', 'کبوتر کی لینڈنگ شامل کریں', 'कबूतर की लैंडिंग जोड़ें', 'إضافة هبوط حمامة');
  String totalAverageLanded(int a, int b) => _t('Total average · $a of $b landed', 'کل اوسط · $b میں سے $a اترے', 'कुल औसत · $b में से $a उतरे', 'المتوسط الكلي · هبطت $a من $b');
  String loftOf(String name) => _t('$name\'s loft', '$name کا لوفٹ', '$name का लॉफ़्ट', 'برج $name');
  String get photoUploadFailed => _t('Photo upload failed', 'تصویر اپ لوڈ نہیں ہو سکی', 'फ़ोटो अपलोड नहीं हो सकी', 'تعذّر رفع الصورة');

  // ── Errors from the server and the connection ──
  String get errorGeneric => _t('Something went wrong', 'کچھ غلط ہو گیا', 'कुछ गलत हो गया', 'حدث خطأ ما');
  String get errorTimeout => _t('Connection timed out. Please check your internet.', 'کنکشن کا وقت ختم ہو گیا۔ انٹرنیٹ چیک کریں۔', 'कनेक्शन का समय समाप्त हो गया। इंटरनेट जाँचें।', 'انتهت مهلة الاتصال. تحقق من الإنترنت.');
  String get errorNoConnection => _t('Cannot connect to the server.', 'سرور سے رابطہ نہیں ہو رہا۔', 'सर्वर से संपर्क नहीं हो रहा।', 'تعذّر الاتصال بالخادم.');
  String get errorNotFound => _t('Not found', 'نہیں ملا', 'नहीं मिला', 'غير موجود');
  String get errorNotAllowed => _t('You are not allowed to do this', 'آپ کو اس کی اجازت نہیں', 'आपको इसकी अनुमति नहीं है', 'غير مسموح لك بذلك');
  String get errorInvalidRequest => _t('Please check the details you entered', 'درج کی گئی تفصیلات چیک کریں', 'दर्ज की गई जानकारी जाँचें', 'تحقق من البيانات المدخلة');
  String get errorSignInAgain => _t('Please sign in again', 'دوبارہ سائن ان کریں', 'फिर से साइन इन करें', 'سجّل الدخول مرة أخرى');
  String get errorTextNotAllowed => _t('This text is not allowed on PigeonFly', 'یہ تحریر PigeonFly پر منع ہے', 'यह लिखना PigeonFly पर मना है', 'هذا النص غير مسموح به على PigeonFly');
  String get errorTournamentEnded => _t('This tournament has ended', 'یہ ٹورنامنٹ ختم ہو چکا ہے', 'यह टूर्नामेंट समाप्त हो चुका है', 'انتهت هذه البطولة');
  String get errorTooMany => _t('Too many requests, please wait a little', 'بہت زیادہ کوششیں، تھوڑا انتظار کریں', 'बहुत ज़्यादा कोशिशें, थोड़ा इंतज़ार करें', 'محاولات كثيرة، انتظر قليلًا');
  String get errorUsernameTaken => _t('Username already taken', 'یہ یوزرنیم پہلے سے لیا جا چکا ہے', 'यह यूज़रनेम पहले से लिया जा चुका है', 'اسم المستخدم محجوز');
  String get errorTournamentStartedAdd => _t('The tournament has started — new participants can no longer be added', 'ٹورنامنٹ شروع ہو چکا ہے، اب نئے شرکاء شامل نہیں ہو سکتے', 'टूर्नामेंट शुरू हो चुका है, अब नए प्रतिभागी नहीं जुड़ सकते', 'بدأت البطولة، لا يمكن إضافة مشاركين جدد');
  String get errorTournamentStartedRemove => _t('The tournament has started — participants can no longer be removed', 'ٹورنامنٹ شروع ہو چکا ہے، اب شرکاء ہٹائے نہیں جا سکتے', 'टूर्नामेंट शुरू हो चुका है, अब प्रतिभागी नहीं हटाए जा सकते', 'بدأت البطولة، لا يمكن إزالة المشاركين');
  String get errorRecordEnded => _t('This record has ended and cannot go live again', 'یہ ریکارڈ ختم ہو چکا ہے، دوبارہ لائیو نہیں ہو سکتا', 'यह रिकॉर्ड समाप्त हो चुका है, दोबारा लाइव नहीं हो सकता', 'انتهى هذا السجل ولا يمكن بثه مجددًا');

  // ── Sign in and profile setup ──
  String get signInHeadline => _t('Fly higher,\ntogether.', 'اونچا اڑیں،\nمل کر۔', 'ऊँचा उड़ें,\nसाथ मिलकर।', 'حلّق أعلى،\nمعًا.');
  String get signInTagline => _t('Run tournaments, follow the flights live, and share your loft — anywhere.', 'ٹورنامنٹ کروائیں، پروازیں لائیو دیکھیں اور اپنا لوفٹ کہیں سے بھی شیئر کریں۔', 'टूर्नामेंट कराएँ, उड़ानें लाइव देखें और अपना लॉफ़्ट कहीं से भी शेयर करें।', 'نظّم البطولات، وتابع الطيران مباشرة، وشارك برجك من أي مكان.');
  String get signInToContinue => _t('Sign in to continue', 'جاری رکھنے کے لیے سائن ان کریں', 'जारी रखने के लिए साइन इन करें', 'سجّل الدخول للمتابعة');
  String get continueWithGoogle => _t('Continue with Google', 'Google کے ساتھ جاری رکھیں', 'Google के साथ जारी रखें', 'المتابعة باستخدام Google');
  String get continueWithApple => _t('Continue with Apple', 'Apple کے ساتھ جاری رکھیں', 'Apple के साथ जारी रखें', 'المتابعة باستخدام Apple');
  String get agreeTo => _t('By continuing you agree to our ', 'جاری رکھنے پر آپ متفق ہیں: ', 'जारी रखने पर आप सहमत हैं: ', 'بالمتابعة فإنك توافق على ');
  String get terms => _t('Terms', 'شرائط', 'शर्तें', 'الشروط');
  String get privacyPolicy => _t('Privacy Policy', 'پرائیویسی پالیسی', 'गोपनीयता नीति', 'سياسة الخصوصية');
  String get signInFailed => _t('Sign-in failed', 'سائن ان نہیں ہو سکا', 'साइन इन नहीं हो सका', 'تعذّر تسجيل الدخول');
  String get appleNotEnabled => _t('Apple sign-in is not enabled yet.', 'Apple سائن ان ابھی دستیاب نہیں۔', 'Apple साइन इन अभी उपलब्ध नहीं है।', 'تسجيل الدخول عبر Apple غير متاح بعد.');
  String get splashTagline => _t('The home ground for pigeon-flying', 'کبوتر بازی کا اپنا میدان', 'कबूतरबाज़ी का अपना मैदान', 'بيت هواة سباق الحمام');
  String get setUpProfile => _t('Set up your profile', 'اپنی پروفائل بنائیں', 'अपनी प्रोफ़ाइल बनाएँ', 'أنشئ ملفك الشخصي');
  String get yourFullName => _t('Your full name', 'آپ کا پورا نام', 'आपका पूरा नाम', 'اسمك الكامل');
  String get continueAction => _t('Continue', 'جاری رکھیں', 'जारी रखें', 'متابعة');
  String get setupFailed => _t('Setup failed', 'پروفائل نہیں بن سکی', 'प्रोफ़ाइल नहीं बन सकी', 'تعذّر إعداد الملف');
  String get enterYourName => _t('Please enter your name', 'اپنا نام لکھیں', 'अपना नाम लिखें', 'أدخل اسمك');
  String get enterUsername => _t('Please enter a username', 'یوزرنیم لکھیں', 'यूज़रनेम लिखें', 'أدخل اسم مستخدم');
  String get profileUpdateFailed => _t('Failed to update profile', 'پروفائل اپڈیٹ نہیں ہو سکی', 'प्रोफ़ाइल अपडेट नहीं हो सकी', 'تعذّر تحديث الملف');

  // ── Photo picker ──
  String get selectImageSource => _t('Select image source', 'تصویر کہاں سے لیں', 'फ़ोटो कहाँ से लें', 'اختر مصدر الصورة');
  String get takePhoto => _t('Take photo', 'تصویر کھینچیں', 'फ़ोटो खींचें', 'التقاط صورة');
  String get openCamera => _t('Open device camera', 'کیمرہ کھولیں', 'कैमरा खोलें', 'فتح الكاميرا');
  String get chooseFromGallery => _t('Choose from gallery', 'گیلری سے چنیں', 'गैलरी से चुनें', 'اختيار من المعرض');
  String get selectFromPhotos => _t('Select from photos', 'تصاویر میں سے منتخب کریں', 'फ़ोटो में से चुनें', 'الاختيار من الصور');
  String get changePhoto => _t('Change photo', 'تصویر بدلیں', 'फ़ोटो बदलें', 'تغيير الصورة');

  // ── Chat ──
  String get onlineLabel => _t('online', 'آن لائن', 'ऑनलाइन', 'متصل');
  String get voiceMessage => _t('🎤 Voice message', '🎤 صوتی پیغام', '🎤 वॉइस संदेश', '🎤 رسالة صوتية');
  String get photoMessage => _t('📷 Photo', '📷 تصویر', '📷 फ़ोटो', '📷 صورة');
  String get videoMessage => _t('🎬 Video', '🎬 ویڈیو', '🎬 वीडियो', '🎬 فيديو');
  String get yesterdayShort => _t('Yest', 'کل', 'कल', 'أمس');
  String daysShort(int n) => _t('${n}d', '$n دن', '$n दिन', '$n ي');
  String get uploadFailed => _t('Upload failed', 'اپ لوڈ نہیں ہو سکا', 'अपलोड नहीं हो सका', 'تعذّر الرفع');
  String get micPermissionNeeded => _t('Microphone permission needed', 'مائیکروفون کی اجازت چاہیے', 'माइक्रोफ़ोन की अनुमति चाहिए', 'يلزم إذن الميكروفون');
  String get recordingNotStarted => _t('Could not start recording', 'ریکارڈنگ شروع نہیں ہو سکی', 'रिकॉर्डिंग शुरू नहीं हो सकी', 'تعذّر بدء التسجيل');
  String get recordingTooShort => _t('Recording too short', 'ریکارڈنگ بہت چھوٹی ہے', 'रिकॉर्डिंग बहुत छोटी है', 'التسجيل قصير جدًا');
  String get saySalam => _t('Say salam 👋', 'سلام کہیں 👋', 'सलाम कहें 👋', 'ألقِ السلام 👋');
  String get sendFirstMessage => _t('Send the first message to start the chat.', 'بات شروع کرنے کے لیے پہلا پیغام بھیجیں۔', 'बातचीत शुरू करने के लिए पहला संदेश भेजें।', 'أرسل أول رسالة لبدء المحادثة.');
  String get camera => _t('Camera', 'کیمرہ', 'कैमरा', 'الكاميرا');
  String get gallery => _t('Gallery', 'گیلری', 'गैलरी', 'المعرض');
  String get video => _t('Video', 'ویڈیو', 'वीडियो', 'فيديو');
  String get voice => _t('Voice', 'آواز', 'आवाज़', 'صوت');
  String get videoNotPlayable => _t('Could not play this video.', 'یہ ویڈیو نہیں چل سکی۔', 'यह वीडियो नहीं चल सका।', 'تعذّر تشغيل الفيديو.');
  String get noMessageRequests => _t('No message requests', 'کوئی پیغام کی درخواست نہیں', 'कोई संदेश अनुरोध नहीं', 'لا طلبات مراسلة');
  String get messageRequestsEmptyHint => _t('When someone messages you first, it shows up here.', 'جب کوئی آپ کو پہلی بار پیغام بھیجے گا، یہاں نظر آئے گا۔', 'जब कोई आपको पहली बार संदेश भेजेगा, यहाँ दिखेगा।', 'عندما يراسلك شخص لأول مرة يظهر هنا.');
  String get messageRequestsHint => _t('People who messaged you first. Accept to start chatting — they can only send more once you do.', 'ان لوگوں نے آپ کو پہلے پیغام بھیجا۔ بات شروع کرنے کے لیے قبول کریں، تب ہی وہ مزید پیغام بھیج سکیں گے۔', 'इन लोगों ने आपको पहले संदेश भेजा। बातचीत के लिए स्वीकार करें, तभी वे और संदेश भेज सकेंगे।', 'أشخاص راسلوك أولًا. اقبل لبدء المحادثة، ولن يتمكنوا من إرسال المزيد قبل ذلك.');
  String get sentYouRequest => _t('Sent you a message request', 'آپ کو پیغام کی درخواست بھیجی', 'आपको संदेश अनुरोध भेजा', 'أرسل إليك طلب مراسلة');
  String get messageRequest => _t('Message request', 'پیغام کی درخواست', 'संदेश अनुरोध', 'طلب مراسلة');
  String get requestLimitHint => _t('They can send more only after you accept', 'آپ کے قبول کرنے کے بعد ہی وہ مزید بھیج سکیں گے', 'आपके स्वीकार करने के बाद ही वे और भेज सकेंगे', 'لا يمكنهم إرسال المزيد إلا بعد قبولك');
  String get accept => _t('Accept', 'قبول کریں', 'स्वीकार करें', 'قبول');
  String get deleteRequest => _t('Delete request', 'درخواست حذف کریں', 'अनुरोध हटाएँ', 'حذف الطلب');
  String get requestNotAccepted => _t('Could not accept the request', 'درخواست قبول نہیں ہو سکی', 'अनुरोध स्वीकार नहीं हो सका', 'تعذّر قبول الطلب');
  String get requestNotDeleted => _t('Could not delete the request', 'درخواست حذف نہیں ہو سکی', 'अनुरोध हटाया नहीं जा सका', 'تعذّر حذف الطلب');

  // ── Posts ──
  String get you => _t('You', 'آپ', 'आप', 'أنت');
  String get postTitle => _t('Post', 'پوسٹ', 'पोस्ट', 'منشور');
  String get postNotPublished => _t('Could not publish post', 'پوسٹ شائع نہیں ہو سکی', 'पोस्ट प्रकाशित नहीं हो सकी', 'تعذّر نشر المنشور');
  String get editPost => _t('Edit post', 'پوسٹ میں ترمیم', 'पोस्ट संपादित करें', 'تعديل المنشور');
  String get postSaved => _t('Post saved', 'پوسٹ محفوظ ہو گئی', 'पोस्ट सहेजी गई', 'تم حفظ المنشور');
  String get postNotSaved => _t('Could not save the post', 'پوسٹ محفوظ نہیں ہو سکی', 'पोस्ट सहेजी नहीं जा सकी', 'تعذّر حفظ المنشور');
  String get deletePost => _t('Delete post', 'پوسٹ حذف کریں', 'पोस्ट हटाएँ', 'حذف المنشور');
  String get deletePostQuestion => _t('Delete this post?', 'یہ پوسٹ حذف کریں؟', 'यह पोस्ट हटाएँ?', 'حذف هذا المنشور؟');
  String get deletePostExplain => _t('It will disappear for everyone.', 'یہ سب کے لیے غائب ہو جائے گی۔', 'यह सबके लिए गायब हो जाएगी।', 'سيختفي لدى الجميع.');
  String get postDeleted => _t('Post deleted', 'پوسٹ حذف ہو گئی', 'पोस्ट हट गई', 'تم حذف المنشور');
  String get postHidden => _t('Post hidden from your feed', 'پوسٹ آپ کی فیڈ سے چھپا دی گئی', 'पोस्ट आपकी फ़ीड से छिपा दी गई', 'أُخفي المنشور من صفحتك');
  String get reported => _t('Thanks, we will look into it', 'شکریہ، ہم اسے دیکھیں گے', 'धन्यवाद, हम इसे देखेंगे', 'شكرًا، سننظر في الأمر');
  String get underReview => _t('We are checking it. Others will see it after that.', 'ہم اسے دیکھ رہے ہیں۔ اس کے بعد یہ سب کو نظر آئے گا۔', 'हम इसे देख रहे हैं। इसके बाद यह सबको दिखेगा।', 'نحن نراجعه. سيظهر للآخرين بعد ذلك.');
  String get hidePost => _t('Hide this post', 'یہ پوسٹ چھپائیں', 'यह पोस्ट छिपाएँ', 'إخفاء هذا المنشور');
  String followName(String name) => _t('Follow $name', '$name کو فالو کریں', '$name को फ़ॉलो करें', 'متابعة $name');
  String unfollowName(String name) => _t('Unfollow $name', '$name کو ان فالو کریں', '$name को अनफ़ॉलो करें', 'إلغاء متابعة $name');
  String get sharePost => _t('Share post', 'پوسٹ شیئر کریں', 'पोस्ट शेयर करें', 'مشاركة المنشور');
  String get reportPost => _t('Report post', 'پوسٹ کی شکایت کریں', 'पोस्ट की शिकायत करें', 'الإبلاغ عن المنشور');
  String get reportAccount => _t('Report this account', 'اس اکاؤنٹ کی شکایت کریں', 'इस खाते की शिकायत करें', 'الإبلاغ عن هذا الحساب');
  String get reportTournament => _t('Report this tournament', 'اس ٹورنامنٹ کی شکایت کریں', 'इस टूर्नामेंट की शिकायत करें', 'الإبلاغ عن هذه البطولة');
  String get reportMessage => _t('Report this message', 'اس پیغام کی شکایت کریں', 'इस संदेश की शिकायत करें', 'الإبلاغ عن هذه الرسالة');
  String get reasonBetting => _t('Betting or gambling', 'سٹہ یا جوا', 'सट्टा या जुआ', 'مراهنة أو قمار');
  String get reasonCheating => _t('Wrong results or cheating', 'غلط نتائج یا دھوکا', 'गलत नतीजे या धोखा', 'نتائج خاطئة أو غش');
  String get reasonSpam => _t('Spam', 'اسپیم', 'स्पैम', 'محتوى مزعج');
  String get reasonAbuse => _t('Abuse or harassment', 'بدتمیزی یا ہراسانی', 'दुर्व्यवहार या उत्पीड़न', 'إساءة أو مضايقة');
  String get reasonInappropriate => _t('Inappropriate content', 'نامناسب مواد', 'अनुचित सामग्री', 'محتوى غير لائق');
  String get reasonOther => _t('Something else', 'کچھ اور', 'कुछ और', 'شيء آخر');
  String viewsAndLikes(int views, int likes) => _t('$views views, $likes likes', '$views ویوز، $likes لائکس', '$views व्यूज़, $likes लाइक', '$views مشاهدة، $likes إعجاب');

  // ── Records ──
  String get addPigeon => _t('Add pigeon', 'کبوتر شامل کریں', 'कबूतर जोड़ें', 'إضافة حمامة');
  String get editPigeon => _t('Edit pigeon', 'کبوتر میں ترمیم', 'कबूतर संपादित करें', 'تعديل الحمامة');
  String get savePigeon => _t('Save pigeon', 'کبوتر محفوظ کریں', 'कबूतर सहेजें', 'حفظ الحمامة');
  String get tooManyPigeons => _t('Recorded pigeons cannot exceed total flown', 'درج کبوتر کل اڑائے گئے کبوتروں سے زیادہ نہیں ہو سکتے', 'दर्ज कबूतर कुल उड़ाए गए कबूतरों से ज़्यादा नहीं हो सकते', 'لا يمكن أن يتجاوز العدد المسجل إجمالي ما طار');
  String get recordNotSaved => _t('Could not save record', 'ریکارڈ محفوظ نہیں ہو سکا', 'रिकॉर्ड सहेजा नहीं जा सका', 'تعذّر حفظ السجل');
  String pigeonNotAdded(String name) => _t('Could not add $name', '$name شامل نہیں ہو سکا', '$name नहीं जुड़ सका', 'تعذّرت إضافة $name');
  String get savedNotLive => _t('Saved, but could not go live', 'محفوظ ہو گیا، لیکن لائیو نہیں ہو سکا', 'सहेजा गया, लेकिन लाइव नहीं हो सका', 'حُفظ، لكن تعذّر البث المباشر');
  String get newDayRecord => _t('New day record', 'دن کا نیا ریکارڈ', 'दिन का नया रिकॉर्ड', 'سجل يوم جديد');
  String get dateLabel => _t('Date', 'تاریخ', 'तारीख़', 'التاريخ');
  String get totalPigeonsFlown => _t('Total pigeons flown', 'کل اڑائے گئے کبوتر', 'कुल उड़ाए गए कबूतर', 'إجمالي الحمام الطائر');
  String pigeonsWithCount(int n) => _t('Pigeons ($n)', 'کبوتر ($n)', 'कबूतर ($n)', 'الحمام ($n)');
  String get tapEditSwipeDelete => _t('tap to edit · swipe to delete', 'ترمیم کے لیے دبائیں · حذف کے لیے سوائپ کریں', 'संपादन के लिए टैप · हटाने के लिए स्वाइप', 'اضغط للتعديل · اسحب للحذف');
  String get noPigeonsAdded => _t('No pigeons added yet — add each returned pigeon with its landing time.', 'ابھی کوئی کبوتر شامل نہیں۔ ہر واپس آنے والا کبوتر اترنے کے وقت کے ساتھ شامل کریں۔', 'अभी कोई कबूतर नहीं जोड़ा। हर लौटे कबूतर को उतरने के समय के साथ जोड़ें।', 'لم تُضف أي حمامة بعد. أضف كل حمامة عائدة مع وقت هبوطها.');
  String get makeThisLive => _t('Make this live', 'اسے لائیو کریں', 'इसे लाइव करें', 'بث هذا مباشرة');
  String get makeLiveHint => _t('Followers see it in "Live now" + get notified', 'فالوورز اسے "ابھی لائیو" میں دیکھیں گے اور انہیں اطلاع ملے گی', 'फ़ॉलोअर्स इसे "अभी लाइव" में देखेंगे और उन्हें सूचना मिलेगी', 'يراه المتابعون في «مباشر الآن» ويصلهم إشعار');
  String get goLiveAndSave => _t('Go live & save', 'لائیو کریں اور محفوظ کریں', 'लाइव करें और सहेजें', 'بث مباشر وحفظ');
  String get saveRecord => _t('Save record', 'ریکارڈ محفوظ کریں', 'रिकॉर्ड सहेजें', 'حفظ السجل');
  String get noLiveRecordFound => _t('No live record found.', 'کوئی لائیو ریکارڈ نہیں ملا۔', 'कोई लाइव रिकॉर्ड नहीं मिला।', 'لا يوجد سجل مباشر.');
  String get endLiveQuestion => _t('End live record?', 'لائیو ریکارڈ ختم کریں؟', 'लाइव रिकॉर्ड समाप्त करें?', 'إنهاء السجل المباشر؟');
  String get endLiveExplain => _t('This will complete your live flight record and save it to your history.', 'آپ کا لائیو ریکارڈ مکمل ہو کر ہسٹری میں محفوظ ہو جائے گا۔', 'आपका लाइव रिकॉर्ड पूरा होकर इतिहास में सहेजा जाएगा।', 'سيكتمل سجلك المباشر ويُحفظ في سجلاتك.');
  String get endAndSave => _t('End & save', 'ختم کر کے محفوظ کریں', 'समाप्त करके सहेजें', 'إنهاء وحفظ');
  String get liveEndedSaved => _t('Live record ended and saved to history.', 'لائیو ریکارڈ ختم ہو کر ہسٹری میں محفوظ ہو گیا۔', 'लाइव रिकॉर्ड समाप्त होकर इतिहास में सहेजा गया।', 'انتهى السجل المباشر وحُفظ.');
  String get liveRecord => _t('Live record', 'لائیو ریکارڈ', 'लाइव रिकॉर्ड', 'سجل مباشر');
  String get myRecord => _t('My record', 'میرا ریکارڈ', 'मेरा रिकॉर्ड', 'سجلي');
  String get recordNotFound => _t('Record not found', 'ریکارڈ نہیں ملا', 'रिकॉर्ड नहीं मिला', 'السجل غير موجود');
  String dateAndFly(String date, String time) => _t('Date: $date · Fly: $time', 'تاریخ: $date · اڑان: $time', 'तारीख़: $date · उड़ान: $time', 'التاريخ: $date · الإطلاق: $time');
  String flyAt(String time) => _t('Fly $time', 'اڑان $time', 'उड़ान $time', 'الإطلاق $time');
  String get youAreLive => _t('You\'re live', 'آپ لائیو ہیں', 'आप लाइव हैं', 'أنت على الهواء');
  String viewersAndLanded(int viewers, int landed) => _t('$viewers viewers · $landed landed', '$viewers ناظرین · $landed اترے', '$viewers दर्शक · $landed उतरे', '$viewers مشاهد · هبطت $landed');
  String get end => _t('End', 'ختم کریں', 'समाप्त', 'إنهاء');
  String get liveUpdating => _t('LIVE · updating now', 'لائیو · ابھی اپڈیٹ ہو رہا ہے', 'लाइव · अभी अपडेट हो रहा है', 'مباشر · يتحدث الآن');
  String get recordHasEnded => _t('This record has ended', 'یہ ریکارڈ ختم ہو چکا ہے', 'यह रिकॉर्ड समाप्त हो चुका है', 'انتهى هذا السجل');
  String get noPigeonsLanded => _t('No pigeons have landed yet.', 'ابھی کوئی کبوتر نہیں اترا۔', 'अभी कोई कबूतर नहीं उतरा।', 'لم تهبط أي حمامة بعد.');
  String get noLandingsOwner => _t('No landings recorded yet. Tap "Add landing" when a pigeon returns.', 'ابھی کوئی لینڈنگ درج نہیں۔ کبوتر واپس آئے تو "لینڈنگ شامل کریں" دبائیں۔', 'अभी कोई लैंडिंग दर्ज नहीं। कबूतर लौटे तो "लैंडिंग जोड़ें" दबाएँ।', 'لا يوجد هبوط مسجل. اضغط «إضافة هبوط» عند عودة حمامة.');
  String get noLandingsRecorded => _t('No landings recorded.', 'کوئی لینڈنگ درج نہیں۔', 'कोई लैंडिंग दर्ज नहीं।', 'لا يوجد هبوط مسجل.');
  String flownCount(int n) => _t('$n flown', '$n اڑائے', '$n उड़ाए', 'طار $n');
  String get endLiveAndSave => _t('End live & save', 'لائیو ختم کر کے محفوظ کریں', 'लाइव समाप्त करके सहेजें', 'إنهاء البث وحفظ');
  String get makeRecordLiveQuestion => _t('Make this record live?', 'یہ ریکارڈ لائیو کریں؟', 'यह रिकॉर्ड लाइव करें?', 'بث هذا السجل مباشرة؟');
  String get makeRecordLiveExplain => _t('Everyone can watch it for 24 hours and your followers are notified.', '24 گھنٹے تک سب اسے دیکھ سکیں گے اور آپ کے فالوورز کو اطلاع ملے گی۔', '24 घंटे तक सब इसे देख सकेंगे और आपके फ़ॉलोअर्स को सूचना मिलेगी।', 'يمكن للجميع مشاهدته لمدة 24 ساعة وسيصل إشعار لمتابعيك.');
  String get privateOnlyYou => _t('Private · only you can see this', 'پرائیویٹ · صرف آپ دیکھ سکتے ہیں', 'निजी · केवल आप देख सकते हैं', 'خاص · أنت فقط من يراه');
  String get endedSaved => _t('Ended · saved to your history', 'ختم · ہسٹری میں محفوظ', 'समाप्त · इतिहास में सहेजा गया', 'انتهى · محفوظ في سجلاتك');
  String get goingLive => _t('Going live…', 'لائیو ہو رہا ہے…', 'लाइव हो रहा है…', 'جارٍ البث…');
  String get makeLive => _t('Make live', 'لائیو کریں', 'लाइव करें', 'بث مباشر');
  String get recordLanding => _t('Record landing', 'لینڈنگ درج کریں', 'लैंडिंग दर्ज करें', 'تسجيل الهبوط');

  // ── Create tournament ──
  String get enterTournamentTitle => _t('Please enter the tournament title', 'ٹورنامنٹ کا نام لکھیں', 'टूर्नामेंट का नाम लिखें', 'أدخل اسم البطولة');
  String get tournamentNotOpened => _t('The tournament was created but could not be opened', 'ٹورنامنٹ بن گیا لیکن کھل نہیں سکا', 'टूर्नामेंट बन गया लेकिन खुल नहीं सका', 'أُنشئت البطولة لكن تعذّر فتحها');
  String get tournamentCreated => _t('Tournament created! Now add participants.', 'ٹورنامنٹ بن گیا! اب شرکاء شامل کریں۔', 'टूर्नामेंट बन गया! अब प्रतिभागी जोड़ें।', 'أُنشئت البطولة! أضف المشاركين الآن.');
  String get tournamentMissing => _t('Tournament not found', 'ٹورنامنٹ نہیں ملا', 'टूर्नामेंट नहीं मिला', 'البطولة غير موجودة');
  String get tournamentUpdated => _t('Tournament updated', 'ٹورنامنٹ اپڈیٹ ہو گیا', 'टूर्नामेंट अपडेट हो गया', 'تم تحديث البطولة');
  String get editTournament => _t('Edit tournament', 'ٹورنامنٹ میں ترمیم', 'टूर्नामेंट संपादित करें', 'تعديل البطولة');
  String get coverOptional => _t('Cover image · optional', 'کور تصویر · اختیاری', 'कवर फ़ोटो · वैकल्पिक', 'صورة الغلاف · اختياري');
  String get coverSelected => _t('Cover photo selected', 'کور تصویر منتخب ہو گئی', 'कवर फ़ोटो चुनी गई', 'تم اختيار صورة الغلاف');
  String get addCover => _t('Add a cover photo', 'کور تصویر لگائیں', 'कवर फ़ोटो लगाएँ', 'أضف صورة غلاف');
  String get tapToChangePhoto => _t('Tap to change photo', 'تصویر بدلنے کے لیے دبائیں', 'फ़ोटो बदलने के लिए टैप करें', 'اضغط لتغيير الصورة');
  String get noCoverHint => _t('No photo? A gradient cover is used.', 'تصویر نہیں؟ رنگین کور لگ جائے گا۔', 'फ़ोटो नहीं? रंगीन कवर लग जाएगा।', 'لا صورة؟ سيُستخدم غلاف ملوّن.');
  String get titleLabel => _t('Title', 'عنوان', 'शीर्षक', 'العنوان');
  String get rules => _t('Rules', 'قواعد', 'नियम', 'القواعد');
  String get rulesHint => _t('Describe the tournament rules…', 'ٹورنامنٹ کے قواعد لکھیں…', 'टूर्नामेंट के नियम लिखें…', 'اكتب قواعد البطولة…');
  String get numberOfDays => _t('No. of days', 'دنوں کی تعداد', 'दिनों की संख्या', 'عدد الأيام');
  String get scheduleLabel => _t('Schedule', 'شیڈول', 'शेड्यूल', 'الجدول');
  String get endingTime => _t('Ending time', 'ختم ہونے کا وقت', 'समाप्ति समय', 'وقت الانتهاء');
  String get startDate => _t('Start date', 'شروع ہونے کی تاریخ', 'शुरू होने की तारीख़', 'تاريخ البدء');
  String get yourContactNumber => _t('Your contact number', 'آپ کا رابطہ نمبر', 'आपका संपर्क नंबर', 'رقم التواصل');
  String get contactNumberHint => _t('Shown on the tournament — people reach you on WhatsApp or call.', 'ٹورنامنٹ پر نظر آئے گا، لوگ WhatsApp یا کال پر رابطہ کریں گے۔', 'टूर्नामेंट पर दिखेगा, लोग WhatsApp या कॉल से संपर्क करेंगे।', 'يظهر في البطولة ليتواصل معك الناس عبر واتساب أو الاتصال.');

  // ── Participants ──
  String loftNumber(int n) => _t('Loft no. $n', 'چھت نمبر $n', 'छत नंबर $n', 'برج رقم $n');
  String get participant => _t('Participant', 'شریک', 'प्रतिभागी', 'مشارك');
  String get participants => _t('Participants', 'شرکاء', 'प्रतिभागी', 'المشاركون');
  String participantsWithCount(int n) => _t('Participants ($n)', 'شرکاء ($n)', 'प्रतिभागी ($n)', 'المشاركون ($n)');
  String get addParticipant => _t('Add participant', 'شریک شامل کریں', 'प्रतिभागी जोड़ें', 'إضافة مشارك');
  String get editParticipant => _t('Edit participant', 'شریک میں ترمیم', 'प्रतिभागी संपादित करें', 'تعديل المشارك');
  String get manageParticipants => _t('Manage participants', 'شرکاء کا انتظام', 'प्रतिभागी प्रबंधित करें', 'إدارة المشاركين');
  String get saveParticipant => _t('Save participant', 'شریک محفوظ کریں', 'प्रतिभागी सहेजें', 'حفظ المشارك');
  String get enterParticipantName => _t('Please enter the participant name', 'شریک کا نام لکھیں', 'प्रतिभागी का नाम लिखें', 'أدخل اسم المشارك');
  String get participantNameHint => _t('Participant name', 'شریک کا نام', 'प्रतिभागी का नाम', 'اسم المشارك');
  String get contactOptional => _t('Contact no · optional', 'رابطہ نمبر · اختیاری', 'संपर्क नंबर · वैकल्पिक', 'رقم التواصل · اختياري');
  String get whatsAppNumberHint => _t('e.g. WhatsApp number', 'مثلاً WhatsApp نمبر', 'जैसे WhatsApp नंबर', 'مثال: رقم واتساب');
  String get phoneOptional => _t('Phone · optional', 'فون · اختیاری', 'फ़ोन · वैकल्पिक', 'الهاتف · اختياري');
  String get phoneNumber => _t('Phone number', 'فون نمبر', 'फ़ोन नंबर', 'رقم الهاتف');
  String get addressOptional => _t('Address · optional', 'پتہ · اختیاری', 'पता · वैकल्पिक', 'العنوان · اختياري');
  String get addressHint => _t('City / loft address', 'شہر / لوفٹ کا پتہ', 'शहर / लॉफ़्ट का पता', 'المدينة / عنوان البرج');
  String removeParticipantQuestion(String name) => _t('Remove $name from this tournament?', '$name کو اس ٹورنامنٹ سے ہٹائیں؟', '$name को इस टूर्नामेंट से हटाएँ?', 'إزالة $name من هذه البطولة؟');
  String addedCount(int n) => _t('Added · $n', 'شامل · $n', 'जोड़े गए · $n', 'المضافون · $n');
  String get noParticipants => _t('No participants added yet', 'ابھی کوئی شریک شامل نہیں', 'अभी कोई प्रतिभागी नहीं जोड़ा', 'لم يُضف أي مشارك بعد');
  String birdsLanded(int n) => _t('$n ${n == 1 ? 'bird' : 'birds'} landed', '$n کبوتر اترے', '$n कबूतर उतरे', 'هبطت $n حمامة');

  // ── Tournament detail ──
  String get participantAdded => _t('Participant added', 'شریک شامل ہو گیا', 'प्रतिभागी जुड़ गया', 'تمت إضافة المشارك');
  String get deleteTournament => _t('Delete tournament', 'ٹورنامنٹ حذف کریں', 'टूर्नामेंट हटाएँ', 'حذف البطولة');
  String get deleteTournamentQuestion => _t('Delete tournament?', 'ٹورنامنٹ حذف کریں؟', 'टूर्नामेंट हटाएँ?', 'حذف البطولة؟');
  String deleteTournamentExplain(String title) => _t('"$title" and its results will disappear for everyone.', '"$title" اور اس کے نتائج سب کے لیے ختم ہو جائیں گے۔', '"$title" और इसके नतीजे सबके लिए हट जाएँगे।', 'ستختفي «$title» ونتائجها للجميع.');
  String get tournamentDeleted => _t('Tournament deleted', 'ٹورنامنٹ حذف ہو گیا', 'टूर्नामेंट हट गया', 'تم حذف البطولة');
  String get shareTournament => _t('Share tournament', 'ٹورنامنٹ شیئر کریں', 'टूर्नामेंट शेयर करें', 'مشاركة البطولة');
  String get addParticipantsFirst => _t('Please add participants first to record flights.', 'پرواز درج کرنے سے پہلے شرکاء شامل کریں۔', 'उड़ान दर्ज करने से पहले प्रतिभागी जोड़ें।', 'أضف مشاركين أولًا لتسجيل الطيران.');
  String get noScheduledDays => _t('Tournament has no scheduled days.', 'ٹورنامنٹ کا کوئی دن مقرر نہیں۔', 'टूर्नामेंट का कोई दिन तय नहीं।', 'لا أيام مجدولة للبطولة.');
  String get recordPigeonLanding => _t('Record pigeon landing', 'کبوتر کی لینڈنگ درج کریں', 'कबूतर की लैंडिंग दर्ज करें', 'تسجيل هبوط حمامة');
  String get flightDay => _t('Flight day', 'پرواز کا دن', 'उड़ान का दिन', 'يوم الطيران');
  String get saveFlightResult => _t('Save flight result', 'نتیجہ محفوظ کریں', 'नतीजा सहेजें', 'حفظ النتيجة');
  String get landingRecorded => _t('Landing recorded', 'لینڈنگ درج ہو گئی', 'लैंडिंग दर्ज हो गई', 'تم تسجيل الهبوط');
  String get landingNotRecorded => _t('Failed to record landing', 'لینڈنگ درج نہیں ہو سکی', 'लैंडिंग दर्ज नहीं हो सकी', 'تعذّر تسجيل الهبوط');
  String get failedLoadTournament => _t('Failed to load tournament', 'ٹورنامنٹ لوڈ نہیں ہو سکا', 'टूर्नामेंट लोड नहीं हो सका', 'تعذّر تحميل البطولة');
  String get youCreatedThis => _t('You created this', 'یہ آپ نے بنایا', 'यह आपने बनाया', 'أنت من أنشأها');
  String get tournamentCompleted => _t('Tournament completed', 'ٹورنامنٹ مکمل', 'टूर्नामेंट पूरा', 'اكتملت البطولة');
  String get leaderboardChampion => _t('Leaderboard champion', 'سرِفہرست', 'शीर्ष पर', 'متصدر الترتيب');
  String winnerLine(String name, String time) => _t('Winner: $name ($time)', 'فاتح: $name ($time)', 'विजेता: $name ($time)', 'الفائز: $name ($time)');
  String get recordFlight => _t('Record flight', 'پرواز درج کریں', 'उड़ान दर्ज करें', 'تسجيل طيران');
  String get standings => _t('Standings', 'درجہ بندی', 'रैंकिंग', 'الترتيب');
  String get noFlightLandings => _t('No flight landings recorded yet', 'ابھی کوئی لینڈنگ درج نہیں', 'अभी कोई लैंडिंग दर्ज नहीं', 'لا هبوط مسجل بعد');
  String get resultsAppearHere => _t('Results will appear here as pigeons land.', 'کبوتر اترنے پر نتائج یہاں نظر آئیں گے۔', 'कबूतर उतरने पर नतीजे यहाँ दिखेंगे।', 'ستظهر النتائج هنا عند هبوط الحمام.');
  String get overallTournamentTotal => _t('Overall tournament total', 'ٹورنامنٹ کا کل وقت', 'टूर्नामेंट का कुल समय', 'إجمالي البطولة');
  String get totalFlightTimeHint => _t('Total flight time of all returned birds', 'واپس آنے والے تمام کبوتروں کا کل وقت', 'लौटे सभी कबूतरों का कुल समय', 'إجمالي وقت طيران الحمام العائد');
  String get addParticipantHint => _t('Add a new player / loft to this tournament', 'اس ٹورنامنٹ میں نیا کھلاڑی / لوفٹ شامل کریں', 'इस टूर्नामेंट में नया खिलाड़ी / लॉफ़्ट जोड़ें', 'أضف لاعبًا / برجًا جديدًا للبطولة');
  String averageLine(String time) => _t('Average: $time', 'اوسط: $time', 'औसत: $time', 'المتوسط: $time');
  String get rulesAndDetails => _t('Tournament rules & details', 'ٹورنامنٹ کے قواعد و تفصیل', 'टूर्नामेंट के नियम और विवरण', 'قواعد البطولة وتفاصيلها');
  String get defaultRules => _t('1. All pigeons must be released at the official fly time.\n2. Only pigeons returning before sunset will be counted.\n3. The participant with the highest total flight time wins.', '1. تمام کبوتر مقررہ وقت پر اڑائے جائیں گے۔\n2. صرف سورج غروب ہونے سے پہلے واپس آنے والے کبوتر گنے جائیں گے۔\n3. سب سے زیادہ کل پرواز والا شریک جیتے گا۔', '1. सभी कबूतर तय समय पर उड़ाए जाएँगे।\n2. केवल सूर्यास्त से पहले लौटे कबूतर गिने जाएँगे।\n3. सबसे ज़्यादा कुल उड़ान समय वाला प्रतिभागी जीतेगा।', '1. يجب إطلاق كل الحمام في الوقت الرسمي.\n2. يُحسب فقط الحمام العائد قبل الغروب.\n3. يفوز المشارك صاحب أعلى إجمالي وقت طيران.');

  // ── Participant detail ──
  String get failedLoadDetails => _t('Failed to load details', 'تفصیل لوڈ نہیں ہو سکی', 'विवरण लोड नहीं हो सका', 'تعذّر تحميل التفاصيل');
  String upcomingDayMessage(String date) => _t('Upcoming day. Landings can only be recorded on $date.', 'یہ دن ابھی آنا ہے۔ لینڈنگ صرف $date کو درج ہو سکتی ہے۔', 'यह दिन अभी आना है। लैंडिंग केवल $date को दर्ज हो सकती है।', 'يوم قادم. يمكن تسجيل الهبوط في $date فقط.');
  String get dayEndedMessage => _t('Day ended. New landings cannot be added, but existing ones can be edited or deleted.', 'دن ختم ہو گیا۔ نئی لینڈنگ شامل نہیں ہو سکتی، پہلے والی میں ترمیم یا حذف ہو سکتا ہے۔', 'दिन समाप्त हो गया। नई लैंडिंग नहीं जुड़ सकती, पुरानी संपादित या हटाई जा सकती है।', 'انتهى اليوم. لا يمكن إضافة هبوط جديد، ويمكن تعديل الموجود أو حذفه.');
  String get editPigeonLanding => _t('Edit pigeon landing', 'لینڈنگ میں ترمیم', 'लैंडिंग संपादित करें', 'تعديل الهبوط');
  String get landingUpdated => _t('Landing updated', 'لینڈنگ اپڈیٹ ہو گئی', 'लैंडिंग अपडेट हो गई', 'تم تحديث الهبوط');
  String get landingNotUpdated => _t('Failed to update landing', 'لینڈنگ اپڈیٹ نہیں ہو سکی', 'लैंडिंग अपडेट नहीं हो सकी', 'تعذّر تحديث الهبوط');
  String get thisPigeon => _t('this pigeon', 'یہ کبوتر', 'यह कबूतर', 'هذه الحمامة');
  String get deleteLandingQuestion => _t('Delete landing?', 'لینڈنگ حذف کریں؟', 'लैंडिंग हटाएँ?', 'حذف الهبوط؟');
  String deleteLandingExplain(String name) => _t('Delete the landing of "$name"? The totals will be recalculated.', '"$name" کی لینڈنگ حذف کریں؟ کل وقت دوبارہ شمار ہو گا۔', '"$name" की लैंडिंग हटाएँ? कुल समय फिर से गिना जाएगा।', 'حذف هبوط «$name»؟ سيُعاد حساب الإجمالي.');
  String get landingDeleted => _t('Landing deleted', 'لینڈنگ حذف ہو گئی', 'लैंडिंग हट गई', 'تم حذف الهبوط');
  String get landingNotDeleted => _t('Failed to delete landing', 'لینڈنگ حذف نہیں ہو سکی', 'लैंडिंग हटाई नहीं जा सकी', 'تعذّر حذف الهبوط');
  String shareRecordOf(String name) => _t('Share $name\'s record', '$name کا ریکارڈ شیئر کریں', '$name का रिकॉर्ड शेयर करें', 'مشاركة سجل $name');
  String get shareRecordHint => _t('Day-by-day landings & totals', 'ہر دن کی لینڈنگ اور کل وقت', 'हर दिन की लैंडिंग और कुल समय', 'الهبوط والإجمالي لكل يوم');
  String get youAreOrganizer => _t('You are the organizer — you can record landings', 'آپ منتظم ہیں، لینڈنگ درج کر سکتے ہیں', 'आप आयोजक हैं, लैंडिंग दर्ज कर सकते हैं', 'أنت المنظم ويمكنك تسجيل الهبوط');
  String rankAndLanded(Object rank, Object landed) => _t('Rank #$rank · $landed landed', 'رینک #$rank · $landed اترے', 'रैंक #$rank · $landed उतरे', 'المركز #$rank · هبطت $landed');
  String get addPigeonOrLanding => _t('Add pigeon / landing', 'کبوتر / لینڈنگ شامل کریں', 'कबूतर / लैंडिंग जोड़ें', 'إضافة حمامة / هبوط');
  String get activeToday => _t('Active today', 'آج جاری', 'आज जारी', 'نشط اليوم');
  String get addLandingHint => _t('name · landing time → duration auto', 'نام · اترنے کا وقت ← دورانیہ خودبخود', 'नाम · उतरने का समय → अवधि अपने आप', 'الاسم · وقت الهبوط ← المدة تلقائيًا');
  String get upcomingDayTitle => _t('Upcoming day', 'آنے والا دن', 'आने वाला दिन', 'يوم قادم');
  String upcomingDayHint(String date) => _t('Recording opens on $date.', 'اندراج $date کو کھلے گا۔', 'दर्ज करना $date को खुलेगा।', 'يُفتح التسجيل في $date.');
  String get dayEndedTitle => _t('Day ended — new landings closed', 'دن ختم، نئی لینڈنگ بند', 'दिन समाप्त, नई लैंडिंग बंद', 'انتهى اليوم، أُغلق تسجيل الهبوط');
  String get dayEndedHint => _t('Existing landings can be edited or deleted below.', 'پہلے سے درج لینڈنگ نیچے ترمیم یا حذف ہو سکتی ہے۔', 'पहले से दर्ज लैंडिंग नीचे संपादित या हटाई जा सकती है।', 'يمكن تعديل الهبوط المسجل أو حذفه أدناه.');
  String noPigeonsOnDay(int n) => _t('No pigeons landed yet on day $n', 'دن $n میں ابھی کوئی کبوتر نہیں اترا', 'दिन $n में अभी कोई कबूतर नहीं उतरा', 'لم تهبط أي حمامة في اليوم $n');
  String futureDayHint(String date) => _t('This day is in the future. Landings can only be entered on $date.', 'یہ دن ابھی آنا ہے۔ لینڈنگ صرف $date کو درج ہو گی۔', 'यह दिन अभी आना है। लैंडिंग केवल $date को दर्ज होगी।', 'هذا يوم قادم. يُسجل الهبوط في $date فقط.');
  String get endedWithoutLandings => _t('This day has ended without recorded landings.', 'یہ دن بغیر کسی لینڈنگ کے ختم ہوا۔', 'यह दिन बिना किसी लैंडिंग के समाप्त हुआ।', 'انتهى هذا اليوم دون تسجيل هبوط.');
  String get tapAddLandingHint => _t('Tap "Add pigeon / landing" above to record today\'s flight.', 'آج کی پرواز درج کرنے کے لیے اوپر "کبوتر / لینڈنگ شامل کریں" دبائیں۔', 'आज की उड़ान दर्ज करने के लिए ऊपर "कबूतर / लैंडिंग जोड़ें" दबाएँ।', 'اضغط «إضافة حمامة / هبوط» أعلاه لتسجيل طيران اليوم.');
  String get flightsAppearHere => _t('Flights will appear here as pigeons return.', 'کبوتر واپس آنے پر پروازیں یہاں نظر آئیں گی۔', 'कबूतर लौटने पर उड़ानें यहाँ दिखेंगी।', 'ستظهر الرحلات هنا عند عودة الحمام.');
  String get overall => _t('Overall', 'مجموعی', 'कुल मिलाकर', 'الإجمالي');
  String resultsFrom(String date) => _t('Results will appear from $date.', 'نتائج $date سے نظر آئیں گے۔', 'नतीजे $date से दिखेंगे।', 'ستظهر النتائج ابتداءً من $date.');
  String dayTotal(int n) => _t('Day $n total', 'دن $n کا کل', 'दिन $n का कुल', 'إجمالي اليوم $n');
  String get overallTotalAllDays => _t('Overall total · all days', 'مجموعی کل · تمام دن', 'कुल योग · सभी दिन', 'الإجمالي · كل الأيام');
  String get today => _t('Today', 'آج', 'आज', 'اليوم');

  // ── Winner ──
  String get winner => _t('Winner', 'فاتح', 'विजेता', 'الفائز');
  String contactOf(String role) => _t('$role contact', '$role کا رابطہ', '$role का संपर्क', 'تواصل: $role');
  String get failedLoadWinner => _t('Failed to load winner information', 'فاتح کی معلومات لوڈ نہیں ہو سکیں', 'विजेता की जानकारी लोड नहीं हो सकी', 'تعذّر تحميل بيانات الفائز');
  String get champion => _t('Champion', 'چیمپئن', 'चैंपियन', 'البطل');
  String firstOf(int participants, String days) => _t('1st of $participants participants · $days', '$participants شرکاء میں اول · $days', '$participants प्रतिभागियों में पहला · $days', 'الأول بين $participants مشاركين · $days');
  String get overallTotal => _t('Overall total', 'مجموعی کل', 'कुल योग', 'الإجمالي');
  String pigeonsCompleted(int n) => _t('$n pigeons completed the flight', '$n کبوتروں نے پرواز مکمل کی', '$n कबूतरों ने उड़ान पूरी की', 'أكملت $n حمامة الطيران');
  String get shareResult => _t('Share result', 'نتیجہ شیئر کریں', 'नतीजा शेयर करें', 'مشاركة النتيجة');
  String wonWith(String name, String title, String time) => _t('$name won $title with $time', '$name نے $time کے ساتھ $title جیتا', '$name ने $time के साथ $title जीता', 'فاز $name ببطولة $title بزمن $time');

  // ── Contact and share sheets ──
  String couldNotOpen(String phone) => _t('Could not open $phone', '$phone نہیں کھل سکا', '$phone नहीं खुल सका', 'تعذّر فتح $phone');
  String get numberCopied => _t('Number copied', 'نمبر کاپی ہو گیا', 'नंबर कॉपी हो गया', 'تم نسخ الرقم');
  String get call => _t('Call', 'کال کریں', 'कॉल करें', 'اتصال');
  String get dialPad => _t('Dial pad', 'ڈائل پیڈ', 'डायल पैड', 'لوحة الاتصال');
  String get copyNumber => _t('Copy number', 'نمبر کاپی کریں', 'नंबर कॉपी करें', 'نسخ الرقم');
  String get fileNotCreated => _t('Could not create the file', 'فائل نہیں بن سکی', 'फ़ाइल नहीं बन सकी', 'تعذّر إنشاء الملف');
  String get shareStandings => _t('Share standings', 'درجہ بندی شیئر کریں', 'रैंकिंग शेयर करें', 'مشاركة الترتيب');
  String get whatsAppAnywhere => _t('WhatsApp · anywhere', 'WhatsApp · کہیں بھی', 'WhatsApp · कहीं भी', 'واتساب · أي مكان');
  String get exportStandings => _t('Export standings', 'درجہ بندی ایکسپورٹ کریں', 'रैंकिंग एक्सपोर्ट करें', 'تصدير الترتيب');
  String get pdfReport => _t('PDF report', 'PDF رپورٹ', 'PDF रिपोर्ट', 'تقرير PDF');
  String get excelSheet => _t('Excel spreadsheet', 'Excel شیٹ', 'Excel शीट', 'جدول Excel');
  String get textSummary => _t('Text summary', 'تحریری خلاصہ', 'टेक्स्ट सारांश', 'ملخص نصي');
  String get copyOrSend => _t('copy / send', 'کاپی / بھیجیں', 'कॉपी / भेजें', 'نسخ / إرسال');
  String get imageCard => _t('Image card', 'تصویری کارڈ', 'इमेज कार्ड', 'بطاقة صورة');

  // Dialogs the admin panel puts in front of a person
  String get maintenanceTitle => _t('We will be back soon', 'ہم جلد واپس آئیں گے', 'हम जल्द वापस आएँगे', 'سنعود قريبًا');
  String get maintenanceBody => _t('PigeonFly is being repaired. Please try again in a little while.', 'PigeonFly پر کام ہو رہا ہے۔ تھوڑی دیر بعد دوبارہ کوشش کریں۔', 'PigeonFly पर काम चल रहा है। थोड़ी देर बाद फिर कोशिश करें।', 'نقوم بإصلاح PigeonFly. حاول مرة أخرى بعد قليل.');
  String get suspendedTitle => _t('Your account is suspended', 'آپ کا اکاؤنٹ معطل ہے', 'आपका खाता निलंबित है', 'حسابك موقوف');
  String get suspendedBody => _t('You cannot use PigeonFly until then.', 'آپ اس وقت تک PigeonFly استعمال نہیں کر سکتے۔', 'तब तक आप PigeonFly का उपयोग नहीं कर सकते।', 'لا يمكنك استخدام PigeonFly حتى ذلك الحين.');
  String suspendedUntil(DateTime d, String time) => _t('You can come back on ${dayMonth(d)}, $time', 'آپ ${dayMonth(d)}، $time پر واپس آ سکتے ہیں', 'आप ${dayMonth(d)}, $time पर वापस आ सकते हैं', 'يمكنك العودة في ${dayMonth(d)}، $time');
  String get blockedTitle => _t('Your account is blocked', 'آپ کا اکاؤنٹ بلاک ہے', 'आपका खाता ब्लॉक है', 'حسابك محظور');
  String get blockedBody => _t('You cannot use PigeonFly with this account.', 'آپ اس اکاؤنٹ سے PigeonFly استعمال نہیں کر سکتے۔', 'आप इस खाते से PigeonFly का उपयोग नहीं कर सकते।', 'لا يمكنك استخدام PigeonFly بهذا الحساب.');
  String get updateTitle => _t('Update PigeonFly', 'PigeonFly اپڈیٹ کریں', 'PigeonFly अपडेट करें', 'حدّث PigeonFly');
  String get updateBody => _t('A new version is ready.', 'نیا ورژن تیار ہے۔', 'नया संस्करण तैयार है।', 'يتوفر إصدار جديد.');
  String get warningTitle => _t('A warning about your account', 'آپ کے اکاؤنٹ کے بارے میں تنبیہ', 'आपके खाते के बारे में चेतावनी', 'تحذير بشأن حسابك');
  String get adminMessageTitle => _t('A message from PigeonFly', 'PigeonFly کی طرف سے پیغام', 'PigeonFly की ओर से संदेश', 'رسالة من PigeonFly');
  String get close => _t('Close', 'بند کریں', 'बंद करें', 'إغلاق');
  String get adLabel => _t('Ad', 'اشتہار', 'विज्ञापन', 'إعلان');
  String get seeMore => _t('See more', 'مزید دیکھیں', 'और देखें', 'اعرف المزيد');
  String get ok => _t('OK', 'ٹھیک ہے', 'ठीक है', 'حسنًا');
  String get updateNow => _t('Update now', 'ابھی اپڈیٹ کریں', 'अभी अपडेट करें', 'حدّث الآن');
  String get later => _t('Later', 'بعد میں', 'बाद में', 'لاحقًا');
  String get iUnderstand => _t('I understand', 'سمجھ آ گئی', 'समझ आ गया', 'فهمت');
  String get errorAccountSuspended => _t('This account is suspended or blocked', 'یہ اکاؤنٹ معطل یا بلاک ہے', 'यह खाता निलंबित या ब्लॉक है', 'هذا الحساب موقوف أو محظور');
  String get errorAccountDeleted => _t('This account was deleted', 'یہ اکاؤنٹ ڈیلیٹ ہو چکا ہے', 'यह खाता हटा दिया गया है', 'تم حذف هذا الحساب');
  String get errorFeatureOff => _t('This is turned off right now. Try again later.', 'یہ فی الحال بند ہے۔ بعد میں کوشش کریں۔', 'यह अभी बंद है। बाद में कोशिश करें।', 'هذه الميزة متوقفة الآن. حاول لاحقًا.');

  static const _monthNames = {
    AppLanguage.english: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
    AppLanguage.urdu: ['جنوری', 'فروری', 'مارچ', 'اپریل', 'مئی', 'جون', 'جولائی', 'اگست', 'ستمبر', 'اکتوبر', 'نومبر', 'دسمبر'],
    AppLanguage.hindi: ['जनवरी', 'फ़रवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', 'जुलाई', 'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर'],
    AppLanguage.arabic: ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'],
  };

  String dayMonth(DateTime d) => '${d.day} ${_monthNames[lang]![d.month - 1]}';

  /// What to show for an API error. The server answers in English, so other
  /// languages go by the message where it says something specific, else by code.
  String serverError(String? code, String message) {
    switch (code) {
      case 'account_suspended':
        return errorAccountSuspended;
      case 'account_deleted':
        return errorAccountDeleted;
      case 'feature_off':
        return errorFeatureOff;
      case 'text_not_allowed':
        return errorTextNotAllowed;
      case 'tournament_ended':
        return errorTournamentEnded;
    }
    if (lang == AppLanguage.english) return message;
    if (message.contains('new participants can no longer be added')) return errorTournamentStartedAdd;
    if (message.contains('participants can no longer be removed')) return errorTournamentStartedRemove;
    if (message == 'Username already taken') return errorUsernameTaken;
    if (message == 'This record has ended and cannot go live again') return errorRecordEnded;
    return switch (code) {
      'not_found' => errorNotFound,
      'forbidden' || 'blocked' => errorNotAllowed,
      'invalid_request' || 'unprocessable' => errorInvalidRequest,
      'unauthenticated' => errorSignInAgain,
      'rate_limited' => errorTooMany,
      _ => errorGeneric,
    };
  }
}
