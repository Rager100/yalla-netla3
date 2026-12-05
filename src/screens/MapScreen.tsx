import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { CATEGORY_ICON, NavigateIcon } from '../components/Icons';
import { BottomNav, Chip } from '../components/ui';
import { CATEGORIES, PLACES } from '../data/places';
import type { Category } from '../data/types';
import { useStore } from '../store/AppStore';

type Filter = 'اكتشف' | 'المحفوظات' | Category;
const FILTERS: Filter[] = ['اكتشف', 'المحفوظات', ...CATEGORIES];

type Geo = { state: 'idle' } | { state: 'asking' } | { state: 'on' } | { state: 'denied' };

export default function MapScreen() {
  const { state } = useStore();
  const [filter, setFilter] = useState<Filter>('اكتشف');
  const [selected, setSelected] = useState<string>(PLACES[1].id);
  const [geo, setGeo] = useState<Geo>({ state: 'idle' });

  const visible = useMemo(() => {
    if (filter === 'اكتشف') return PLACES;
    if (filter === 'المحفوظات') return PLACES.filter((p) => state.favorites.includes(p.id));
    return PLACES.filter((p) => p.category === filter);
  }, [filter, state.favorites]);

  const sel = PLACES.find((p) => p.id === selected);

  const locate = () => {
    if (!('geolocation' in navigator)) return setGeo({ state: 'denied' });
    setGeo({ state: 'asking' });
    navigator.geolocation.getCurrentPosition(
      () => setGeo({ state: 'on' }),
      () => setGeo({ state: 'denied' }),
      { timeout: 8000 },
    );
  };

  return (
    <div className="screen">
      <div className="map-canvas" role="region" aria-label="خريطة الأماكن">
        <div className="map-river" />
        <div className="map-park" />
        <span className="map-label" style={{ top: '26%', right: '18%' }}>الكرادة</span>
        <span className="map-label" style={{ top: '82%', right: '30%' }}>الجادرية</span>
        <span className="map-label" style={{ top: '30%', left: '6%' }}>المنصور</span>

        <button
          type="button"
          className={'map-locate' + (geo.state === 'on' ? ' on' : '')}
          aria-label="موقعي"
          onClick={locate}
        >
          <NavigateIcon />
        </button>
        {geo.state === 'denied' && <span className="map-hint">ما گدرنا نوصل لموقعك — فعّله من الإعدادات</span>}

        {visible.map((p) => {
          const Icon = CATEGORY_ICON[p.category];
          const on = p.id === selected;
          return (
            <button
              key={p.id}
              type="button"
              className={'pin' + (on ? ' on' : '')}
              style={{ left: `${p.map.x}%`, top: `${p.map.y}%` }}
              aria-label={p.name}
              aria-pressed={on}
              onClick={() => setSelected(p.id)}
            >
              <Icon />
            </button>
          );
        })}

        <span className="me-dot big" style={{ left: '50%', top: '50%' }} aria-label="أنت هنا" />

        {sel && visible.includes(sel) && (
          <Link
            to={`/place/${sel.id}`}
            className="pin-label"
            style={{ left: `${sel.map.x}%`, top: `calc(${sel.map.y}% + 34px)` }}
          >
            <span className="strong small">{sel.name}</span>
            <span className="muted xs">{sel.type}</span>
          </Link>
        )}
      </div>

      <div className="map-sheet">
        <div className="grabber" />
        <div className="chips-row padded">
          {FILTERS.map((f) => (
            <Chip key={f} active={filter === f} onClick={() => setFilter(f)}>
              {f}
            </Chip>
          ))}
        </div>
        <span className="h2 padded">{filter === 'المحفوظات' ? 'محفوظاتك' : 'قريب منك هسة'}</span>
        <div className="h-scroll padded">
          {visible.length === 0 && (
            <p className="muted small">ما حافظت أي مكان بعد — دوس على القلب بصفحة أي مكان.</p>
          )}
          {visible.map((p) => (
            <Link key={p.id} to={`/place/${p.id}`} className="near-card" style={{ background: p.color }}>
              <span className="near-label">
                {p.name} — {p.area}
              </span>
            </Link>
          ))}
        </div>
      </div>
      <BottomNav />
    </div>
  );
}
