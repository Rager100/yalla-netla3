import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { SEED_REVIEWS } from '../data/places';
import type { Booking, Review, SavedList, Trip } from '../data/types';
import { pointsForReview } from '../lib/logic';

export interface AppState {
  userName: string;
  joinedYear: number;
  points: number;
  favorites: string[];
  lists: SavedList[];
  trips: Trip[];
  /** Reviews written by this user */
  myReviews: Review[];
  bookings: Booking[];
  notifications: boolean;
}

const STORAGE_KEY = 'yalla-netla3:v1';

export const INITIAL_STATE: AppState = {
  userName: 'صالح',
  joinedYear: 2026,
  points: 120,
  favorites: [],
  lists: [
    { id: 'l1', name: 'كافيهات للدراسة والشغل', placeIds: ['tigris-cafe', 'study-cafe-arasat'] },
    { id: 'l2', name: 'مطاعم للعائلة', placeIds: ['grill-karrada', 'sham-restaurant'] },
    { id: 'l3', name: 'سهرة الشباب', placeIds: ['escape-mansour', 'rooftop-zayouna'] },
  ],
  trips: [
    {
      id: 't1',
      title: 'طلعة الجمعة بالكرادة',
      date: '2026-12-11',
      stops: [{ placeId: 'grill-karrada' }, { placeId: 'tigris-cafe' }, { placeId: 'escape-mansour' }],
    },
    {
      id: 't0',
      title: 'عيد ميلاد علي — المنصور',
      date: '2026-11-20',
      stops: [{ placeId: 'escape-mansour' }],
    },
  ],
  myReviews: [],
  bookings: [],
  notifications: true,
};

function load(): AppState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) return { ...INITIAL_STATE, ...JSON.parse(raw) };
  } catch {
    /* corrupted or unavailable storage: start fresh */
  }
  return INITIAL_STATE;
}

const uid = () => Math.random().toString(36).slice(2, 10);
const today = () => new Date().toISOString().slice(0, 10);

function useAppStoreValue() {
  const [state, setState] = useState<AppState>(load);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch {
      /* storage full or blocked */
    }
  }, [state]);

  const toggleFavorite = useCallback((placeId: string) => {
    setState((s) => ({
      ...s,
      favorites: s.favorites.includes(placeId)
        ? s.favorites.filter((id) => id !== placeId)
        : [...s.favorites, placeId],
    }));
  }, []);

  const addReview = useCallback(
    (r: Omit<Review, 'id' | 'createdAt' | 'author'>): number => {
      const earned = pointsForReview(r);
      setState((s) => ({
        ...s,
        points: s.points + earned,
        myReviews: [{ ...r, id: uid(), author: s.userName, createdAt: today() }, ...s.myReviews],
      }));
      return earned;
    },
    [],
  );

  const addTrip = useCallback((t: Omit<Trip, 'id'>) => {
    setState((s) => ({ ...s, trips: [...s.trips, { ...t, id: uid() }] }));
  }, []);

  const removeTrip = useCallback((id: string) => {
    setState((s) => ({ ...s, trips: s.trips.filter((t) => t.id !== id) }));
  }, []);

  const addBooking = useCallback((b: Omit<Booking, 'id'>) => {
    setState((s) => ({ ...s, bookings: [{ ...b, id: uid() }, ...s.bookings] }));
  }, []);

  const cancelBooking = useCallback((id: string) => {
    setState((s) => ({ ...s, bookings: s.bookings.filter((b) => b.id !== id) }));
  }, []);

  const setNotifications = useCallback((on: boolean) => {
    setState((s) => ({ ...s, notifications: on }));
  }, []);

  const setUserName = useCallback((name: string) => {
    setState((s) => ({ ...s, userName: name }));
  }, []);

  const reset = useCallback(() => setState(INITIAL_STATE), []);

  const allReviews = useMemo(() => [...state.myReviews, ...SEED_REVIEWS], [state.myReviews]);

  return {
    state,
    allReviews,
    toggleFavorite,
    addReview,
    addTrip,
    removeTrip,
    addBooking,
    cancelBooking,
    setNotifications,
    setUserName,
    reset,
  };
}

type Store = ReturnType<typeof useAppStoreValue>;
const Ctx = createContext<Store | null>(null);

export function AppStoreProvider({ children }: { children: ReactNode }) {
  const value = useAppStoreValue();
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export function useStore(): Store {
  const v = useContext(Ctx);
  if (!v) throw new Error('useStore must be used inside <AppStoreProvider>');
  return v;
}
