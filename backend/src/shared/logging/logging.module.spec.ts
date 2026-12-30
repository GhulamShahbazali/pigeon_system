import { requestLine } from './logging.module';

describe('requestLine', () => {
  it('says what was asked, the answer, why it failed and for whom', () => {
    const req = { method: 'POST', url: '/', originalUrl: '/v1/posts', failure: 'forbidden: Empty post', user: { id: 'u1' } };
    expect(requestLine(req as any, { statusCode: 403 } as any)).toBe(
      'POST /v1/posts → 403 · forbidden: Empty post · user u1',
    );
  });

  it('stays short when all went well', () => {
    expect(requestLine({ method: 'GET', url: '/v1/posts' } as any, { statusCode: 200 } as any)).toBe('GET /v1/posts → 200');
  });
});
