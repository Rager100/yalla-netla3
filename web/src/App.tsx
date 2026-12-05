import { BrowserRouter, MemoryRouter, Navigate, Route, Routes } from 'react-router-dom';

// Single-file builds run inside sandboxed viewers where URL paths don't work.
const Router = import.meta.env.VITE_ROUTER === 'memory' ? MemoryRouter : BrowserRouter;
import { AppStoreProvider } from './store/AppStore';
import Account from './screens/Account';
import Explore from './screens/Explore';
import MapScreen from './screens/MapScreen';
import Place from './screens/Place';
import Review from './screens/Review';
import Trips from './screens/Trips';

export default function App() {
  return (
    <AppStoreProvider>
      <Router>
        <div className="app-frame">
          <Routes>
            <Route path="/" element={<Explore />} />
            <Route path="/map" element={<MapScreen />} />
            <Route path="/trips" element={<Trips />} />
            <Route path="/review" element={<Review />} />
            <Route path="/account" element={<Account />} />
            <Route path="/place/:id" element={<Place />} />
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </div>
      </Router>
    </AppStoreProvider>
  );
}
