import { describe, expect, it } from 'vitest';
import { PLACES } from '../data/places';
import type { Review } from '../data/types';
import {
  achievements,
  combinedRating,
  countLabel,
  filterPlaces,
  formatDate,
  monthlyProgress,
  normalize,
  pointsForReview,
  relativeDay,
} from './logic';

const review = (over: Partial<Review> = {}): Review => ({
  id: 'x',
  placeId: 'grill-karrada',
  author: 'test',
  rating: 5,
  text: 'ممتاز جداً',
  createdAt: '2026-12-01',
  ...over,
});

describe('points', () => {
  it('awards 20 for a plain review, +10 photo, +30 video', () => {
    expect(pointsForReview({})).toBe(20);
    expect(pointsForReview({ hasPhoto: true })).toBe(30);
    expect(pointsForReview({ hasPhoto: true, hasVideo: true })).toBe(60);
  });

  it('unlocks achievements from the user reviews', () => {
    expect(achievements([]).every((a) => !a.done)).toBe(true);
    const done = achievements([review({ hasPhoto: true })]).map((a) => a.done);
    expect(done).toEqual([true, true, false]);
  });

  it('counts distinct places reviewed this month', () => {
    const now = new Date('2026-12-15T12:00:00Z');
    const rs = [
      review({ placeId: 'a', createdAt: '2026-12-02' }),
      review({ placeId: 'a', createdAt: '2026-12-03' }),
      review({ placeId: 'b', createdAt: '2026-12-04' }),
      review({ placeId: 'c', createdAt: '2026-11-30' }),
    ];
    expect(monthlyProgress(rs, now)).toBe(2);
  });
});

describe('search', () => {
  it('normalises Arabic letter variants', () => {
    expect(normalize('أماكن')).toBe(normalize('اماكن'));
    expect(normalize('قهوة')).toBe(normalize('قهوه'));
  });

  it('filters by query, category and mood', () => {
    expect(filterPlaces(PLACES, { query: 'دجلة' }).map((p) => p.id)).toEqual(['tigris-cafe']);
    expect(filterPlaces(PLACES, { category: 'ترفيه' }).every((p) => p.category === 'ترفيه')).toBe(true);
    expect(filterPlaces(PLACES, { mood: 'شغل' }).every((p) => p.moods.includes('شغل'))).toBe(true);
    expect(filterPlaces(PLACES, { query: 'كلمة مو موجودة' })).toHaveLength(0);
  });
});

describe('ratings', () => {
  it('keeps the seeded aggregate when there are no new reviews', () => {
    const p = PLACES[0];
    expect(combinedRating(p, [])).toEqual({ rating: p.rating, count: p.reviewCount });
  });

  it('folds new reviews into the average', () => {
    const p = { ...PLACES[0], rating: 4, reviewCount: 1 };
    expect(combinedRating(p, [review({ placeId: p.id, rating: 5 })])).toEqual({ rating: 4.5, count: 2 });
  });
});

describe('formatting', () => {
  it('uses Iraqi month names', () => {
    expect(formatDate('2026-12-11')).toBe('الجمعة 11 كانون الأول');
    expect(formatDate('2026-11-20', false)).toBe('20 تشرين الثاني');
  });

  it('describes relative days', () => {
    const now = new Date('2026-12-05T12:00:00');
    expect(relativeDay('2026-12-05', now)).toBe('اليوم');
    expect(relativeDay('2026-12-03', now)).toBe('قبل يومين');
    expect(relativeDay('2026-11-28', now)).toBe('قبل أسبوع');
  });

  it('pluralises place counts', () => {
    expect(countLabel(1)).toBe('مكان واحد');
    expect(countLabel(2)).toBe('مكانين');
    expect(countLabel(5)).toBe('5 أماكن');
    expect(countLabel(12)).toBe('12 مكان');
  });
});
