import type { SkyFeedUrls } from '@origen/sky';

/** A pair of numbers, [min, max]. */
export type Range = readonly [number, number];
/** A colour as `#rrggbb`. */
export type Color = string;

/** A wall of the ship's room, named as seen from its middle facing the first view. */
export type ShipWall = 'front' | 'back' | 'left' | 'right';

/** An opening in a wall: a window onto space, or the portal back to the island. */
export interface ShipHole {
  id: string;
  wall: ShipWall;
  kind: 'window' | 'portal';
  /** From and to along the wall, metres: x on the front and back walls, z on the side ones. */
  along: [number, number];
  /** From and to above the floor, metres. */
  y: [number, number];
}

/** How one kind of surface in the ship looks (until marcos's Gemini pictures, a flat colour). */
export interface ShipMaterial {
  color: Color;
  /** Drawn in the shader: a glowing screen. */
  pattern?: 'screen';
  /** One of `textures` (marcos's Gemini tiles) laid over it in room metres. */
  texture?: string;
  /** How much it shines by itself (neon, screens), 0 for none. */
  glow?: number;
  /** Whether it gets an ink outline (default yes). */
  ink?: boolean;
}

/** A light inside the cabin (room metres). */
export interface ShipLight {
  id: string;
  at: [number, number, number];
  color: Color;
  power: number;
  reach_m: number;
  /** Neon flickers softly unless this is false. */
  flicker?: boolean;
}

/** A box of furniture: its two opposite corners in room metres. */
export interface ShipBlock {
  id: string;
  material: string;
  from: [number, number, number];
  to: [number, number, number];
  /** Turned about the vertical by this many radians, round `pivot` (default its own middle). */
  rot_y?: number;
  pivot?: [number, number, number];
  /** A shelf: books stand on it. */
  books?: boolean;
  /** A picture from `fronts` on one of its faces (the one turned to the room). */
  front?: { sprite: string; face: '+x' | '-x' | '+z' | '-z' };
}

/** A tiled picture: `paint` shows it as it is, `tint` keeps its detail in the material's colour. */
export interface ShipTexture {
  file: string;
  tile_m: [number, number];
  mode: 'paint' | 'tint';
}

/** The ship behind the portal (world/ship.json, marcos 2026-11-30). */
export interface ShipData {
  version: number;
  note?: string;
  place: {
    /** The compass point the first view looks to; the island lies that way. */
    front: 'N' | 'E' | 'S' | 'W';
    /** How far from the island's middle, in island radii. */
    distance_r: number;
    /** The cabin's floor height over the island's middle, metres. */
    height_m: number;
  };
  room: {
    size_m: [number, number, number];
    wall_m: number;
    eye_m: number;
    holes: ShipHole[];
    frame_m: number;
  };
  look: {
    /** Narrowest, opening and widest field of view, degrees. */
    fov_deg: [number, number, number];
    start_pitch_rad: number;
    /** How far the head tilts up or down, radians. */
    pitch_rad: number;
    drag_rad_px: number;
    ship_drag_rad_px: number;
    /** How far the ship's nose tilts up or down, radians; it never rolls. */
    ship_tilt_rad: number;
    /** Seconds a quarter turn with the arrows takes to settle. */
    turn_s: number;
  };
  /** The lo-fi look inside the ship (scene/ship/LofiPass.tsx). */
  lofi: {
    /** The scene is drawn at this share of the screen's resolution and laid over it softly. */
    scale: number;
    /** How far each colour moves to the nearest of the palette (0 none, 1 all the way). */
    palette_mix: number;
    /** The glow round bright things: strength, reach in pixels and what counts as bright. */
    glow: number;
    glow_px: number;
    glow_threshold: number;
    /** The colour the blacks are lifted towards, and how much. */
    shadow: Color;
    lift: number;
    grain: number;
    vignette: number;
    ink: Color;
    /** Depth jump, as a share of the distance, that draws an ink line, and how dark it is. */
    ink_depth: number;
    ink_strength: number;
    palette: Color[];
  };
  space: { deep: Color; mid: Color; nebula: [Color, Color, Color]; nebula_k: number };
  light: { ambient: Color; ambient_k: number; bands: number; flicker: number };
  textures: Record<string, ShipTexture>;
  /** The furniture fronts in one picture, each by its box as shares (left, top, right, bottom). */
  fronts: { file: string; boxes: Record<string, [number, number, number, number]> };
  /** The windows' painted frame, and its glass's box in it as shares. */
  window_frame: { file: string; glass: [number, number, number, number] };
  /** The portal's own swirl in the cabin. */
  swirl: string;
  /**
   * Flat pictures standing on the floor, turned to the middle of the room where the camera
   * always is (the desk chair, seen from behind). `shade` darkens them to the room's light.
   */
  props: {
    id: string;
    file: string;
    at: [number, number, number];
    size_m: [number, number];
    shade: number;
    /** Which way it faces, flat to a wall or the desk; turned to the room's middle if absent. */
    facing?: '+x' | '-x' | '+z' | '-z';
  }[];
  materials: Record<string, ShipMaterial>;
  lights: ShipLight[];
  blocks: ShipBlock[];
}

/** The site around the ship (data/site.json): where it is, what it reads, where its portal goes. */
export interface SiteData {
  version: number;
  note?: string;
  /** Seeds the cabin's small random details (the same seed the island uses: same books). */
  seed: number;
  /** Where the sky is seen from: Unquillo, like the island the ship floats by. */
  location: { lat: number; lon: number; elevation_m: number };
  time_zone: string;
  /** Where origen's sky is read from and how often (the dev server copies it, see vite.config). */
  sky: {
    base_url: string;
    hours: number;
    step_min: number;
    every_minutes: number;
    browser_poll_minutes: number;
    files: SkyFeedUrls;
  };
  /**
   * The island seen through the big window: a still picture rendered by unquillo.ar
   * (scripts/island-picture.mjs) from the ship's eye, with the same eye, target and field of view.
   */
  island: {
    radius_m: number;
    picture: string;
    eye: [number, number, number];
    target: [number, number, number];
    fov_deg: number;
  };
  /** The portal home: the island at unquillo.ar, and its swirl's bright heart. */
  portal: { leads_to: string; bright: Color };
}

/** Everything the site reads. */
export interface ShipSite {
  site: SiteData;
  ship: ShipData;
}
