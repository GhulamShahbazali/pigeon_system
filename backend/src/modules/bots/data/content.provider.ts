import { Injectable } from '@nestjs/common';
import { BotPost, BotRecord, BotTournament, IContentProvider } from '../domain/content-provider.port';
import { allPhotos, coverPhoto, medicinePhoto, PHOTO_COUNT, pigeonPhoto, RACING_SHARE } from './pigeon-photos';

const PIGEON_NAMES = [
  'Shaheen', 'Sheru', 'Chotu', 'Badal', 'Toofan', 'Raja', 'Noori', 'Heera', 'Billa', 'Kala',
  'Teetar', 'Baaz', 'Shahbaz', 'Gulab', 'Moti', 'Tara', 'Bijli', 'Sultan', 'Rani', 'Chand',
  'Teddy', 'Golden', 'Kamagar', 'Laal Pari', 'Sikandar', 'Jugnu', 'Neelam', 'Zorawar', 'Sabz', 'Pathani',
];

const rand = <T>(a: T[]): T => a[Math.floor(Math.random() * a.length)];

/** Medicine/health captions lead with a pill/health emoji or name a med. */
const isMedicineCaption = (c: string): boolean =>
  /💊|🧪|🧄|🌿|Ronidazole|Ivermectin|Levamisole|Tylosin|Doxycycline|Amprolium|Metronidazole|دوا|العلاج/i.test(c);

// Multilingual pigeon posts — each has its own topic/"title" lead so no two read
// the same. English, Urdu (script + roman) and Arabic. Topics are strictly pigeon:
// medicine (named meds), feed, health, racing, breeding, desi/high-flyer/low-flyer.
// Every entry is unique; pickPost() also avoids repeating the last several captions.
const CAPTIONS = [
  // ── Medicine / health (named meds — believable kabootar baazi guidance) ──
  '💊 Canker (zakham) se bachao: har 3 hafte Ronidazole ka course zaroori hai. Ignore mat karo.',
  '💊 Worms ke liye mahine mein ek baar Ivermectin ya Levamisole — andar ka parasite speed kha jata hai.',
  '💊 Respiratory infection? Tylosin + Doxycycline ka 5-din course, phir probiotic se gut recover karao.',
  '💊 Coccidiosis ke liye ESB3 / Amprolium — garmi mein paani zyada ganda hota hai, ehtiyat lazmi.',
  '💊 Race week pe electrolytes + glucose paani mein. Dehydration sab se bara dushman hai.',
  '💊 Paika / canker ki pehchan: moun mein zard dana. Foran Metronidazole do, dusron se alag rakho.',
  '🧪 Multivitamin + B-complex hafte mein 2 din — feather aur stamina dono behtar.',
  '🧄 Qudrati nuskha: lehsun (garlic) + sfesh (apple cider vinegar) paani mein, immunity ka kaam karta hai.',
  '🌿 Oregano oil aur probiotic — antibiotic ke baad gut flora wapas, bina inke birds susti dikhate hain.',
  'Pigeon health tip: calcium + grit box hamesha loft mein rakho. Haddi aur egg-shell mazboot.',
  'Health first — بیمار کبوتر کو فوراً الگ کریں، باقی ریوڑ کو کینکر اور کرم کی دوائی دیں۔',
  'دواؤں کا شیڈول: ہر مہینے کرم کش، ہر 3 ہفتے کینکر، ریس سے پہلے ملٹی وٹامن اور الیکٹرولائٹس۔',
  'الوقاية خير من العلاج: جرعة ديدان شهرية، وعلاج الكنكر كل ثلاثة أسابيع، وفيتامينات قبل السباق.',
  // ── Feed / loft ──
  '🌾 Race mix: 40% barley, jo, maash, bajra + thora oil seed. Energy slow-release milti hai.',
  '🌾 Moulting season mein protein barhao — sunflower aur high-protein pellets, naye par jaldi aate hain.',
  'Loft saaf, hawadar aur sukha — 70% bimariyan sirf gandi loft se aati hain. Roz safai.',
  'لوفٹ کی صفائی مکمل، خوراک سیٹ — ریس ویک کا ڈسپلن شروع 💪',
  'العلف المتوازن سر البطولة: شعير، ذرة، وبذور زيتية مع حصى ومعادن.',
  // ── Racing / toss ──
  '🕊️ Subah ki toss zabardast rahi — poora kit sharp aur tight udta raha.',
  '🏁 400km race is weekend. Birds basket mein, dua mein yaad rakhna 🤲',
  '🏆 Aaj Chotu sab se pehle wapas aaya, MashaAllah — 1180 mpm ki speed!',
  'تیز ہوا کے خلاف آج زبردست واپسی، ٹیم پر فخر ہے 🕊️',
  'سباق ٤٠٠ كم نهاية الأسبوع، بالتوفيق للجميع 🏁',
  // ── Breeding / bloodline ──
  '🥚 Breeding jori of the year set ho gayi — bloodline hi asal daulat hai.',
  'Janglor x Teddy cross ke squeakers — ummeed hai is season ke champion yahi hon.',
  'نئی نسل تیار ہو رہی ہے ماشاءاللہ، والدین کی لائن شاندار ہے۔',
  // ── Desi pigeons (kabootar baazi — teeli, golden, madras) ──
  '🇵🇰 Desi kabootar ka apna maza hai — teeli, golden, madras. Asli shauq wale samajhte hain.',
  'Desi baazi: aaj chhat pe 45 minute ka uraan, poora ghola ek saath — dil khush ho gaya.',
  'دیسی کبوتر بازی کا الگ ہی نشہ ہے — ٹیڈی، گولڈن، لکھے — صبح کی اُڑان لاجواب۔',
  // ── High flyer ──
  '🔝 High flyer kit aaj 3 ghante 20 minute asman pe — buland parwaz, nazar se ojhal!',
  'High flyers ke liye light feed aur sabr — jitna halka pet, utni oonchi aur lambi uraan.',
  'عالي الطيران حلّق أكثر من ٣ ساعات اليوم — قمة اللياقة والتحمل.',
  // ── Low flyer / homer ──
  '⏱️ Low flyer homer ki baat alag — speed aur direction, seedha loft wapas. Racing ki jaan.',
  'Low flyer training: short tosses rozana barhao, bird distance aur homing dono seekhta hai.',
];

