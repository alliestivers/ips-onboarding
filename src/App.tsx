import { Navigate, Route, Routes } from 'react-router-dom';
import { PartnerDealsPage } from '@/agent/PartnerDealsPage';
import { PipelinePage } from '@/app/PipelinePage';
import { StaffLayout } from '@/app/StaffLayout';
import { TodayPage } from '@/app/TodayPage';
import { RequireRole } from '@/components/RequireRole';
import { HomeRedirect } from '@/pages/HomeRedirect';
import { LoginPage } from '@/pages/LoginPage';
import { NotFound } from '@/pages/NotFound';
import { PortalApplicationPage } from '@/portal/PortalApplicationPage';

export function AppRoutes() {
  return (
    <Routes>
      <Route path="/" element={<HomeRedirect />} />
      <Route path="/login" element={<LoginPage />} />

      {/* Staff: owner, admin, ops, rep, installer */}
      <Route path="/app" element={<RequireRole area="staff"><StaffLayout /></RequireRole>}>
        <Route index element={<TodayPage />} />
        <Route path="pipeline" element={<PipelinePage />} />
      </Route>

      {/* Merchant portal */}
      <Route path="/a" element={<Navigate to="/" replace />} />
      <Route path="/a/:applicationId" element={<RequireRole area="portal"><PortalApplicationPage /></RequireRole>} />

      {/* Outside agents */}
      <Route path="/partners" element={<RequireRole area="partners"><PartnerDealsPage /></RequireRole>} />

      <Route path="*" element={<NotFound />} />
    </Routes>
  );
}
