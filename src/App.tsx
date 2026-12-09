import { Suspense, lazy } from 'react';
import { BrowserRouter, Navigate, Route, Routes, useParams } from 'react-router-dom';
import { Navbar } from './components/Navbar';
import { AccessibilityProvider } from './context/AccessibilityContext';
import { LanguageProvider } from './context/LanguageContext';
import { SilentPingProvider } from './context/SilentPingContext';
import { FinderScanPage } from './pages/FinderScanPage';
import { LandingPage } from './pages/LandingPage';
import { OwnerDashboardPage } from './pages/OwnerDashboardPage';
import { SafeDropHubPage } from './pages/SafeDropHubPage';

const StudioPage = lazy(() =>
  import('./pages/StudioPage').then((m) => ({ default: m.StudioPage }))
);
const ScannerPage = lazy(() =>
  import('./pages/ScannerPage').then((m) => ({ default: m.ScannerPage }))
);

function KeyedFinderScan() {
  const { slug } = useParams<{ slug: string }>();
  return <FinderScanPage key={slug} />;
}

export function App() {
  return (
    <BrowserRouter>
      <AccessibilityProvider>
        <LanguageProvider>
          <SilentPingProvider>
            <div className="min-h-dvh bg-[#16253D] text-[#F3F8FD] flex justify-center">
              <div className="relative flex min-h-dvh w-full max-w-md flex-col overflow-x-hidden bg-gradient-to-b from-[#223A5E] via-[#2B466D] to-[#2B0710] sm:border-x sm:border-[#9FC0E3]/20 sm:shadow-2xl">
                <a
                  href="#main-content"
                  className="sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-3 focus:z-50 focus:rounded-xl focus:bg-[#F3F8FD] focus:px-3 focus:py-2 focus:text-xs focus:font-semibold focus:text-[#223A5E]"
                >
                  Skip to main content
                </a>

                <div className="pointer-events-none fixed left-1/2 top-6 -z-0 h-72 w-72 -translate-x-1/2 rounded-full bg-[#6E9ECC]/25 blur-[95px]" />
                <div className="pointer-events-none fixed left-1/2 top-72 -z-0 h-64 w-64 -translate-x-1/4 rounded-full bg-[#D0E1F2]/15 blur-[100px]" />
                <div className="pointer-events-none fixed bottom-16 left-1/2 -z-0 h-64 w-64 -translate-x-3/4 rounded-full bg-[#C82A4C]/28 blur-[95px]" />

                <Navbar />
                <main id="main-content" tabIndex={-1} className="relative z-10 flex-1 pb-24 focus:outline-none">
                  <Suspense
                    fallback={
                      <div className="flex min-h-[50vh] items-center justify-center text-xs text-[#D0E1F2]/75">
                        Loading...
                      </div>
                    }
                  >
                    <Routes>
                      <Route path="/" element={<LandingPage />} />
                      <Route path="/dashboard" element={<OwnerDashboardPage />} />
                      <Route path="/studio" element={<StudioPage />} />
                      <Route path="/scan" element={<ScannerPage />} />
                      <Route path="/s/:slug" element={<KeyedFinderScan />} />
                      <Route path="/hub" element={<SafeDropHubPage />} />
                      <Route path="*" element={<Navigate to="/" replace />} />
                    </Routes>
                  </Suspense>
                </main>
              </div>
            </div>
          </SilentPingProvider>
        </LanguageProvider>
      </AccessibilityProvider>
    </BrowserRouter>
  );
}

export default App;
