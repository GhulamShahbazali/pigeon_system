import { SafetyKind } from '@prisma/client';

type Lang = 'en' | 'ur' | 'hi' | 'ar';
type Line = Record<Lang, string>;

const WHY: Record<SafetyKind, Line> = {
  betting: {
    en: 'Betting and gambling are not allowed on PigeonFly.',
    ur: 'پجن فلائی پر سٹہ اور جوا منع ہے۔',
    hi: 'PigeonFly पर सट्टा और जुआ मना है।',
    ar: 'المراهنات والقمار ممنوعة على PigeonFly.',
  },
  abuse: {
    en: 'Threats and bad language are not allowed on PigeonFly.',
    ur: 'پجن فلائی پر دھمکی اور گالی گلوچ منع ہے۔',
    hi: 'PigeonFly पर धमकी और गाली मना है।',
    ar: 'التهديد والألفاظ السيئة ممنوعة على PigeonFly.',
  },
  illegal: {
    en: 'Selling drugs or weapons is not allowed on PigeonFly.',
    ur: 'پجن فلائی پر منشیات یا اسلحہ بیچنا منع ہے۔',
    hi: 'PigeonFly पर नशीले पदार्थ या हथियार बेचना मना है।',
    ar: 'بيع المخدرات أو الأسلحة ممنوع على PigeonFly.',
  },
  word: {
    en: 'Something you wrote is not allowed on PigeonFly.',
    ur: 'آپ کی لکھی ہوئی کوئی بات پجن فلائی پر منع ہے۔',
    hi: 'आपकी लिखी कोई बात PigeonFly पर मना है।',
    ar: 'شيء مما كتبته غير مسموح به على PigeonFly.',
  },
  result: {
    en: 'A landing time in your tournament was changed or written late. Write each landing when it happens.',
    ur: 'آپ کے ٹورنامنٹ میں لینڈنگ کا وقت بدلا گیا یا دیر سے لکھا گیا۔ ہر لینڈنگ اسی وقت لکھیں۔',
    hi: 'आपके टूर्नामेंट में लैंडिंग का समय बदला गया या देर से लिखा गया। हर लैंडिंग उसी समय लिखें।',
    ar: 'تم تغيير وقت هبوط في بطولتك أو كُتب متأخرًا. سجّل كل هبوط وقت حدوثه.',
  },
  devices: {
    en: 'Too many accounts are used on one phone.',
    ur: 'ایک فون پر بہت زیادہ اکاؤنٹ استعمال ہو رہے ہیں۔',
    hi: 'एक फ़ोन पर बहुत ज़्यादा खाते इस्तेमाल हो रहे हैं।',
    ar: 'يُستخدم عدد كبير من الحسابات على هاتف واحد.',
  },
  flood: {
    en: 'You sent too much in a short time.',
    ur: 'آپ نے تھوڑی دیر میں بہت زیادہ بھیجا۔',
    hi: 'आपने कम समय में बहुत ज़्यादा भेजा।',
    ar: 'أرسلت الكثير خلال وقت قصير.',
  },
};

const NEXT: Line = {
  en: 'If it happens again, your account can be suspended or blocked.',
  ur: 'دوبارہ ہونے پر آپ کا اکاؤنٹ معطل یا بلاک ہو سکتا ہے۔',
  hi: 'दोबारा होने पर आपका खाता निलंबित या ब्लॉक हो सकता है।',
  ar: 'إذا تكرر ذلك فقد يتم إيقاف حسابك أو حظره.',
};

/** What the person reads, in their own language. */
export function safetyText(kind: SafetyKind, language: string | null | undefined, warning: boolean): string {
  const l: Lang = language === 'ur' || language === 'hi' || language === 'ar' ? language : 'en';
  return warning ? `${WHY[kind][l]} ${NEXT[l]}` : WHY[kind][l];
}
