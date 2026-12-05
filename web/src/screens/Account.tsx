import { useState, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import {
  BellIcon,
  ChevronLeft,
  GearIcon,
  HelpIcon,
  TicketIcon,
  TrophyIcon,
  WalletIcon,
} from '../components/Icons';
import { BottomNav, Sheet } from '../components/ui';
import { getPlace } from '../data/places';
import { achievements, formatDate } from '../lib/logic';
import { useStore } from '../store/AppStore';

type Panel = null | 'wallet' | 'perks' | 'bookings' | 'prefs' | 'support' | 'profile';

const PERKS = [
  { min: 0, title: 'عضو', desc: 'تجمع نقاط من كل تقييم وصورة وفيديو' },
  { min: 250, title: 'مستكشف', desc: 'خصم 10% بأماكن مختارة' },
  { min: 500, title: 'خبير طلعات', desc: 'خصم 15% وحجز أولوية' },
  { min: 1000, title: 'سفير يلا نطلع', desc: 'دعوات لافتتاحات الأماكن الجديدة' },
];

export default function Account() {
  const { state, cancelBooking, setNotifications, setUserName, reset } = useStore();
  const [panel, setPanel] = useState<Panel>(null);
  const [name, setName] = useState(state.userName);
  const [confirmReset, setConfirmReset] = useState(false);
  const level = [...PERKS].reverse().find((p) => state.points >= p.min) ?? PERKS[0];
  const next = PERKS.find((p) => p.min > state.points);
  const close = () => setPanel(null);

  return (
    <div className="screen">
      <div className="screen-body">
        <h1 className="title-xl">حسابي</h1>

        <button type="button" className="profile-card" onClick={() => setPanel('profile')}>
          <span className="avatar lg">{state.userName[0]}</span>
          <span className="grow col">
            <span className="h3">{state.userName}</span>
            <span className="small soft">
              انضم {state.joinedYear} · {state.points} نقطة · {level.title}
            </span>
            <span className="small soft">{state.myReviews.length} مساهمات</span>
          </span>
          <ChevronLeft />
        </button>

        <Section title="مكافآت يلا نطلع">
          <Row icon={<WalletIcon />} label="محفظة النقاط" onClick={() => setPanel('wallet')} />
          <Row icon={<TrophyIcon />} label="مزايا الأعضاء" onClick={() => setPanel('perks')} />
          <Row
            icon={<TicketIcon />}
            label="حجوزاتي"
            badge={state.bookings.length || undefined}
            onClick={() => setPanel('bookings')}
          />
        </Section>

        <Section title="التواصل">
          <div className="menu-row">
            <BellIcon />
            <span className="grow">الإشعارات</span>
            <label className="switch">
              <input
                type="checkbox"
                checked={state.notifications}
                onChange={(e) => setNotifications(e.target.checked)}
                aria-label="الإشعارات"
              />
              <span />
            </label>
          </div>
        </Section>

        <Section title="إدارة الحساب">
          <Row icon={<GearIcon />} label="التفضيلات" onClick={() => setPanel('prefs')} />
          <Row icon={<HelpIcon />} label="الدعم" onClick={() => setPanel('support')} last />
        </Section>
      </div>

      <Sheet open={panel === 'wallet'} title="محفظة النقاط" onClose={close}>
        <div className="wallet-total">
          <span className="title-xl accent">{state.points}</span>
          <span className="muted">نقطة</span>
        </div>
        {next && (
          <p className="small soft">
            باقيلك {next.min - state.points} نقطة حتى توصل لمستوى «{next.title}».
          </p>
        )}
        <div className="stack">
          {achievements(state.myReviews).map((a) => (
            <div key={a.id} className="row-between small">
              <span>{a.done ? '✓' : '○'} {a.title}</span>
              <span className="accent">+{a.points}</span>
            </div>
          ))}
        </div>
      </Sheet>

      <Sheet open={panel === 'perks'} title="مزايا الأعضاء" onClose={close}>
        <div className="stack">
          {PERKS.map((p) => (
            <div key={p.title} className={'card' + (p === level ? ' highlight' : '')}>
              <div className="row-between">
                <span className="strong">{p.title}</span>
                <span className="muted xs">{p.min}+ نقطة</span>
              </div>
              <span className="small soft">{p.desc}</span>
            </div>
          ))}
        </div>
      </Sheet>

      <Sheet open={panel === 'bookings'} title="حجوزاتي" onClose={close}>
        {state.bookings.length === 0 ? (
          <p className="muted small">ماكو حجوزات بعد. احجز طاولة من صفحة أي مطعم.</p>
        ) : (
          <div className="stack">
            {state.bookings.map((b) => {
              const p = getPlace(b.placeId);
              return (
                <div key={b.id} className="card row-between">
                  <Link to={`/place/${b.placeId}`} className="col">
                    <span className="strong">{p?.name}</span>
                    <span className="small soft">
                      {formatDate(b.date)} · {b.time} · {b.people} أشخاص
                    </span>
                  </Link>
                  <button type="button" className="link-btn danger" onClick={() => cancelBooking(b.id)}>
                    إلغاء
                  </button>
                </div>
              );
            })}
          </div>
        )}
      </Sheet>

      <Sheet open={panel === 'profile'} title="الملف الشخصي" onClose={close}>
        <form
          className="form"
          onSubmit={(e) => {
            e.preventDefault();
            if (name.trim()) setUserName(name.trim());
            close();
          }}
        >
          <label className="field">
            <span>الاسم</span>
            <input required value={name} onChange={(e) => setName(e.target.value)} />
          </label>
          <button type="submit" className="btn primary">
            احفظ
          </button>
        </form>
      </Sheet>

      <Sheet open={panel === 'prefs'} title="التفضيلات" onClose={close}>
        <p className="small soft">اللغة: العربية · المدينة: بغداد</p>
        {confirmReset ? (
          <div className="row">
            <button
              type="button"
              className="btn outline grow"
              onClick={() => {
                reset();
                setConfirmReset(false);
                close();
              }}
            >
              أكيد، امسح
            </button>
            <button type="button" className="btn grow" onClick={() => setConfirmReset(false)}>
              لا
            </button>
          </div>
        ) : (
          <button type="button" className="btn outline" onClick={() => setConfirmReset(true)}>
            امسح بياناتي من هذا الجهاز
          </button>
        )}
      </Sheet>

      <Sheet open={panel === 'support'} title="الدعم" onClose={close}>
        <p className="small soft">عندك مشكلة أو اقتراح؟ راسلنا ونرد عليك بأسرع وقت.</p>
        <a className="btn primary" href="mailto:support@yallanetla3.app">
          راسل فريق الدعم
        </a>
      </Sheet>

      <BottomNav />
    </div>
  );
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="col">
      <span className="h3 section-title">{title}</span>
      {children}
    </section>
  );
}

function Row({
  icon,
  label,
  onClick,
  badge,
  last,
}: {
  icon: ReactNode;
  label: string;
  onClick: () => void;
  badge?: number;
  last?: boolean;
}) {
  return (
    <button type="button" className={'menu-row' + (last ? ' last' : '')} onClick={onClick}>
      {icon}
      <span className="grow">{label}</span>
      {badge ? <span className="count-badge">{badge}</span> : null}
      <ChevronLeft size={18} />
    </button>
  );
}
