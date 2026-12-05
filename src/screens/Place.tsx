import { useMemo, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import {
  ChevronRight,
  HeartIcon,
  MenuIcon,
  PhoneIcon,
  PinIcon,
  StarIcon,
  WhatsappIcon,
} from '../components/Icons';
import { PhotoPlaceholder, Sheet, Toast } from '../components/ui';
import { getPlace } from '../data/places';
import { combinedRating, formatCount, relativeDay } from '../lib/logic';
import { useStore } from '../store/AppStore';

export default function Place() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const place = getPlace(id);
  const { state, allReviews, toggleFavorite, addBooking } = useStore();
  const [booking, setBooking] = useState(false);
  const [showAll, setShowAll] = useState(false);
  const [toast, setToast] = useState<string | null>(null);

  const reviews = useMemo(() => allReviews.filter((r) => r.placeId === id), [allReviews, id]);

  if (!place) {
    return (
      <div className="screen center">
        <p>هذا المكان مو موجود.</p>
        <Link to="/" className="btn primary">
          ارجع للرئيسية
        </Link>
      </div>
    );
  }

  const fav = state.favorites.includes(place.id);
  const { rating, count } = combinedRating(place, state.myReviews);
  const shown = showAll ? reviews : reviews.slice(0, 2);
  const mapsUrl = `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(place.name + ' ' + place.area + ' بغداد')}`;

  return (
    <div className="screen no-nav">
      <PhotoPlaceholder color={place.color} className="hero" iconSize={48}>
        <button type="button" className="round-btn hero-back" aria-label="رجوع" onClick={() => navigate(-1)}>
          <ChevronRight />
        </button>
        <button
          type="button"
          className={'round-btn hero-fav' + (fav ? ' on' : '')}
          aria-label={fav ? 'شيل من المفضلة' : 'أضف للمفضلة'}
          aria-pressed={fav}
          onClick={() => {
            toggleFavorite(place.id);
            setToast(fav ? 'انشال من المفضلة' : 'انحفظ بالمفضلة');
          }}
        >
          <HeartIcon fill={fav ? 'currentColor' : 'none'} />
        </button>
        <span className="photo-count">1 / {place.photos} صورة</span>
      </PhotoPlaceholder>

      <div className="screen-body scroll">
        <div className="col gap-4">
          <h1 className="title-md">{place.name}</h1>
          <span className="muted small">
            {place.type} · {place.area} · {place.price} · مفتوح حتى {place.openUntil}
          </span>
          <span className="row small">
            <StarIcon size={16} className="gold" />
            <b>{rating}</b>
            <span className="muted">· {formatCount(count)} تقييم</span>
          </span>
        </div>

        <div className="tags">
          {place.tags.map((t) => (
            <span key={t} className="tag">
              {t}
            </span>
          ))}
        </div>

        <div className="actions-grid">
          <a className="action" href={`tel:${place.phone}`}>
            <PhoneIcon className="accent" />
            اتصال
          </a>
          <a className="action" href={`https://wa.me/${place.whatsapp}`} target="_blank" rel="noreferrer">
            <WhatsappIcon className="accent" />
            واتساب
          </a>
          <a className="action" href={mapsUrl} target="_blank" rel="noreferrer">
            <PinIcon className="accent" />
            الموقع
          </a>
          <button type="button" className="action" onClick={() => setToast('المنيو راح يتوفر قريباً')}>
            <MenuIcon className="accent" />
            المنيو
          </button>
        </div>

        <div className="row-between">
          <span className="h3">آراء الزباين</span>
          {reviews.length > 2 && (
            <button type="button" className="link-btn" onClick={() => setShowAll(!showAll)}>
              {showAll ? 'أقل' : 'كل التقييمات'}
            </button>
          )}
        </div>
        {shown.length === 0 && <p className="muted small">ماكو تقييمات بعد. كون أول واحد!</p>}
        {shown.map((r) => (
          <article key={r.id} className="card review">
            <div className="row-between">
              <div className="row">
                <span className="avatar sm">{r.author[0]}</span>
                <span className="strong small">{r.author}</span>
                <span className="xs gold">{'★'.repeat(r.rating)}</span>
              </div>
              <span className="muted xs">{relativeDay(r.createdAt, new Date())}</span>
            </div>
            <p className="small">{r.text}</p>
          </article>
        ))}
      </div>

      <div className="cta-bar">
        <button type="button" className="btn primary grow" onClick={() => setBooking(true)}>
          احجز طاولة
        </button>
        <Link to={`/review?place=${place.id}`} className="btn outline">
          اكتب تقييم
        </Link>
      </div>

      <BookingSheet
        open={booking}
        placeName={place.name}
        onClose={() => setBooking(false)}
        onConfirm={(b) => {
          addBooking({ placeId: place.id, ...b });
          setBooking(false);
          setToast('انحجزت الطاولة ✓ تلگاها بحجوزاتي');
        }}
      />
      <Toast message={toast} onDone={() => setToast(null)} />
    </div>
  );
}

function BookingSheet({
  open,
  placeName,
  onClose,
  onConfirm,
}: {
  open: boolean;
  placeName: string;
  onClose: () => void;
  onConfirm: (b: { date: string; time: string; people: number }) => void;
}) {
  const todayIso = new Date().toISOString().slice(0, 10);
  const [date, setDate] = useState(todayIso);
  const [time, setTime] = useState('20:00');
  const [people, setPeople] = useState(2);

  return (
    <Sheet open={open} title={`حجز طاولة — ${placeName}`} onClose={onClose}>
      <form
        className="form"
        onSubmit={(e) => {
          e.preventDefault();
          onConfirm({ date, time, people });
        }}
      >
        <label className="field">
          <span>اليوم</span>
          <input type="date" required min={todayIso} value={date} onChange={(e) => setDate(e.target.value)} />
        </label>
        <label className="field">
          <span>الساعة</span>
          <input type="time" required value={time} onChange={(e) => setTime(e.target.value)} />
        </label>
        <div className="field">
          <span>عدد الأشخاص</span>
          <div className="stepper">
            <button type="button" aria-label="أقل" onClick={() => setPeople(Math.max(1, people - 1))}>
              −
            </button>
            <output aria-live="polite">{people}</output>
            <button type="button" aria-label="أكثر" onClick={() => setPeople(Math.min(20, people + 1))}>
              +
            </button>
          </div>
        </div>
        <button type="submit" className="btn primary">
          أكّد الحجز
        </button>
      </form>
    </Sheet>
  );
}
