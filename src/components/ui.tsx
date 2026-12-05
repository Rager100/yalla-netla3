import { useEffect, type ReactNode } from 'react';
import { NavLink } from 'react-router-dom';
import { ChatIcon, CloseIcon, HeartIcon, ImageIcon, MapIcon, SearchIcon, UserIcon } from './Icons';

const NAV = [
  { to: '/', label: 'استكشف', Icon: SearchIcon, end: true },
  { to: '/map', label: 'الخريطة', Icon: MapIcon },
  { to: '/trips', label: 'طلعاتي', Icon: HeartIcon },
  { to: '/review', label: 'قيّم', Icon: ChatIcon },
  { to: '/account', label: 'حسابي', Icon: UserIcon },
];

export function BottomNav() {
  return (
    <nav className="bottom-nav" aria-label="التنقل">
      {NAV.map(({ to, label, Icon, end }) => (
        <NavLink key={to} to={to} end={end} className={({ isActive }) => 'nav-item' + (isActive ? ' active' : '')}>
          <Icon size={22} />
          {label}
        </NavLink>
      ))}
    </nav>
  );
}

/** Coloured block standing in for a photo until real images are uploaded. */
export function PhotoPlaceholder({
  color,
  className = '',
  children,
  iconSize = 40,
}: {
  color: string;
  className?: string;
  children?: ReactNode;
  iconSize?: number;
}) {
  return (
    <div className={'photo ' + className} style={{ background: color }}>
      <ImageIcon size={iconSize} className="photo-icon" />
      {children}
    </div>
  );
}

export function RatingDots({ value }: { value: number }) {
  return (
    <span className="rating-dots" role="img" aria-label={`${value} من 5`}>
      {[0, 1, 2, 3, 4].map((i) => {
        const fill = Math.max(0, Math.min(1, value - i));
        return (
          <span key={i} className="dot">
            <span className="dot-fill" style={{ width: `${fill * 100}%` }} />
          </span>
        );
      })}
    </span>
  );
}

export function Chip({
  active,
  onClick,
  children,
}: {
  active: boolean;
  onClick: () => void;
  children: ReactNode;
}) {
  return (
    <button type="button" className={'chip' + (active ? ' active' : '')} aria-pressed={active} onClick={onClick}>
      {children}
    </button>
  );
}

export function Sheet({
  open,
  title,
  onClose,
  children,
}: {
  open: boolean;
  title: string;
  onClose: () => void;
  children: ReactNode;
}) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && onClose();
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onClose]);

  if (!open) return null;
  return (
    <div className="sheet-backdrop" onClick={onClose}>
      <div className="sheet" role="dialog" aria-modal="true" aria-label={title} onClick={(e) => e.stopPropagation()}>
        <div className="sheet-head">
          <h2>{title}</h2>
          <button type="button" className="icon-btn" aria-label="إغلاق" onClick={onClose}>
            <CloseIcon />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}

export function Toast({ message, onDone }: { message: string | null; onDone: () => void }) {
  useEffect(() => {
    if (!message) return;
    const t = setTimeout(onDone, 2600);
    return () => clearTimeout(t);
  }, [message, onDone]);
  if (!message) return null;
  return (
    <div className="toast" role="status">
      {message}
    </div>
  );
}

export function StarPicker({ value, onChange }: { value: number; onChange: (v: number) => void }) {
  return (
    <div className="star-picker" role="radiogroup" aria-label="التقييم">
      {[1, 2, 3, 4, 5].map((n) => (
        <button
          key={n}
          type="button"
          role="radio"
          aria-checked={value === n}
          aria-label={`${n} من 5`}
          className={'star' + (n <= value ? ' on' : '')}
          onClick={() => onChange(n)}
        >
          ●
        </button>
      ))}
    </div>
  );
}
