import type { SVGProps } from 'react';

type P = SVGProps<SVGSVGElement> & { size?: number };

function make(d: string, opts: { fill?: boolean; strokeWidth?: number } = {}) {
  return function Icon({ size = 20, ...rest }: P) {
    return (
      <svg
        width={size}
        height={size}
        viewBox="0 0 24 24"
        fill={opts.fill ? 'currentColor' : 'none'}
        stroke={opts.fill ? 'none' : 'currentColor'}
        strokeWidth={opts.strokeWidth ?? 2}
        strokeLinecap="round"
        strokeLinejoin="round"
        aria-hidden="true"
        {...rest}
      >
        <path d={d} />
      </svg>
    );
  };
}

export const SearchIcon = make('M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM20 20l-3.5-3.5');
export const MapIcon = make('M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2zM9 4v14M15 6v14', { strokeWidth: 1.8 });
export const HeartIcon = make('M12 20s-8-5-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 9c0 6-8 11-8 11z');
export const ChatIcon = make('M4 5h16v11H9l-5 4z', { strokeWidth: 1.8 });
export const UserIcon = make('M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM6.5 18.5a6 6 0 0 1 11 0', { strokeWidth: 1.8 });
export const ChevronLeft = make('m15 6-6 6 6 6');
export const ChevronRight = make('m9 6 6 6-6 6');
export const CoinIcon = make('M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16zM12 8v8M9 10.5h6');
export const PlusIcon = make('M12 5v14M5 12h14', { strokeWidth: 2.2 });
export const ImageIcon = make('M5 5h14a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM9 8a2 2 0 1 0 0 4 2 2 0 0 0 0-4zM21 16l-5-5-8 8', { strokeWidth: 1.5 });
export const VideoIcon = make('M3 7h12v10H3zM15 10l6-3v10l-6-3z', { strokeWidth: 1.8 });
export const PenIcon = make('M4 20h4L19 9l-4-4L4 16z');
export const LockIcon = make('M7 11h10a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-6a2 2 0 0 1 2-2zM8 11V7a4 4 0 0 1 8 0v4');
export const CheckIcon = make('M5 12l5 5 9-10', { strokeWidth: 2.4 });
export const PhoneIcon = make('M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2', { strokeWidth: 1.8 });
export const WhatsappIcon = make('M4 20l1.5-4A8 8 0 1 1 8 18.5z', { strokeWidth: 1.8 });
export const PinIcon = make('M12 21s-7-6-7-12a7 7 0 0 1 14 0c0 6-7 12-7 12zM12 6.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5z', { strokeWidth: 1.8 });
export const MenuIcon = make('M5 3h11l3 3v15H5zM9 9h6M9 13h6M9 17h4', { strokeWidth: 1.8 });
export const NavigateIcon = make('M21 3 3 10.5l7.5 3 3 7.5z');
export const ForkIcon = make('M7 3v8M5 3v4a2 2 0 0 0 4 0V3M7 11v10M17 21V3c-2 1-3 4-3 8h3');
export const CupIcon = make('M4 9h13v5a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5zM17 10h1.5a2.5 2.5 0 0 1 0 5H17');
export const GameIcon = make('M3 12a5 5 0 0 1 5-5h8a5 5 0 0 1 0 10H8a5 5 0 0 1-5-5zM8 10v4M6 12h4');
export const WalletIcon = make('M12 3 3 8l9 5 9-5zM3 12l9 5 9-5M3 16l9 5 9-5', { strokeWidth: 1.8 });
export const TrophyIcon = make('M7 4h10v5a5 5 0 0 1-10 0zM12 14v4M8 21h8M7 6H4a3 3 0 0 0 3 4M17 6h3a3 3 0 0 1-3 4', { strokeWidth: 1.8 });
export const TicketIcon = make('M3 8V6h18v2a2 2 0 0 0 0 4v6H3v-6a2 2 0 0 0 0-4zM10 6v12', { strokeWidth: 1.8 });
export const BellIcon = make('M6 8a6 6 0 1 1 12 0c0 7 3 8 3 8H3s3-1 3-8M10 20a2 2 0 0 0 4 0', { strokeWidth: 1.8 });
export const GearIcon = make('M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M5 19l2-2M17 7l2-2', { strokeWidth: 1.8 });
export const HelpIcon = make('M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .8-1 1.5M12 17h.01', { strokeWidth: 1.8 });
export const DotsIcon = make('M12 4a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zM12 10.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zM12 17a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3z', { fill: true });
export const StarIcon = make('m12 3 2.8 5.7 6.2.9-4.5 4.4 1 6.2L12 17.3 6.5 20.2l1-6.2L3 9.6l6.2-.9z', { fill: true });
export const CloseIcon = make('M6 6l12 12M18 6 6 18');
export const TrashIcon = make('M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13', { strokeWidth: 1.8 });

export const CATEGORY_ICON = {
  مطاعم: ForkIcon,
  كافيهات: CupIcon,
  ترفيه: GameIcon,
} as const;
