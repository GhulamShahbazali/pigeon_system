/**
 * The bots' photos. Each was looked at and shows the right kind of pigeon, with
 * the head still in view at the size it is used.
 *
 * Desi (high-flyer) kabootar are the app's main breed, so they fill the feed;
 * racing homers are the exception.
 */

/** Share of pigeon photos that show a racing homer; the rest are desi. */
export const RACING_SHARE = 0.05;

const unsplash = (id: string) => (w: number, h: number) =>
  `https://images.unsplash.com/photo-${id}?auto=format&fit=crop&w=${w}&h=${h}&q=70`;
const pexels = (id: number) => (w: number, h: number) =>
  `https://images.pexels.com/photos/${id}/pexels-photo-${id}.jpeg?auto=compress&cs=tinysrgb&fit=crop&w=${w}&h=${h}`;
const fixed = (url: string) => () => url;

type Photo = (w: number, h: number) => string;
const COMMONS = 'https://upload.wikimedia.org/wikipedia/commons';

/** Desi photos that also work as a wide tournament cover. */
const DESI_WIDE: Photo[] = [
  ...[
    '1670005814536-3f833582ffa5', '1633933529415-c10c8b633f79', '1670005794023-ca29228fe650',
    '1757063732516-073acb8bec7d', '1603525751467-4dfa4dc89c69', '1702712667150-d3a79cfab38d',
  ].map(unsplash),
  ...[15247003, 13214133, 13232715, 29911933, 11454172, 35420548, 34716291, 30920918].map(pexels),
  // These need a credit: see mobile/lib/core/photo_credits.dart when changing them.
  fixed(`${COMMONS}/f/fc/Teddy_pigeon.png`),
  fixed(`${COMMONS}/thumb/5/5a/Kabootare_assile_tehran.JPG/1280px-Kabootare_assile_tehran.JPG`),
  fixed('https://live.staticflickr.com/8502/29021057793_e3358403e1_b.jpg'), // lofts at Bhati Gate, Lahore
];

/** Desi photos for posts only: a wide crop would cut the pigeon. */
const DESI_TALL: Photo[] = [
  ...['1640793202113-93eb9a57915c', '1795910319020-124c2781f2b7'].map(unsplash),
  ...[39460528, 9408071].map(pexels),
  fixed(`${COMMONS}/d/df/Motyion_Waley_Sialkoti_Pigeons.jpg`), // credited, as above
  fixed(`${COMMONS}/thumb/a/aa/Tippler_Pigeon.jpg/1280px-Tippler_Pigeon.jpg`), // credited, as above
  fixed('https://live.staticflickr.com/4276/34836486231_63f0fbff6a_b.jpg'), // public domain
];

export const RACING_PHOTO_IDS = [
  '1534695941753-73cf13435eb4', '1641144355850-e7991d050bdc', '1513099335611-0fd3bca7131c',
  '1592964377969-dc564e4c1599', '1514446194108-aa408d4d61d9', '1742659722918-e925e7877725',
  '1723302641915-ad18f40f2203', '1611172444539-823c575d298e', '1518157770830-df40b281672e',
  '1540382658444-5f53c7f12ac3', '1679243984878-b836be465a37', '1607417190565-630353c3d223',
  '1554226114-04bd78f87c24', '1697989120456-5fb3b24749fb', '1692652966645-d05118429bbd',
];

/** Pills and medicine, for medicine posts. */
const MEDICINE_PHOTO_IDS = [
  '1584308666744-24d5c474f2ae', '1587854692152-cbe660dbde88', '1550572017-edd951aa8f7f',
  '1631549916768-4119b2e514cd', '1471864190281-a93a3070b6de', '1583947215259-38e31be8751f',
];

const DESI = [...DESI_WIDE, ...DESI_TALL];
const RACING = RACING_PHOTO_IDS.map(unsplash);
const MEDICINE = MEDICINE_PHOTO_IDS.map(unsplash);

export const PHOTO_COUNT = DESI.length + RACING.length + MEDICINE.length;

/** The last few handed out, so a photo doesn't come round again at once. */
const recent: Photo[] = [];

function pick(desi: Photo[]): Photo {
  const pool = (Math.random() < RACING_SHARE ? RACING : desi).filter((p) => !recent.includes(p));
  const photo = pool[Math.floor(Math.random() * pool.length)];
  recent.push(photo);
  if (recent.length > 10) recent.shift();
  return photo;
}

export const pigeonPhoto = (): string => pick(DESI)(800, 600);
export const coverPhoto = (): string => pick(DESI_WIDE)(1200, 600);
export const medicinePhoto = (): string => MEDICINE[Math.floor(Math.random() * MEDICINE.length)](800, 600);

/** Every photo, small, for the panel. */
export const allPhotos = () => {
  const small = (list: Photo[]) => list.map((photo) => photo(320, 240));
  return { desi: small(DESI), racing: small(RACING), medicine: small(MEDICINE) };
};
