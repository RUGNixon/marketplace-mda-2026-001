import { useCallback, useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  AlertTriangle,
  Archive,
  Banknote,
  Bell,
  CheckCheck,
  CheckCircle2,
  PauseCircle,
  RefreshCw,
  ShoppingBag,
  XCircle,
} from 'lucide-react'
import {
  fetchSupplierNotifications,
  markAllNotificationsRead,
  markNotificationRead,
} from '../api/supplierApi'
import { useAuth } from '../context/useAuth'
import { supabase } from '../lib/supabase'
import { formatDateTime } from '../utils/format'
import { ModalDialog } from './ModalDialog'

function getNotifIcon(type) {
  switch (type) {
    case 'low_stock':
      return AlertTriangle
    case 'supplier_suspended':
      return PauseCircle
    case 'supplier_approved':
    case 'product_approved':
      return CheckCircle2
    case 'supplier_rejected':
    case 'product_rejected':
      return XCircle
    case 'product_archived':
      return Archive
    case 'order_new':
      return ShoppingBag
    case 'payment_successful':
      return Banknote
    default:
      return Bell
  }
}

function getTargetRoute(notification) {
  switch (notification.type) {
    case 'low_stock':
      return '/inventory'
    case 'product_approved':
    case 'product_rejected':
    case 'product_archived':
      return '/products'
    case 'order_new':
    case 'payment_successful':
      return '/orders'
    case 'supplier_approved':
    case 'supplier_suspended':
    case 'supplier_rejected':
      return '/profile'
    default:
      return null
  }
}

export function NotificationBell() {
  const { user } = useAuth()
  const navigate = useNavigate()
  const [open, setOpen] = useState(false)
  const [filter, setFilter] = useState('all')
  const [notifications, setNotifications] = useState([])
  const [loading, setLoading] = useState(false)
  const [tick, setTick] = useState(0)

  const refresh = useCallback(() => {
    setTick((t) => t + 1)
  }, [])

  useEffect(() => {
    if (!user?.id) return
    let active = true

    Promise.resolve()
      .then(() => {
        if (active) setLoading(true)
        return fetchSupplierNotifications(user.id)
      })
      .then((rows) => {
        if (active) setNotifications(rows)
      })
      .catch(() => {})
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => {
      active = false
    }
  }, [user?.id, tick])

  useEffect(() => {
    if (!user?.id) return
    const channel = supabase
      .channel(`supplier-notifications-${user.id}`)
      .on(
        'postgres_changes',
        {
          event: '*',
          schema: 'public',
          table: 'notifications',
          filter: `user_id=eq.${user.id}`,
        },
        () => {
          setTick((t) => t + 1)
        }
      )
      .subscribe()

    return () => {
      supabase.removeChannel(channel)
    }
  }, [user?.id])

  const unreadCount = notifications.filter((n) => !n.is_read).length
  const badgeLabel = unreadCount > 9 ? '9+' : String(unreadCount)

  const visibleList =
    filter === 'unread' ? notifications.filter((n) => !n.is_read) : notifications

  const handleOpenNotification = async (item) => {
    if (!item.is_read) {
      try {
        await markNotificationRead(item.id)
        setNotifications((prev) =>
          prev.map((n) => (n.id === item.id ? { ...n, is_read: true } : n))
        )
      } catch {
        // Non-blocking
      }
    }
    const route = getTargetRoute(item)
    if (route) {
      setOpen(false)
      navigate(route)
    }
  }

  const handleMarkAllRead = async () => {
    if (!user?.id || unreadCount === 0) return
    try {
      await markAllNotificationsRead(user.id)
      setNotifications((prev) => prev.map((n) => ({ ...n, is_read: true })))
    } catch {
      // Non-blocking
    }
  }

  return (
    <>
      <button
        type="button"
        className="notif-bell-btn"
        aria-label={`Notifications (${unreadCount} unread)`}
        onClick={() => {
          setOpen(true)
          refresh()
        }}
      >
        <Bell size={20} aria-hidden="true" />
        {unreadCount > 0 ? (
          <sup className="notif-badge" aria-hidden="true">
            {badgeLabel}
          </sup>
        ) : null}
      </button>

      <ModalDialog
        open={open}
        onClose={() => setOpen(false)}
        title={`Notifications (${unreadCount} unread)`}
        wide
      >
        <div className="page-toolbar" style={{ marginBottom: '1rem' }}>
          <div className="tab-strip" role="tablist" aria-label="Notification filter">
            <button
              type="button"
              role="tab"
              aria-selected={filter === 'all'}
              className={`tab-btn ${filter === 'all' ? 'active' : ''}`}
              onClick={() => setFilter('all')}
            >
              All ({notifications.length})
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={filter === 'unread'}
              className={`tab-btn ${filter === 'unread' ? 'active' : ''}`}
              onClick={() => setFilter('unread')}
            >
              Unread ({unreadCount})
            </button>
          </div>

          <div className="actions-row">
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              onClick={refresh}
              disabled={loading}
            >
              <RefreshCw size={14} aria-hidden="true" />
              <span>Refresh</span>
            </button>
            <button
              type="button"
              className="btn btn-primary btn-sm"
              onClick={handleMarkAllRead}
              disabled={unreadCount === 0}
            >
              <CheckCheck size={14} aria-hidden="true" />
              <span>Mark all read</span>
            </button>
          </div>
        </div>

        {loading && notifications.length === 0 ? (
          <div className="empty-state">Loading notifications...</div>
        ) : visibleList.length === 0 ? (
          <div className="empty-state">
            {filter === 'unread'
              ? 'No unread notifications.'
              : 'No notifications yet.'}
          </div>
        ) : (
          <div className="notif-list">
            {visibleList.map((item) => {
              const Icon = getNotifIcon(item.type)
              return (
                <button
                  key={item.id}
                  type="button"
                  className={`notif-item ${item.is_read ? '' : 'notif-item--unread'}`}
                  onClick={() => handleOpenNotification(item)}
                >
                  <div className="notif-icon-wrap">
                    <Icon size={17} aria-hidden="true" />
                  </div>
                  <div style={{ flex: 1 }}>
                    <div className="cell-title">{item.title}</div>
                    <div className="cell-sub" style={{ color: 'var(--text-secondary)', marginTop: '0.15rem' }}>
                      {item.message}
                    </div>
                    <div className="cell-sub" style={{ marginTop: '0.25rem' }}>
                      {formatDateTime(item.created_at)}
                    </div>
                  </div>
                  {!item.is_read ? <span className="notif-unread-dot" aria-label="Unread" /> : null}
                </button>
              )
            })}
          </div>
        )}
      </ModalDialog>
    </>
  )
}

