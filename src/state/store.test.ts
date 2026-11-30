import { describe, expect, it } from 'vitest';
import { useUi } from './store';

describe('the ship state', () => {
  it('leaves through the portal once at a time, and opens again on arriving', () => {
    useUi.getState().selectBody('moon');
    useUi.getState().crossPortal();
    expect(useUi.getState().warp).toBe('out');
    expect(useUi.getState().selectedBodyId).toBeNull();
    useUi.getState().crossPortal();
    expect(useUi.getState().warp).toBe('out');
    useUi.getState().endWarp();
    useUi.getState().arrive();
    useUi.getState().crossPortal();
    expect(useUi.getState().warp).toBe('in');
    useUi.getState().endWarp();
    expect(useUi.getState().warp).toBeNull();
  });

  it('asks the ship for its first heading on every press', () => {
    const n = useUi.getState().shipCommand?.n ?? 0;
    useUi.getState().commandShip('heading');
    useUi.getState().commandShip('heading');
    expect(useUi.getState().shipCommand).toEqual({ kind: 'heading', n: n + 2 });
  });
});
