import { useCallback, useEffect, useRef, useState } from 'react'
import { NavLink, Outlet, useLocation } from 'react-router-dom'
import {
  Boxes,
  LayoutDashboard,
  LogOut,
  Menu,
  Package,
  ShoppingBag,
  Store,
  UserCog,
  X,
} from 'lucide-react'
import { useAuth } from '../context/useAuth'
import { supabase } from '../lib/supabase'
import { NotificationBell } from './NotificationBell'
import { StatusBadge } from './StatusBadge'

const NAV_ITEMS = [
  { to: '/', label: 'Dashboard', icon: LayoutDashboard, end: true },
  { to: '/products', label: 'Products', icon: Package },
  { to: '/inventory', label: 'Inventory', icon: Boxes, badgeKey: 'lowStock' },
  { to: '/orders', label: 'Orders', icon: ShoppingBag, badgeKey: 'incomingOrders' },
  { to: '/profile', label: 'Profile & Store', icon: UserCog },
]

const PAGE_TITLES = {
  '/': 'Supplier Dashboard',
  '/products': 'Products & Approval Status',
  '/inventory': 'Inventory Management',
  '/orders': 'Orders & Fulfillment',
  '/profile': 'Account & Business Profile',
}

function SidebarContent({ counts, user, supplierProfile, onSignOut, onNavigate }) {
  return (
    <div className="portal-sidebar" style={{ width: '100%', height: '100%' }}>
      <div className="sidebar-brand">
        <div className="sidebar-brand-mark">
          <Store size={20} aria-hidden="true" />
        </div>
        <div>
          <div className="sidebar-brand-title">Supplier Portal</div>
          <div className="sidebar-brand-sub">{supplierProfile?.business_name || 'Vendor Hub'}</div>
        </div>
      </div>

      <nav className="sidebar-nav" aria-label="Supplier navigation">
        {NAV_ITEMS.map((item) => {
          const Icon = item.icon
          const badgeValue = item.badgeKey ? counts[item.badgeKey] : 0
          return (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              onClick={onNavigate}
              className={({ isActive }) => `nav-link ${isActive ? 'active' : ''}`}
            >
              <span className="nav-link-inner">
                <Icon size={18} aria-hidden="true" />
                <span>{item.label}</span>
              </span>
              {badgeValue > 0 ? <span className="nav-pill">{badgeValue}</span> : null}
            </NavLink>
          )
        })}
      </nav>

      <div className="sidebar-footer">
        <div className="user-card">
          <div className="user-card-name">{user?.full_name || 'Supplier'}</div>
          <div className="user-card-sub">{user?.email}</div>
        </div>
        <button type="button" className="btn btn-sidebar-logout" onClick={onSignOut}>
          <LogOut size={16} aria-hidden="true" />
          <span>Sign out</span>
        </button>
      </div>
    </div>
  )
}

export function SupplierLayout() {
  const { user, supplierProfile, signOut } = useAuth()
  const location = useLocation()
  const drawerRef = useRef(null)
  const [counts, setCounts] = useState({ incomingOrders: 0, lowStock: 0 })
  const [refreshTick, setRefreshTick] = useState(0)

  const refreshBadgeCounts = useCallback(() => {
    setRefreshTick((t) => t + 1)
  }, [])

  useEffect(() => {
    if (!supplierProfile?.id) return
    let active = true

    Promise.all([
      supabase
        .from('sub_orders')
        .select('id', { count: 'exact', head: true })
        .eq('supplier_id', supplierProfile.id)
        .in('status', ['pending', 'confirmed', 'processing', 'shipped']),
      supabase
        .from('products')
        .select('id', { count: 'exact', head: true })
        .eq('supplier_id', supplierProfile.id)
        .neq('status', 'archived')
        .lte('stock_quantity', 5),
    ]).then(([ordersRes, stockRes]) => {
      if (!active) return
      setCounts({
        incomingOrders: ordersRes.count ?? 0,
        lowStock: stockRes.count ?? 0,
      })
    })

    return () => {
      active = false
    }
  }, [supplierProfile?.id, location.pathname, refreshTick])

  const openDrawer = () => {
    if (drawerRef.current && !drawerRef.current.open) {
      drawerRef.current.showModal()
    }
  }

  const closeDrawer = () => {
    if (drawerRef.current?.open) {
      drawerRef.current.close()
    }
  }

  const title = PAGE_TITLES[location.pathname] || 'Supplier Portal'

  return (
    <div className="portal-shell">
      <aside className="portal-sidebar portal-sidebar--desktop">
        <SidebarContent
          counts={counts}
          user={user}
          supplierProfile={supplierProfile}
          onSignOut={signOut}
        />
      </aside>

      <dialog
        ref={drawerRef}
        className="drawer-dialog"
        aria-label="Mobile navigation"
        closedby="any"
      >
        <div style={{ position: 'relative', height: '100%' }}>
          <button
            type="button"
            className="btn btn-ghost btn-sm"
            aria-label="Close menu"
            onClick={closeDrawer}
            style={{
              position: 'absolute',
              top: '0.75rem',
              right: '0.75rem',
              color: '#cbd5e1',
              zIndex: 2,
            }}
          >
            <X size={18} aria-hidden="true" />
          </button>
          <SidebarContent
            counts={counts}
            user={user}
            supplierProfile={supplierProfile}
            onSignOut={signOut}
            onNavigate={closeDrawer}
          />
        </div>
      </dialog>

      <div className="portal-main">
        <header className="portal-topbar">
          <div className="topbar-left">
            <button
              type="button"
              className="btn btn-secondary btn-sm mobile-menu-btn"
              onClick={openDrawer}
              aria-label="Open navigation menu"
            >
              <Menu size={18} aria-hidden="true" />
            </button>
            <h1 className="topbar-title">{title}</h1>
          </div>
          <div className="actions-row">
            <NotificationBell />
            <span className="cell-sub">Store status:</span>
            <StatusBadge status={supplierProfile?.status} />
          </div>
        </header>

        <main className="portal-content">
          {supplierProfile?.status === 'pending' ? (
            <div className="alert alert-warning" role="status">
              <span>
                Your supplier account is <strong>pending administrator approval</strong>. You can prepare
                products and configure your store now; products will appear to customers once both your
                supplier account and products are approved.
              </span>
            </div>
          ) : null}

          {supplierProfile?.status === 'rejected' ? (
            <div className="alert alert-error" role="status">
              <span>
                Your supplier application was <strong>rejected</strong>
                {supplierProfile.rejection_reason
                  ? `: ${supplierProfile.rejection_reason}`
                  : '. Update your business profile and contact an administrator.'}
              </span>
            </div>
          ) : null}

          {supplierProfile?.status === 'suspended' ? (
            <div className="alert alert-error" role="status">
              <span>
                Your supplier account is currently <strong>suspended</strong>
                {supplierProfile.suspension_reason
                  ? `: ${supplierProfile.suspension_reason}`
                  : '. Product edits and new catalog listings are disabled.'}
              </span>
            </div>
          ) : null}

          <Outlet context={{ refreshBadgeCounts }} />
        </main>
      </div>
    </div>
  )
}