const TITLE_PREFIX = ['Valley', 'Royal', 'Falcon', 'Shaheen', 'Desert', 'Coastal', 'National', 'Champions', 'Golden', 'City'];
const TITLE_SUFFIX = ['Cup', 'Open', 'Derby', 'Classic', 'Championship', 'Race', 'Challenge', 'Trophy'];

const PIGEON_COUNTS = [1, 3, 5, 7, 9, 11, 15, 20];

/** City pools per racing country. */
const COUNTRIES: Record<string, { cities: string[]; names: string[] }> = {
  PK: { cities: ['Lahore', 'Karachi', 'Faisalabad', 'Rawalpindi', 'Multan', 'Gujranwala'], names: ['Bilal Raza', 'Kashif Ali', 'Sohail Ahmed', 'Usman Tariq', 'Imran Shah', 'Adnan Butt'] },
  IN: { cities: ['Mumbai', 'Delhi', 'Hyderabad', 'Chennai', 'Kolkata', 'Pune'], names: ['Rohan Mehta', 'Arjun Nair', 'Vikram Rao', 'Imraan Khan', 'Sanjay Patel', 'Deepak Verma'] },
  BD: { cities: ['Dhaka', 'Chittagong', 'Khulna', 'Sylhet', 'Rajshahi'], names: ['Rakib Hasan', 'Tanvir Islam', 'Shakil Ahmed', 'Nahid Rahman', 'Jubayer Alam'] },
  AE: { cities: ['Dubai', 'Abu Dhabi', 'Sharjah', 'Al Ain'], names: ['Khalid Al Mansoori', 'Omar Saeed', 'Rashid Al Nuaimi', 'Yousef Hamdan'] },
  KW: { cities: ['Kuwait City', 'Hawalli', 'Salmiya', 'Jahra'], names: ['Fahad Al Sabah', 'Nasser Al Rashidi', 'Bader Al Otaibi'] },
  SA: { cities: ['Riyadh', 'Jeddah', 'Dammam', 'Mecca'], names: ['Saud Al Qahtani', 'Turki Al Harbi', 'Majed Al Dossari'] },
  UK: { cities: ['London', 'Manchester', 'Birmingham', 'Glasgow', 'Leeds'], names: ['James Carter', 'David Hughes', 'Mohammed Patel', 'Liam Walsh', 'Ryan Scott'] },
  US: { cities: ['New York', 'Chicago', 'Houston', 'Los Angeles', 'Atlanta'], names: ['Mike Anderson', 'Carlos Rivera', 'Tyrone Brooks', 'Kevin Doyle'] },
  AU: { cities: ['Sydney', 'Melbourne', 'Brisbane', 'Perth'], names: ['Jack Thompson', 'Nathan Lee', 'Daniel Cross'] },
};
const COUNTRY_CODES = Object.keys(COUNTRIES);

