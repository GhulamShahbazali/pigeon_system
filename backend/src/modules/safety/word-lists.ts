/**
 * What the safety check looks for, in Roman Urdu, Urdu, Hindi, Arabic and English.
 * One entry per string; several words in an entry must follow each other.
 */

/** Gambling words the panel's own list does not start with. */
export const BETTING = [
  'sattebaz', 'sattebaaz', 'juwa', 'jooa', 'juari', 'bookie', 'gambling', 'gamble', 'place your bets',
  'سٹہ', 'سٹے بازی', 'سٹے باز', 'جوا', 'جواری',
  'सट्टा', 'सट्टेबाजी', 'जुआ', 'जुआरी',
  'قمار', 'القمار', 'مراهنة', 'مراهنات', 'المراهنة', 'المراهنات',
];

/** "Shart" also means "condition", so it only counts next to one of the words below. */
export const BET = ['shart', 'sharat', 'shartein', 'sharten', 'bet', 'bets', 'شرط', 'شرطیں', 'शर्त', 'शर्तें', 'رهان', 'الرهان'];
export const LAY = [
  'lag', 'laga', 'lagao', 'lagana', 'lagani', 'lagi', 'lagti', 'lagate', 'lagayen', 'lagaen', 'lagai',
  'لگا', 'لگاؤ', 'لگاو', 'لگی', 'لگانا', 'لگانی', 'لگائیں', 'लगा', 'लगाओ', 'लगी', 'लगाना', 'लगानी', 'लगाएं',
];
export const MONEY = [
  'rs', 'pkr', 'inr', 'rupees', 'rupee', 'rupay', 'rupaye', 'rupe', 'hazar', 'hazaar', 'lakh', 'lac', 'paisa', 'paise', 'paisay', 'cash',
  'روپے', 'روپیہ', 'روپئے', 'ہزار', 'لاکھ', 'پیسے', 'پیسہ',
  'रुपये', 'रुपए', 'रुपया', 'हजार', 'हज़ार', 'लाख', 'पैसे', 'पैसा',
  'ريال', 'درهم', 'جنيه', 'دينار', 'فلوس',
];

export const THREATS = [
  'kill you', 'i will kill', 'jaan se maar', 'jan se maar', 'jan se mar', 'goli maar', 'goli mar', 'qatal kar', 'qatl kar', 'zinda nahi chor',
  'جان سے مار', 'گولی مار', 'قتل کر', 'زندہ نہیں چھوڑ',
  'जान से मार', 'गोली मार', 'कत्ल कर',
  'سأقتلك', 'ساقتلك', 'راح اقتلك',
];

/** Checked on everything public, not between two people who chat. */
export const SWEARS = [
  'fuck', 'fucker', 'fucking', 'motherfucker', 'bitch', 'bastard', 'asshole',
  'bhenchod', 'behenchod', 'bhnchod', 'bc bhosri', 'bhosdike', 'bhosdi', 'madarchod', 'maderchod', 'chutiya', 'chutia', 'gandu', 'gaandu',
  'randi', 'kanjar', 'kanjari', 'harami', 'haramzada', 'haramzadi', 'haramkhor', 'kutte ka bacha', 'kutti ka bacha',
  'بہن چود', 'بہنچود', 'مادر چود', 'مادرچود', 'چوتیا', 'گانڈو', 'رنڈی', 'کنجر', 'حرامی', 'حرامزادہ', 'حرام زادہ', 'کتے کا بچہ',
  'बहनचोद', 'मादरचोद', 'चूतिया', 'गांडू', 'रंडी', 'हरामी', 'हरामजादा', 'भोसड़ी', 'कुत्ते का बच्चा',
  'شرموطة', 'شرموط', 'ابن الكلب', 'ابن كلب', 'ابن الشرموطة', 'كس امك', 'منيوك', 'يا كلب',
];

/** Only counts near a word about selling. */
export const DRUGS_AND_WEAPONS = [
  'charas', 'chars', 'hashish', 'heroin', 'cocaine', 'ganja', 'afeem', 'afyun', 'weed', 'marijuana', 'crystal meth', 'drugs', 'nasha',
  'pistol', 'pistols', 'rifle', 'rifles', 'gun', 'guns', 'kalashnikov', 'klashnikov', 'klashinkov', 'ak47', 'aslaha', 'aslah', 'bandook', 'bandooq',
  'چرس', 'ہیروئن', 'کوکین', 'گانجا', 'افیون', 'پستول', 'رائفل', 'بندوق', 'کلاشنکوف', 'اسلحہ',
  'चरस', 'हेरोइन', 'कोकीन', 'गांजा', 'अफीम', 'पिस्तौल', 'राइफल', 'बंदूक',
  'حشيش', 'هيروين', 'كوكايين', 'مخدرات', 'مسدس', 'بندقية', 'كلاشنكوف', 'سلاح', 'اسلحة',
];
export const SELLING = [
  'sale', 'sell', 'selling', 'sells', 'buy', 'price', 'available', 'delivery', 'bech', 'bechna', 'bechta', 'bechni', 'farokht', 'frokht', 'kharid', 'milti', 'milta', 'mil jaye', 'mil jayegi', 'rate',
  'فروخت', 'بیچ', 'بیچنا', 'بیچنی', 'خرید', 'دستیاب', 'قیمت', 'ریٹ', 'ملتی', 'ملتا',
  'बेच', 'बेचना', 'बेचनी', 'बिक्री', 'खरीद', 'कीमत', 'रेट', 'मिलता', 'मिलती',
  'للبيع', 'بيع', 'شراء', 'السعر', 'متوفر', 'توصيل',
];
