export type Category = 'مطاعم' | 'كافيهات' | 'ترفيه';

export type Mood = 'عائلي' | 'شباب' | 'رومانسي' | 'شغل' | 'سهرة';

export interface Review {
  id: string;
  placeId: string;
  author: string;
  rating: number;
  text: string;
  /** ISO date */
  createdAt: string;
  hasPhoto?: boolean;
  hasVideo?: boolean;
}

export interface Place {
  id: string;
  name: string;
  area: string;
  category: Category;
  /** e.g. "مطعم عراقي" */
  type: string;
  price: '$' | '$$' | '$$$';
  openUntil: string;
  rating: number;
  reviewCount: number;
  /** Brand color used as the image placeholder until real photos exist */
  color: string;
  photos: number;
  tags: string[];
  moods: Mood[];
  phone: string;
  whatsapp: string;
  /** Map position in percent of the (illustrative) map canvas */
  map: { x: number; y: number };
  featured?: boolean;
}

export interface TripStop {
  placeId: string;
}

export interface Trip {
  id: string;
  title: string;
  /** ISO date (yyyy-mm-dd) */
  date: string;
  stops: TripStop[];
}

export interface SavedList {
  id: string;
  name: string;
  placeIds: string[];
}

export interface Booking {
  id: string;
  placeId: string;
  date: string;
  time: string;
  people: number;
}
