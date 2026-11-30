import { Matrix4, Quaternion, Vector3 } from 'three';

/**
 * The ship's place and turn this frame, written by the ship's camera rig and read by the
 * cabin, the sky, the bodies and the lo-fi pass. Plain mutable objects (never React state), as
 * spec section 4 asks for per-frame data.
 */
export const shipShared = {
  /** True while the cabin is drawn (always on this site; the island shares nothing live). */
  on: true,
  /** The cabin's floor middle, world metres. */
  at: new Vector3(),
  /** The cabin's turn in the world: its compass heading times the visitor's turn of the ship. */
  turn: new Quaternion(),
  /** World to room metres (the inverse of the cabin's matrix), for the cabin's shader. */
  toRoom: new Matrix4(),
};
