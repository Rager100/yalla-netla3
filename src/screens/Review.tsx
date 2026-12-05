import { useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { CheckIcon, ImageIcon, LockIcon, PenIcon, VideoIcon } from '../components/Icons';
import { BottomNav, Sheet, StarPicker, Toast } from '../components/ui';
import { PLACES } from '../data/places';
import { achievements, MONTHLY_GOAL, monthlyProgress, pointsForReview, POINTS } from '../lib/logic';
import { useStore } from '../store/AppStore';

export default function Review() {
  const { state, addReview } = useStore();
  const [params, setParams] = useSearchParams();
  const preselected = params.get('place');
  const [open, setOpen] = useState(Boolean(preselected));
  const [toast, setToast] = useState<string | null>(null);

  const goals = achievements(state.myReviews);
  const progress = Math.min(MONTHLY_GOAL, monthlyProgress(state.myReviews, new Date()));

  const close = () => {
    setOpen(false);
    if (preselected) setParams({}, { replace: true });
  };

  return (
    <div className="screen">
      <div className="screen-body">
        <h1 className="title-xl">قيّم</h1>
        <span className="h3">شاركنا تجربتك</span>

        <button type="button" className="btn white big" onClick={() => setOpen(true)}>
          <PenIcon />
          اكتب تقييم
        </button>
        <button type="button" className="btn green-outline big" onClick={() => setOpen(true)}>
          <ImageIcon />
          ارفع صورة أو فيديو
        </button>

        <div className="card-list">
          <div className="row-between card-list-head">
            <span className="h3">إنجازاتك</span>
            <Link to="/account" className="small underline">
              عرض الكل
            </Link>
          </div>
          {goals.map((g) => (
            <div key={g.id} className={'goal' + (g.done ? ' done' : '')}>
              <span className="goal-icon">{g.done ? <CheckIcon size={18} /> : <LockIcon size={18} />}</span>
              <div className="grow col">
                <span className="strong">{g.title}</span>
                <span className="muted small">{g.sub}</span>
              </div>
              <span className="accent strong small">+{g.points}</span>
            </div>
          ))}
        </div>

        <div className="promo">
          <div className="progress" role="progressbar" aria-valuemin={0} aria-valuemax={MONTHLY_GOAL} aria-valuenow={progress}>
            <span style={{ width: `${(progress / MONTHLY_GOAL) * 100}%` }} />
          </div>
          <span className="strong">
            قيّم {MONTHLY_GOAL} أماكن هالشهر ({progress}/{MONTHLY_GOAL})
          </span>
          <span className="small">واربح خصم 15% بأماكن مختارة</span>
        </div>
      </div>

      <ReviewSheet
        open={open}
        initialPlace={preselected}
        onClose={close}
        onSubmit={(r) => {
          const earned = addReview(r);
          close();
          setToast(`شكراً! ربحت ${earned} نقطة 🎉`);
        }}
      />
      <Toast message={toast} onDone={() => setToast(null)} />
      <BottomNav />
    </div>
  );
}

function ReviewSheet({
  open,
  initialPlace,
  onClose,
  onSubmit,
}: {
  open: boolean;
  initialPlace: string | null;
  onClose: () => void;
  onSubmit: (r: { placeId: string; rating: number; text: string; hasPhoto: boolean; hasVideo: boolean }) => void;
}) {
  const [placeId, setPlaceId] = useState(initialPlace ?? '');
  const [rating, setRating] = useState(0);
  const [text, setText] = useState('');
  const [photo, setPhoto] = useState<File | null>(null);
  const [video, setVideo] = useState<File | null>(null);

  const valid = placeId && rating > 0 && text.trim().length >= 10;
  const preview = pointsForReview({ hasPhoto: Boolean(photo), hasVideo: Boolean(video) });

  return (
    <Sheet open={open} title="اكتب تقييم" onClose={onClose}>
      <form
        className="form"
        onSubmit={(e) => {
          e.preventDefault();
          if (!valid) return;
          onSubmit({ placeId, rating, text: text.trim(), hasPhoto: Boolean(photo), hasVideo: Boolean(video) });
          setRating(0);
          setText('');
          setPhoto(null);
          setVideo(null);
        }}
      >
        <label className="field">
          <span>المكان</span>
          <select required value={placeId} onChange={(e) => setPlaceId(e.target.value)}>
            <option value="" disabled>
              اختار المكان
            </option>
            {PLACES.map((p) => (
              <option key={p.id} value={p.id}>
                {p.name} — {p.area}
              </option>
            ))}
          </select>
        </label>
        <div className="field">
          <span>تقييمك</span>
          <StarPicker value={rating} onChange={setRating} />
        </div>
        <label className="field">
          <span>شنو عجبك أو ما عجبك؟</span>
          <textarea
            rows={4}
            required
            minLength={10}
            value={text}
            onChange={(e) => setText(e.target.value)}
            placeholder="الأكل، الخدمة، الجلسة، الأسعار..."
          />
        </label>
        <div className="upload-row">
          <label className={'upload' + (photo ? ' on' : '')}>
            <input type="file" accept="image/*" onChange={(e) => setPhoto(e.target.files?.[0] ?? null)} />
            <ImageIcon size={18} />
            {photo ? 'صورة ✓' : `صورة +${POINTS.photo}`}
          </label>
          <label className={'upload' + (video ? ' on' : '')}>
            <input type="file" accept="video/*" onChange={(e) => setVideo(e.target.files?.[0] ?? null)} />
            <VideoIcon size={18} />
            {video ? 'فيديو ✓' : `فيديو +${POINTS.video}`}
          </label>
        </div>
        <button type="submit" className="btn primary" disabled={!valid}>
          انشر التقييم · +{preview} نقطة
        </button>
      </form>
    </Sheet>
  );
}
