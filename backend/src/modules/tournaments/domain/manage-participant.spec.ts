import { DeleteTournamentUseCase, ManageParticipantUseCase } from './write.use-cases';

const DAY = 24 * 3600 * 1000;

function setup(startDate: Date) {
  const repo = {
    findSummary: jest.fn(async () => ({ id: 't1', organizerId: 'owner', startDate })),
    softDelete: jest.fn(async () => undefined),
    updateParticipant: jest.fn(async (_t: string, id: string) => id === 'p1'),
    removeParticipant: jest.fn(async (_t: string, id: string) => id === 'p1'),
    standings: jest.fn(async () => []),
  };
  const cache = { set: jest.fn(async () => undefined) };
  const emit = { toRoom: jest.fn() };
  return {
    repo,
    emit,
    manage: new ManageParticipantUseCase(repo as any, cache as any, emit as any),
    del: new DeleteTournamentUseCase(repo as any),
  };
}

describe('ManageParticipantUseCase', () => {
  it('lets only the organizer edit or remove', async () => {
    const { manage, repo } = setup(new Date(Date.now() + 3 * DAY));
    expect((await manage.update('stranger', 't1', 'p1', { name: 'x' })).ok).toBe(false);
    expect((await manage.remove('stranger', 't1', 'p1')).ok).toBe(false);
    expect(repo.updateParticipant).not.toHaveBeenCalled();
    expect(repo.removeParticipant).not.toHaveBeenCalled();
  });

  it('removes before the start and tells watchers', async () => {
    const { manage, emit } = setup(new Date(Date.now() + 3 * DAY));
    expect((await manage.remove('owner', 't1', 'p1')).ok).toBe(true);
    expect(emit.toRoom).toHaveBeenCalledTimes(1);
  });

  it('after the start, still edits but no longer removes', async () => {
    const { manage, repo } = setup(new Date(Date.now() - DAY));
    expect((await manage.update('owner', 't1', 'p1', { phone: null })).ok).toBe(true);
    expect((await manage.remove('owner', 't1', 'p1')).ok).toBe(false);
    expect(repo.removeParticipant).not.toHaveBeenCalled();
  });

  it('reports an unknown participant', async () => {
    const { manage } = setup(new Date(Date.now() + 3 * DAY));
    expect((await manage.update('owner', 't1', 'nope', { name: 'x' })).ok).toBe(false);
  });
});

describe('DeleteTournamentUseCase', () => {
  it('lets only the organizer delete', async () => {
    const { del, repo } = setup(new Date());
    expect((await del.execute('stranger', 't1')).ok).toBe(false);
    expect(repo.softDelete).not.toHaveBeenCalled();
    expect((await del.execute('owner', 't1')).ok).toBe(true);
    expect(repo.softDelete).toHaveBeenCalledWith('t1');
  });
});
