import { useCallback, useEffect, useRef, useState } from 'react'
import { NavLink, Outlet, useLocation } from 'react-router-dom'
import {
  FolderTree,
  LayoutDashboard,
  LogOut,
  Menu,
  PackageCheck,
  ShieldCheck,
  ShoppingBag,
  Store,
  Users,
  X,
} from 'lucide-react'
import { useAuth } from '../context/useAuth'
import { supabase } from '../lib/supabase'
import { NotificationBell } from './NotificationBell'

const NAV_ITEMS = [
  { to: '/', label: 'Overview', icon: LayoutDashboard, end: true },
  { to: '/suppliers', label: 'Suppliers', icon: Store, badgeKey: 'pendingSuppliers' },
  { to: '/products', label: 'Product Moderation', icon: PackageCheck, badgeKey: 'pendingProducts' },
  { to: '/categories', label: 'Categories', icon: FolderTree },
  { to: '/customers', label: 'Customers', icon: Users },
  { to: '/orders', label: 'Orders', icon: ShoppingBag, badgeKey: 'pendingOrders' },
]

const PAGE_TITLES = {
  '/': 'Dashboard Overview',
  '/suppliers': 'Supplier Management',
  '/products': 'Product Moderation',
  '/categories': 'Category Management',
  '/customers': 'Customer Management',
  '/orders': 'Marketplace Orders',
}

function SidebarContent({ counts, adminUser, onSignOut, onNavigate }) {
  return (
    <div className="admin-sidebar" style={{ width: '100%', height: '100%' }}>
      <div className="sidebar-brand">
        <div className="sidebar-brand-mark">
          <ShieldCheck size={20} aria-hidden="true" />
        </div>
        <div>
          <div className="sidebar-brand-title">Marketplace Admin</div>
          <div className="sidebar-brand-sub">Central Control</div>
        </div>
      </div>

      <nav className="sidebar-nav" aria-label="Administrator navigation">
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
        <div className="admin-user-card">
          <div className="admin-user-name">{adminUser?.full_name || 'Administrator'}</div>
          <div className="admin-user-email">{adminUser?.email}</div>
        </div>
        <button type="button" className="btn btn-sidebar-logout" onClick={onSignOut}>
          <LogOut size={16} aria-hidden="true" />
          <span>Sign out</span>
        </button>
      </div>
    </div>
  )
}

export function AdminLayout() {
  const { adminUser, signOut } = useAuth()
  const location = useLocation()
  const drawerRef = useRef(null)
  const [counts, setCounts] = useState({
    pendingSuppliers: 0,
    pendingProducts: 0,
    pendingOrders: 0,
  })

  const [refreshTick, setRefreshTick] = useState(0)
  const refreshBadgeCounts = useCallback(() => {
    setRefreshTick((t) => t + 1)
  }, [])

  useEffect(() => {
    let active = true
    Promise.all([
      supabase
        .from('supplier_profiles')
        .select('id', { count: 'exact', head: true })
        .eq('status', 'pending'),
      supabase
        .from('products')
        .select('id', { count: 'exact', head: true })
        .eq('status', 'pending'),
      supabase
        .from('orders')
        .select('id', { count: 'exact', head: true })
        .eq('overall_status', 'pending'),
    ]).then(([supRes, prodRes, ordRes]) => {
      if (!active) return
      setCounts({
        pendingSuppliers: supRes.count ?? 0,
        pendingProducts: prodRes.count ?? 0,
        pendingOrders: ordRes.count ?? 0,
      })
    })
    return () => {
      active = false
    }
  }, [location.pathname, refreshTick])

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

  const title = PAGE_TITLES[location.pathname] || 'Administrator Dashboard'

  return (
    <div className="admin-shell">
      <aside className="admin-sidebar admin-sidebar--desktop">
        <SidebarContent counts={counts} adminUser={adminUser} onSignOut={signOut} />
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
            adminUser={adminUser}
            onSignOut={signOut}
            onNavigate={closeDrawer}
          />
        </div>
      </dialog>

      <div className="admin-main">
        <header className="admin-topbar">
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
            <span className="badge badge--success">Admin</span>
          </div>
        </header>

        <main className="admin-content">
          <Outlet context={{ refreshBadgeCounts }} />
        </main>
      </div>
    </div>
  )
}
