import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { CoinIcon, ChevronLeft, HeartIcon, SearchIcon } from '../components/Icons';
import { BottomNav, Chip, PhotoPlaceholder, RatingDots } from '../components/ui';
import { MOODS, PLACES } from '../data/places';
import type { Mood } from '../data/types';
import { combinedRating, filterPlaces, formatCount } from '../lib/logic';
import { useStore } from '../store/AppStore';

export default function Explore() {
  const { state, toggleFavorite } = useStore();
  const [query, setQuery] = useState('');
  const [mood, setMood] = useState<Mood | null>(null);

  const featured = useMemo(() => PLACES.filter((p) => p.featured), []);
  const results = useMemo(() => filterPlaces(PLACES, { query, mood }), [query, mood]);
  const searching = query.trim() !== '' || mood !== null;

  return (
    <div className="screen">
      <div className="screen-body">
        <header className="row-between">
          <h1 className="title-xl">وين نطلع؟</h1>
          <Link to="/account" className="points-pill">
            <CoinIcon size={18} className="accent" />
            {state.points} نقطة
          </Link>
        </header>

        <label className="search">
          <SearchIcon />
          <input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="مطاعم، كافيهات، أماكن ترفيه..."
            aria-label="بحث"
          />
        </label>

        <div className="chips-row">
          {MOODS.map((m) => (
            <Chip key={m} active={mood === m} onClick={() => setMood(mood === m ? null : m)}>
              {m}
            </Chip>
          ))}
        </div>

        {searching ? (
          <section className="stack">
            <span className="h2">{results.length ? `${results.length} نتيجة` : 'ماكو نتائج، جرّب كلمة ثانية'}</span>
            {results.map((p) => {
              const { rating } = combinedRating(p, state.myReviews);
              return (
                <Link key={p.id} to={`/place/${p.id}`} className="list-row">
                  <div className="thumb" style={{ background: p.color }} />
                  <div className="grow col">
                    <span className="strong">{p.name}</span>
                    <span className="muted small">
                      {p.type} · {p.area} · {p.price}
                    </span>
                    <span className="small">
                      <b>{rating}</b> <RatingDots value={rating} />
                    </span>
                  </div>
                </Link>
              );
            })}
          </section>
        ) : (
          <>
            <Link to="/map" className="list-row">
              <div className="mini-map">
                <span className="me-dot" />
              </div>
              <div className="grow col">
                <span className="strong">استكشف قربك</span>
                <span className="muted small">فعّل الموقع حتى نعرض الأقرب لك</span>
              </div>
              <ChevronLeft />
            </Link>

            <div className="col">
              <span className="muted small">اختيار الناس 2026</span>
              <span className="h2">أماكن لازم تجربها</span>
            </div>

            <div className="h-scroll">
              {featured.map((p) => {
                const { rating, count } = combinedRating(p, state.myReviews);
                const fav = state.favorites.includes(p.id);
                return (
                  <Link key={p.id} to={`/place/${p.id}`} className="feature-card">
                    <PhotoPlaceholder color={p.color} className="feature-photo">
                      <button
                        type="button"
                        className={'fav-btn' + (fav ? ' on' : '')}
                        aria-label={fav ? 'شيل من المفضلة' : 'أضف للمفضلة'}
                        aria-pressed={fav}
                        onClick={(e) => {
                          e.preventDefault();
                          toggleFavorite(p.id);
                        }}
                      >
                        <HeartIcon fill={fav ? 'currentColor' : 'none'} />
                      </button>
                      <span className="badge">الأفضل 2026</span>
                    </PhotoPlaceholder>
                    <span className="strong">
                      {p.name} — {p.area}
                    </span>
                    <span className="small row">
                      <b>{rating}</b>
                      <RatingDots value={rating} />
                      <span className="muted">({formatCount(count)})</span>
                    </span>
                  </Link>
                );
              })}
            </div>
          </>
        )}
      </div>
      <BottomNav />
    </div>
  );
}
