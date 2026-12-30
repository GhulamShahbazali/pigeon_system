import { checkText, DEFAULT_WORDS, WordRules } from './word-check';

const on: WordRules = { betting: true, abuse: true, illegal: true, words: DEFAULT_WORDS };
const kind = (s: string, rules = on, isPrivate = false) => checkText(s, rules, isPrivate)?.kind ?? null;

describe('checkText', () => {
  it.each([
    ['Aaj ka satta 5000', 'betting'],
    ['SATTTTA lagao', 'betting'],
    ['s a t t a wala group', 'betting'],
    ['s4tta group join karo', 'betting'],
    ['kabootar par shart lagao', 'betting'],
    ['5000 rupay ki shart', 'betting'],
    ['آج کا سٹہ', 'betting'],
    ['شرط لگاؤ بھائی', 'betting'],
    ['सट्टा बाजार', 'betting'],
    ['موقع مراهنات', 'betting'],
    ['tujhe jaan se maar dunga', 'abuse'],
    ['میں تمہیں جان سے مار دوں گا', 'abuse'],
    ['teri behen randi', 'abuse'],
    ['كس أمك', 'abuse'],
    ['pistol for sale, whatsapp karo', 'illegal'],
    ['چرس دستیاب ہے', 'illegal'],
    ['سلاح للبيع', 'illegal'],
  ])('catches %s', (text, expected) => expect(kind(text)).toBe(expected));

  it.each([
    'Mera golden teddy 9 ghante ura',
    'Entry ki shart: 7 kabootar, sab ko ring lagi ho hogi likhna zaroori',
    'Pehla inam 50000 rupay, dusra inam 20000 rupay',
    'I bet he comes home first',
    'Is sawal ka jawab do',
    'اس سوال کا جواب دو، کس نے جیتا؟',
    'Kabootar for sale, price 5000',
    'Shot this photo with my new camera gun mount',
    'Judai ka gham',
    '',
    '🕊️🕊️',
  ])('lets %s through', (text) => expect(kind(text)).toBeNull());

  it('lets swearing through between two people, but not a threat', () => {
    expect(kind('harami kahin ka', on, true)).toBeNull();
    expect(kind('goli maar dunga', on, true)).toBe('abuse');
  });

  it('follows the switches and the list of the panel', () => {
    const off: WordRules = { betting: false, abuse: false, illegal: false, words: [] };
    expect(kind('satta lagao, pistol for sale', off)).toBeNull();
    expect(checkText('Aao 1xbet par', { ...off, words: ['1xbet'] })).toEqual({ kind: 'word', match: '1xbet' });
  });
});
