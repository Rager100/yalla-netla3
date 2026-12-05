import { useState } from 'react';
import { Link } from 'react-router-dom';
import { PlusIcon, TrashIcon } from '../components/Icons';
import { BottomNav, Sheet, Toast } from '../components/ui';
import { PLACES, getPlace } from '../data/places';
import type { Trip } from '../data/types';
import { countLabel, formatDate, POINTS } from '../lib/logic';
import { useStore } from '../store/AppStore';

export default function Trips() {
  const { state, addTrip, removeTrip } = useStore();
  const [creating, setCreating] = useState(false);
  const [toast, setToast] = useState<string | null>(null);

  const todayIso = new Date().toISOString().slice(0, 10);
  const upcoming = state.trips.filter((t) => t.date >= todayIso).sort((a, b) => a.date.localeCompare(b.date));
  const past = state.trips.filter((t) => t.date < todayIso).sort((a, b) => b.date.localeCompare(a.date));
  const reviewed = new Set(state.myReviews.map((r) => r.placeId));

  return (
    <div className="screen">
      <div className="screen-body">
        <h1 className="title-xl">طلعاتي</h1>

        <section className="stack">
          <span className="h3">الطلعات الجاية</span>
          {upcoming.length === 0 && <p className="muted small">ماكو طلعات جاية. سوّي وحدة من زر +</p>}
          {upcoming.map((t) => (
            <TripRow key={t.id} trip={t} onDelete={() => removeTrip(t.id)} />
          ))}
        </section>

        <section className="stack">
          <span className="h3">قوائمي المحفوظة</span>
          {state.favorites.length > 0 && (
            <ListRow name="المفضلة" ids={state.favorites} color="#C2410C" />
          )}
          {state.lists.map((l) => (
            <ListRow key={l.id} name={l.name} ids={l.placeIds} color={getPlace(l.placeIds[0])?.color ?? '#333'} />
          ))}
        </section>

        {past.length > 0 && (
          <section className="stack">
            <span className="h3">طلعات خلصت</span>
            {past.map((t) => {
              const first = getPlace(t.stops[0]?.placeId ?? '');
              const done = first ? reviewed.has(first.id) : true;
              return (
                <Link key={t.id} to={first ? (done ? `/place/${first.id}` : `/review?place=${first.id}`) : "/trips"} className="list-row">
                  <div className="thumb" style={{ background: first?.color ?? '#333' }} />
                  <div className="grow col">
                    <span className="strong">{t.title}</span>
                    <span className="muted small">
                      {formatDate(t.date, false)} ·{' '}
                      {done ? 'قيّمت المكان ✓' : `قيّم المكان وخذ ${POINTS.review} نقطة`}
                    </span>
                  </div>
                </Link>
              );
            })}
          </section>
        )}
      </div>

      <button type="button" className="fab" aria-label="طلعة جديدة" onClick={() => setCreating(true)}>
        <PlusIcon size={26} />
      </button>

      <NewTripSheet
        open={creating}
        onClose={() => setCreating(false)}
        onSave={(t) => {
          addTrip(t);
          setCreating(false);
          setToast('انضافت الطلعة');
        }}
      />
      <Toast message={toast} onDone={() => setToast(null)} />
      <BottomNav />
    </div>
  );
}

function TripRow({ trip, onDelete }: { trip: Trip; onDelete: () => void }) {
  const places = trip.stops.map((s) => getPlace(s.placeId)).filter((p) => p !== undefined);
  const first = places[0];
  return (
    <div className="list-row">
      <Link to={first ? `/place/${first.id}` : '#'} className="thumb" style={{ background: first?.color ?? '#333' }} aria-label={first?.name} />
      <div className="grow col">
        <span className="strong">{trip.title}</span>
        <span className="small soft">
          {formatDate(trip.date)} · {countLabel(places.length)}
        </span>
        <span className="muted small">{places.map((p) => p.name).join(' ← ')}</span>
      </div>
      <button type="button" className="icon-btn" aria-label={`احذف ${trip.title}`} onClick={onDelete}>
        <TrashIcon />
      </button>
    </div>
  );
}

function ListRow({ name, ids, color }: { name: string; ids: string[]; color: string }) {
  return (
    <Link to={ids[0] ? `/place/${ids[0]}` : '#'} className="list-row">
      <div className="thumb" style={{ background: color }} />
      <div className="grow col">
        <span className="strong">{name}</span>
        <span className="muted small">{countLabel(ids.length)}</span>
      </div>
    </Link>
  );
}

function NewTripSheet({
  open,
  onClose,
  onSave,
}: {
  open: boolean;
  onClose: () => void;
  onSave: (t: Omit<Trip, 'id'>) => void;
}) {
  const [title, setTitle] = useState('');
  const [date, setDate] = useState(new Date().toISOString().slice(0, 10));
  const [stops, setStops] = useState<string[]>([]);

  const toggle = (id: string) => setStops((s) => (s.includes(id) ? s.filter((x) => x !== id) : [...s, id]));

  return (
    <Sheet open={open} title="طلعة جديدة" onClose={onClose}>
      <form
        className="form"
        onSubmit={(e) => {
          e.preventDefault();
          onSave({ title: title.trim(), date, stops: stops.map((placeId) => ({ placeId })) });
          setTitle('');
          setStops([]);
        }}
      >
        <label className="field">
          <span>اسم الطلعة</span>
          <input required value={title} onChange={(e) => setTitle(e.target.value)} placeholder="مثلاً: طلعة الخميس ويا الربع" />
        </label>
        <label className="field">
          <span>اليوم</span>
          <input type="date" required value={date} onChange={(e) => setDate(e.target.value)} />
        </label>
        <fieldset className="field">
          <legend>الأماكن بالترتيب ({stops.length})</legend>
          <div className="pick-list">
            {PLACES.map((p) => {
              const idx = stops.indexOf(p.id);
              return (
                <button
                  key={p.id}
                  type="button"
                  className={'pick' + (idx >= 0 ? ' on' : '')}
                  aria-pressed={idx >= 0}
                  onClick={() => toggle(p.id)}
                >
                  <span className="pick-num">{idx >= 0 ? idx + 1 : ''}</span>
                  {p.name}
                  <span className="muted xs">{p.area}</span>
                </button>
              );
            })}
          </div>
        </fieldset>
        <button type="submit" className="btn primary" disabled={!title.trim() || stops.length === 0}>
          احفظ الطلعة
        </button>
      </form>
    </Sheet>
  );
}
