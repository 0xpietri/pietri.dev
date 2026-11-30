import { create } from 'zustand';
import type { BodyId, SkyFile, StarsFile } from '@origen/sky';
import { DEFAULT_LANG } from '../i18n/lang';

/** The view buttons and keys: home and zoom. */
export type CameraCommand = 'home' | 'in' | 'out' | 'map';

/** How close the camera is, as shares of the opening zoom (1 is the opening view). */
export interface ZoomGauge {
  at: number;
  min: number;
  max: number;
}

/**
 * A crossing through the portal: `out` while the screen closes before the page leaves for the
 * island at unquillo.ar, `in` while it opens again on arriving from it.
 */
export type Warp = 'out' | 'in';

/** Interface state that changes rarely. Nothing here is updated per frame. */
export interface UiState {
  /** The sky body whose card is open, or null. */
  selectedBodyId: BodyId | null;
  /** origen's sky and stars as the server copied them (null until read, or when missing). */
  sky: SkyFile | null;
  stars: StarsFile | null;
  /** The visitor's sliders (null: the look's default). */
  bodyScale: number | null;
  starSize: number | null;
  starGlow: number | null;
  /** The view buttons: bumped on every press. */
  cameraCommand: { kind: CameraCommand; n: number } | null;
  /** The ship's own buttons: back to the first heading. Bumped on every press. */
  shipCommand: { kind: 'heading'; n: number } | null;
  zoom: ZoomGauge;
  lang: string;
  /** A crossing through the portal under way, or null (see `Warp`). */
  warp: Warp | null;
  selectBody: (id: BodyId | null) => void;
  setSky: (sky: SkyFile | null) => void;
  setStars: (stars: StarsFile | null) => void;
  setBodyScale: (scale: number | null) => void;
  setStarSize: (size: number | null) => void;
  setStarGlow: (glow: number | null) => void;
  commandCamera: (kind: CameraCommand) => void;
  commandShip: (kind: 'heading') => void;
  setZoom: (zoom: ZoomGauge) => void;
  setLang: (lang: string) => void;
  /** Start leaving through the portal for the island (nothing if a crossing is under way). */
  crossPortal: () => void;
  /** The page opens on arriving through the island's portal: the screen starts closed. */
  arrive: () => void;
  /** The crossing is over. */
  endWarp: () => void;
}

/** The visitor's clock (no time previews on this site). */
export const viewTime = (): number => Date.now();

export const useUi = create<UiState>((set) => ({
  selectedBodyId: null,
  sky: null,
  stars: null,
  bodyScale: null,
  starSize: null,
  starGlow: null,
  cameraCommand: null,
  shipCommand: null,
  zoom: { at: 1, min: 1, max: 1 },
  lang: DEFAULT_LANG,
  warp: null,
  selectBody: (selectedBodyId) => set({ selectedBodyId }),
  setSky: (sky) => set({ sky }),
  setStars: (stars) => set({ stars }),
  setBodyScale: (bodyScale) => set({ bodyScale }),
  setStarSize: (starSize) => set({ starSize }),
  setStarGlow: (starGlow) => set({ starGlow }),
  commandCamera: (kind) =>
    set((s) => ({ cameraCommand: { kind, n: (s.cameraCommand?.n ?? 0) + 1 } })),
  commandShip: (kind) => set((s) => ({ shipCommand: { kind, n: (s.shipCommand?.n ?? 0) + 1 } })),
  setZoom: (zoom) =>
    set((s) =>
      zoom.at === s.zoom.at && zoom.min === s.zoom.min && zoom.max === s.zoom.max ? s : { zoom },
    ),
  setLang: (lang) => set({ lang }),
  crossPortal: () => set((s) => (s.warp ? s : { warp: 'out', selectedBodyId: null })),
  arrive: () => set({ warp: 'in' }),
  endWarp: () => set({ warp: null }),
}));
