import type { Category, Mood, Place, Review } from '../data/types';

export const POINTS = {
  review: 20,
  photo: 10,
  video: 30,
} as const;

/** Points earned for a single review submission. */
export function pointsForReview(r: Pick<Review, 'hasPhoto' | 'hasVideo'>): number {
  return POINTS.review + (r.hasPhoto ? POINTS.photo : 0) + (r.hasVideo ? POINTS.video : 0);
}

export interface Achievement {
  id: 'first-review' | 'first-photo' | 'first-video';
  title: string;
  sub: string;
  points: number;
  done: boolean;
}

export function achievements(myReviews: Review[]): Achievement[] {
  return [
    {
      id: 'first-review',
      title: 'اكتب أول تقييم',
      sub: 'تفتح لك مستويات التقييم',
      points: POINTS.review,
      done: myReviews.length > 0,
    },
    {
      id: 'first-photo',
      title: 'ارفع أول صورة',
      sub: 'تفتح لك مستويات الصور',
      points: POINTS.photo,
      done: myReviews.some((r) => r.hasPhoto),
    },
    {
      id: 'first-video',
      title: 'ارفع أول فيديو',
      sub: 'الفيديو يجيب نقاط أكثر',
      points: POINTS.video,
      done: myReviews.some((r) => r.hasVideo),
    },
  ];
}

export const MONTHLY_GOAL = 5;

/** Distinct places reviewed in the month of `now`. */
export function monthlyProgress(myReviews: Review[], now: Date): number {
  const ym = now.toISOString().slice(0, 7);
  return new Set(myReviews.filter((r) => r.createdAt.startsWith(ym)).map((r) => r.placeId)).size;
}

export interface PlaceFilter {
  query?: string;
  category?: Category | null;
  mood?: Mood | null;
}

/** Arabic-aware normalisation so "أ/إ/آ/ا", "ة/ه" and "ى/ي" match each other. */
export function normalize(s: string): string {
  return s
    .trim()
    .toLowerCase()
    .replace(/[ً-ٟـ]/g, '')
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي');
}

export function filterPlaces(places: Place[], f: PlaceFilter): Place[] {
  const q = f.query ? normalize(f.query) : '';
  return places.filter((p) => {
    if (f.category && p.category !== f.category) return false;
    if (f.mood && !p.moods.includes(f.mood)) return false;
    if (q) {
      const hay = normalize([p.name, p.area, p.type, p.category, ...p.tags].join(' '));
      if (!hay.includes(q)) return false;
    }
    return true;
  });
}

/**
 * Average rating combining the seeded aggregate (rating × reviewCount) with reviews
 * written in the app. Pass only the user's own reviews: seeded ones are already in the aggregate.
 */
export function combinedRating(place: Place, extra: Review[]): { rating: number; count: number } {
  const own = extra.filter((r) => r.placeId === place.id);
  if (own.length === 0) return { rating: place.rating, count: place.reviewCount };
  const total = place.rating * place.reviewCount + own.reduce((s, r) => s + r.rating, 0);
  const count = place.reviewCount + own.length;
  return { rating: Math.round((total / count) * 10) / 10, count };
}

const MONTHS = [
  'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
  'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول',
];
const DAYS = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];

/** "الجمعة 11 كانون الأول" (Iraqi month names). */
export function formatDate(iso: string, withDay = true): string {
  const d = new Date(iso + 'T12:00:00');
  const base = `${d.getDate()} ${MONTHS[d.getMonth()]}`;
  return withDay ? `${DAYS[d.getDay()]} ${base}` : base;
}

/** "قبل يومين" style relative time. */
export function relativeDay(iso: string, now: Date): string {
  const days = Math.round((now.getTime() - new Date(iso + 'T12:00:00').getTime()) / 86_400_000);
  if (days <= 0) return 'اليوم';
  if (days === 1) return 'أمس';
  if (days === 2) return 'قبل يومين';
  if (days < 7) return `قبل ${days} أيام`;
  if (days < 14) return 'قبل أسبوع';
  if (days < 30) return `قبل ${Math.floor(days / 7)} أسابيع`;
  return formatDate(iso, false);
}

export function countLabel(n: number): string {
  if (n === 1) return 'مكان واحد';
  if (n === 2) return 'مكانين';
  if (n >= 3 && n <= 10) return `${n} أماكن`;
  return `${n} مكان`;
}

export function formatCount(n: number): string {
  return n.toLocaleString('en-US');
}
