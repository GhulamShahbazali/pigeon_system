import { buildDialogs, compareVersions, OpenNotice, StatusInput } from './app-status';

const input = (over: Partial<StatusInput> = {}): StatusInput => ({
  maintenance: { on: false, message: null },
  suspension: null,
  version: '1.1.0',
  rules: { latest: '1.2.0', min: '1.1.0', storeUrl: 'https://store', suggest: false, force: false, message: 'New' },
  notices: [],
  ...over,
});
const notice = (kind: OpenNotice['kind'], over: Partial<OpenNotice> = {}): OpenNotice => ({
  id: kind,
  kind,
  title: null,
  body: `${kind} text`,
  strict: false,
  ...over,
});
const types = (i: StatusInput) => buildDialogs(i).map((d) => `${d.type}${d.dismissible ? '' : '!'}`);

describe('compareVersions', () => {
  it.each([
    ['1.0.9', '1.0.10', -1],
    ['1.0', '1.0.0', 0],
    ['2.0.0', '1.9.9', 1],
    ['1.0.7+9', '1.0.7', 0],
  ])('%s against %s', (a, b, want) => expect(compareVersions(a, b)).toBe(want));
  it.each([[null, '1.0.0'], ['abc', '1.0.0'], ['1.0.0', ''], ['1..0', '1.0.0']])(
    'cannot compare %s with %s',
    (a, b) => expect(compareVersions(a, b)).toBeNull(),
  );
});

describe('buildDialogs', () => {
  it('shows nothing to an ordinary person', () => expect(types(input())).toEqual([]));

  it('maintenance comes before everything, suspension before the rest', () => {
    const suspension = { title: null, message: null, until: null };
    const all = input({ suspension, notices: [notice('warning')] });
    expect(types({ ...all, maintenance: { on: true, message: null } })).toEqual(['maintenance!']);
    expect(types(all)).toEqual(['blocked!']);
  });

  it('a suspension with an end says when', () => {
    const until = new Date('2027-01-06T10:00:00Z');
    const [d] = buildDialogs(input({ suspension: { title: 'T', message: 'M', until } }));
    expect(d).toMatchObject({ type: 'suspended', title: 'T', message: 'M', until: until.toISOString() });
  });

  it('forces only versions older than the oldest allowed', () => {
    const rules = { ...input().rules, force: true };
    expect(types(input({ rules, version: '1.0.9' }))).toEqual(['update!']);
    expect(types(input({ rules, version: '1.1.0' }))).toEqual([]);
  });

  it('never locks out an app whose version is unknown', () => {
    const rules = { ...input().rules, force: true, suggest: true };
    expect(types(input({ rules, version: null }))).toEqual([]);
    expect(types(input({ rules, version: 'dev' }))).toEqual([]);
  });

  it('shows warnings first, then messages, then an update they can skip', () => {
    const rules = { ...input().rules, suggest: true };
    const notices = [notice('message'), notice('warning')];
    expect(types(input({ rules, notices }))).toEqual(['warning', 'message', 'update']);
  });

  it('an update asked of one person can be strict, and goes away once they have it', () => {
    const notices = [notice('update', { strict: true })];
    expect(types(input({ notices }))).toEqual(['update!']);
    expect(types(input({ notices, version: '1.2.0' }))).toEqual([]);
    expect(buildDialogs(input({ notices }))[0]).toMatchObject({ id: 'update', url: 'https://store' });
  });
});
