import { useText } from '../i18n/useText';

export function NoWebGL() {
  const m = useText();
  return (
    <p className="no-webgl" role="status">
      {m.noWebgl}
    </p>
  );
}
