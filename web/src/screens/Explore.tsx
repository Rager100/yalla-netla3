import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { CATEGORY_ICON, CoinIcon, ChevronLeft, CloseIcon, HeartIcon, SearchIcon } from '../components/Icons';
import { BottomNav, Chip, PhotoPlaceholder, Rating } from '../components/ui';
import { CATEGORIES, MOODS, PLACES, getPlace } from '../data/places';
import type { Category, Mood } from '../data/types';
import { combinedRating, countLabel, filterPlaces, formatCount, formatDate } from '../lib/logic';
import { useStore } from '../store/AppStore';

const CAT_CLASS: Record<Category, string> = { مطاعم: 'cat-food', كافيهات: 'cat-cafe', ترفيه: 'cat-fun' };

function greeting(now: Date): string {
  const h = now.getHours();
  if (h < 12) return 'صباح الخير';
  if (h < 17) return 'هلا بيك';
  return 'مساء الخير';
}

export default function Explore() {
  const { state, toggleFavorite } = useStore();
  const [query, setQuery] = useState('');
  const [mood, setMood] = useState<Mood | null>(null);
  const [category, setCategory] = useState<Category | null>(null);

  const featured = useMemo(() => PLACES.filter((p) => p.featured), []);
  const results = useMemo(() => filterPlaces(PLACES, { query, mood, category }), [query, mood, category]);
  const topRated = useMemo(
    () =>
      [...PLACES]
        .filter((p) => !p.featured)
        .map((p) => ({ p, ...combinedRating(p, state.myReviews) }))
        .sort((a, b) => b.rating - a.rating)
        .slice(0, 4),
    [state.myReviews],
  );
  const filtering = query.trim() !== '' || mood !== null || category !== null;
  const todayIso = new Date().toISOString().slice(0, 10);
  const nextTrip = [...state.trips].filter((t) => t.date >= todayIso).sort((a, b) => a.date.localeCompare(b.date))[0];

  const clearFilters = () => {
    setQuery('');
    setMood(null);
    setCategory(null);
  };

  return (
    <div className="screen">
      <div className="screen-body">
        <header className="row-between">
          <div className="col">
            <span className="greeting">
              {greeting(new Date())}، {state.userName}
            </span>
            <h1 className="title-lg">وين نطلع اليوم؟</h1>
          </div>
          <Link to="/account" className="points-pill" aria-label={`رصيدك ${state.points} نقطة`}>
            <CoinIcon size={18} className="accent" />
            {state.points}
          </Link>
        </header>

        <label className="search">
          <SearchIcon aria-hidden="true" />
          <input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="مطاعم، كافيهات، أماكن ترفيه..."
            aria-label="بحث"
          />
        </label>

        {nextTrip ? (
          <Link to="/trips" className="hero-card">
            <div className="grow col">
              <span className="kicker">طلعتك الجاية · {formatDate(nextTrip.date)}</span>
              <span className="big">{nextTrip.title}</span>
              <span className="sub">
                {nextTrip.stops.map((s) => getPlace(s.placeId)?.name).filter(Boolean).join(' ← ')}
              </span>
            </div>
            <span className="go" aria-hidden="true">
              <ChevronLeft size={20} />
            </span>
          </Link>
        ) : (
          <Link to="/trips" className="hero-card">
            <div className="grow col">
              <span className="kicker">ما عندك طلعة جاية</span>
              <span className="big">خطط طلعتك الجاية</span>
              <span className="sub">اختار أماكن بالترتيب وشارك الخطة</span>
            </div>
            <span className="go" aria-hidden="true">
              <ChevronLeft size={20} />
            </span>
          </Link>
        )}

        <div className="cat-grid" role="group" aria-label="الأقسام">
          {CATEGORIES.map((c) => {
            const Icon = CATEGORY_ICON[c];
            const n = PLACES.filter((p) => p.category === c).length;
            const on = category === c;
            return (
              <button
                key={c}
                type="button"
                className={'cat-tile ' + CAT_CLASS[c]}
                aria-pressed={on}
                onClick={() => setCategory(on ? null : c)}
              >
                <span className="cat-icon" aria-hidden="true">
                  <Icon size={22} />
                </span>
                <span className="col">
                  <span className="cat-label">{c}</span>
                  <span className="cat-count">{countLabel(n)}</span>
                </span>
              </button>
            );
          })}
        </div>

        <div className="chips-row" role="group" aria-label="الجو">
          {MOODS.map((m) => (
            <Chip key={m} active={mood === m} onClick={() => setMood(mood === m ? null : m)}>
              {m}
            </Chip>
          ))}
        </div>

        {filtering ? (
          <section className="stack" aria-live="polite">
            <div className="section-head">
              <span className="h2">{results.length ? `${results.length} نتيجة` : 'ماكو نتائج'}</span>
              <button type="button" className="link-btn row" onClick={clearFilters}>
                <CloseIcon size={16} /> امسح الفلاتر
              </button>
            </div>
            {results.length === 0 && <p className="muted small">جرّب كلمة ثانية أو شيل أحد الفلاتر.</p>}
            {results.map((p) => {
              const { rating, count } = combinedRating(p, state.myReviews);
              return (
                <Link key={p.id} to={`/place/${p.id}`} className="rank-row">
                  <div className="thumb" style={{ background: p.color }} />
                  <div className="grow col">
                    <span className="strong">{p.name}</span>
                    <span className="muted small">
                      {p.type} · {p.area} · {p.price}
                    </span>
                    <Rating value={rating} count={formatCount(count)} />
                  </div>
                  <ChevronLeft size={18} className="muted" />
                </Link>
              );
            })}
          </section>
        ) : (
          <>
            <section className="stack">
              <div className="section-head">
                <div>
                  <span className="eyebrow">اختيار الناس 2026</span>
                  <span className="h2">أماكن لازم تجربها</span>
                </div>
              </div>
              <div className="h-scroll">
                {featured.map((p) => {
                  const { rating, count } = combinedRating(p, state.myReviews);
                  const fav = state.favorites.includes(p.id);
                  return (
                    <Link key={p.id} to={`/place/${p.id}`} className="feature-card">
                      <PhotoPlaceholder color={p.color} className="feature-photo">
                        <span className="badge">الأفضل 2026</span>
                        <button
                          type="button"
                          className={'fav-btn' + (fav ? ' on' : '')}
                          aria-label={fav ? `شيل ${p.name} من المفضلة` : `أضف ${p.name} للمفضلة`}
                          aria-pressed={fav}
                          onClick={(e) => {
                            e.preventDefault();
                            toggleFavorite(p.id);
                          }}
                        >
                          <HeartIcon fill={fav ? 'currentColor' : 'none'} />
                        </button>
                        <div className="feature-info">
                          <span className="name">{p.name}</span>
                          <span className="meta">
                            {p.type} · {p.area} · {p.price}
                          </span>
                          <Rating value={rating} count={formatCount(count)} />
                        </div>
                      </PhotoPlaceholder>
                    </Link>
                  );
                })}
              </div>
            </section>

            <section className="stack">
              <div className="section-head">
                <span className="h2">الأعلى تقييماً</span>
                <Link to="/map" className="link-btn">
                  شوف الكل
                </Link>
              </div>
              {topRated.map(({ p, rating }, i) => (
                <Link key={p.id} to={`/place/${p.id}`} className="rank-row">
                  <span className="rank-num" aria-hidden="true">
                    {i + 1}
                  </span>
                  <div className="thumb" style={{ background: p.color }} />
                  <div className="grow col">
                    <span className="strong">{p.name}</span>
                    <span className="muted small">
                      {p.type} · {p.area} · {p.price}
                    </span>
                    <Rating value={rating} />
                  </div>
                </Link>
              ))}
            </section>

            <Link to="/map" className="list-row">
              <div className="mini-map">
                <span className="me-dot" />
              </div>
              <div className="grow col">
                <span className="strong">استكشف قربك</span>
                <span className="muted small">شوف كل الأماكن على الخريطة</span>
              </div>
              <ChevronLeft />
            </Link>
          </>
        )}
      </div>
      <BottomNav />
    </div>
  );
}