/** Participants are named after where the race flies; a dozen first names each. */
const PK_NAMES = {
  first: ['Bilal', 'Kashif', 'Sohail', 'Usman', 'Imran', 'Adnan', 'Rizwan', 'Waqas', 'Naveed', 'Shahid', 'Asif', 'Zubair', 'Haji Aslam', 'Ustad Rafiq'],
  last: ['Raza', 'Ali', 'Ahmed', 'Tariq', 'Shah', 'Butt', 'Malik', 'Chaudhry', 'Khan', 'Mughal', 'Bhatti', 'Awan'],
};
const GULF_NAMES = {
  first: ['Khalid', 'Omar', 'Rashid', 'Yousef', 'Fahad', 'Nasser', 'Bader', 'Saud', 'Turki', 'Majed', 'Hamad', 'Salem', 'Abdullah'],
  last: ['Al Mansoori', 'Al Nuaimi', 'Al Sabah', 'Al Rashidi', 'Al Otaibi', 'Al Qahtani', 'Al Harbi', 'Al Dossari', 'Al Mutairi', 'Al Ketbi'],
};
const WEST_NAMES = {
  first: ['James', 'David', 'Liam', 'Ryan', 'Mike', 'Carlos', 'Kevin', 'Jack', 'Nathan', 'Daniel', 'Mohammed', 'Steve', 'Paul'],
  last: ['Carter', 'Hughes', 'Walsh', 'Scott', 'Anderson', 'Rivera', 'Brooks', 'Doyle', 'Thompson', 'Lee', 'Cross', 'Patel'],
};
const NAME_POOLS: Record<string, { first: string[]; last: string[] }> = {
  PK: PK_NAMES,
  IN: {
    first: ['Rohan', 'Arjun', 'Vikram', 'Imraan', 'Sanjay', 'Deepak', 'Suresh', 'Farhan', 'Rajesh', 'Amit', 'Karthik', 'Salman', 'Manoj'],
    last: ['Mehta', 'Nair', 'Rao', 'Khan', 'Patel', 'Verma', 'Sharma', 'Reddy', 'Qureshi', 'Singh', 'Das', 'Iyer'],
  },
  BD: {
    first: ['Rakib', 'Tanvir', 'Shakil', 'Nahid', 'Jubayer', 'Mahmud', 'Arif', 'Sabbir', 'Habib', 'Rafiq', 'Kamrul', 'Shamim', 'Delwar'],
    last: ['Hasan', 'Islam', 'Ahmed', 'Rahman', 'Alam', 'Hossain', 'Chowdhury', 'Sarkar', 'Miah', 'Uddin'],
  },
  AE: GULF_NAMES,
  KW: GULF_NAMES,
  SA: GULF_NAMES,
  UK: WEST_NAMES,
  US: WEST_NAMES,
  AU: WEST_NAMES,
};

@Injectable()
export class ContentProvider implements IContentProvider {
  /** Last few captions handed out, so the feed never shows the same text twice in a row. */
  private readonly recentCaptions: string[] = [];

  pickPost(): BotPost {
    // Pick a caption that isn't one of the last few used (avoids the "same post
    // twice" problem). Falls back after a few tries if the pool is tiny.
    let caption = rand(CAPTIONS);
    for (let i = 0; i < 6 && this.recentCaptions.includes(caption); i++) caption = rand(CAPTIONS);
    this.recentCaptions.push(caption);
    if (this.recentCaptions.length > Math.min(12, CAPTIONS.length - 1)) this.recentCaptions.shift();

    // ~70% of posts carry a photo, ~30% are text-only — mirrors a real feed and
    // reads better than every single post having an image.
    const withImage = Math.random() < 0.7;
    return { caption, imageUrl: withImage ? (isMedicineCaption(caption) ? medicinePhoto() : pigeonPhoto()) : null };
  }

  pickTournament(): BotTournament {
    const cc = rand(COUNTRY_CODES);
    const c = COUNTRIES[cc];
    const city = rand(c.cities);
    const title = `${rand(TITLE_PREFIX)} ${rand(TITLE_SUFFIX)} ${new Date().getFullYear()}`;
    const pigeonCount = rand(PIGEON_COUNTS);
    // Mostly every_day; sometimes alternate_days — like real clubs.
    const scheduleType: 'every_day' | 'alternate_days' = Math.random() < 0.75 ? 'every_day' : 'alternate_days';
    const numDays = rand([1, 3, 5, 7]);
    return {
      title,
      pigeonCount,
      scheduleType,
      city,
      countryCode: cc,
      coverUrl: coverPhoto(),
      flyTime: rand(['05:30', '06:00', '06:30', '07:00']),
      endTime: rand(['17:00', '18:00', '18:30', '19:00']),
      numDays,
    };
  }

  pickRecord(): BotRecord {
    const totalPigeons = rand([3, 5, 7, 9, 11]);
    return {
      flyTime: rand(['05:30', '06:00', '06:30', '07:00']),
      totalPigeons,
      pigeonNames: this.pigeonNames(totalPigeons),
    };
  }

  namePool(text: string) {
    const code = COUNTRY_CODES.find((cc) => COUNTRIES[cc].cities.some((city) => text.includes(city)));
    return NAME_POOLS[code ?? 'PK'];
  }

  pigeonNames(n: number): string[] {
    return [...PIGEON_NAMES].sort(() => Math.random() - 0.5).slice(0, Math.min(n, PIGEON_NAMES.length));
  }

  pools() {
    return {
      captions: CAPTIONS.length,
      postImages: PHOTO_COUNT,
      tournamentTitles: TITLE_PREFIX.length * TITLE_SUFFIX.length,
      cities: Object.values(COUNTRIES).reduce((n, c) => n + c.cities.length, 0),
      countries: COUNTRY_CODES,
      pigeonCounts: PIGEON_COUNTS,
      photos: allPhotos(),
      racingShare: RACING_SHARE,
      captionList: CAPTIONS,
    };
  }
}

/** Country/city/name pools shared with the roster seed script. */
export const BOT_COUNTRIES = COUNTRIES;
export const BOT_COUNTRY_CODES = COUNTRY_CODES;
